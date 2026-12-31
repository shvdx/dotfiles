local STORE_DIR = vim.fn.stdpath 'state' .. '/review'
local STORE_VERSION = 1
local NOTES_MAX = 256
local SIGN_TEXT = '\u{F075}' -- nf-fa-comment

local ns = vim.api.nvim_create_namespace 'review'
local group = vim.api.nvim_create_augroup('review', { clear = true })

local store = { cwd = nil, next_id = 1, notes = {} }
local marks = {} -- note.id => { buf, id }

local function store_file(cwd)
  return STORE_DIR .. '/' .. vim.fs.slug(cwd) .. '.json'
end

local function store_load(cwd)
  store = { cwd = cwd, next_id = 1, notes = {} }
  marks = {}

  local path = store_file(cwd)
  local file = io.open(path, 'r')
  if file == nil then
    return
  end

  local text = file:read 'a'
  file:close()

  local ok, data = pcall(vim.json.decode, text)
  if not ok or type(data) ~= 'table' or data.version ~= STORE_VERSION then
    vim.notify('review: unreadable ' .. path .. ', starting empty', vim.log.levels.WARN)
    os.rename(path, path .. '.bad')
    return
  end

  store.next_id = data.next_id
  store.notes = data.notes
  assert(#store.notes <= NOTES_MAX)
end

-- tmp + rename => no half-written file; empty stack => no file
local function store_save()
  local path = store_file(store.cwd)
  if #store.notes == 0 then
    os.remove(path)
    return
  end

  vim.fn.mkdir(STORE_DIR, 'p')
  local data = { version = STORE_VERSION, next_id = store.next_id, notes = store.notes }
  local file = assert(io.open(path .. '.tmp', 'w'))
  file:write(vim.json.encode(data))
  file:close()
  assert(os.rename(path .. '.tmp', path))
end

-- cwd-relative when inside cwd; else absolute; nil for unnamed buffers
local function buf_path(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == '' then
    return nil
  end

  return vim.fs.relpath(store.cwd, name) or name
end

-- selection inside a unified diff => real path and new-file lines
-- from the `+++` and `@@` headers above
local function diff_location(buf, line_start, line_end)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, line_end, false)

  local hunk = nil
  for i = line_start, 1, -1 do
    if lines[i]:match '^@@ ' then
      hunk = i
      break
    end
  end
  if hunk == nil then
    return nil
  end

  local path = nil
  for i = hunk - 1, 1, -1 do
    path = lines[i]:match '^%+%+%+ b/(.+)$' or lines[i]:match '^%+%+%+ (.+)$'
    if path ~= nil then
      break
    end
  end
  if path == nil or path == '/dev/null' then
    return nil
  end

  -- `-` and `\ No newline` lines don't exist in the new file
  local new_line, new_start, new_end = 0, nil, nil
  for i = hunk, line_end do
    local start = lines[i]:match '^@@ %-[%d,]+ %+(%d+)'
    if start ~= nil then
      new_line = tonumber(start)
    else
      if i == line_start then
        new_start = new_line
      end
      new_end = new_line
      local prefix = lines[i]:sub(1, 1)
      if prefix ~= '-' and prefix ~= '\\' then
        new_line = new_line + 1
      end
    end
  end

  -- `b/` paths are repo-relative => re-base onto cwd
  local root = vim.fs.root(store.cwd, '.git')
  if root ~= nil then
    path = vim.fs.relpath(store.cwd, root .. '/' .. path) or (root .. '/' .. path)
  end

  return { path = path, line_start = new_start or new_line, line_end = new_end or new_line }
end

-- file at HEAD; nil when not in a repo, untracked, or git fails
local function head_lines(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == '' then
    return nil
  end

  local root = vim.fs.root(name, '.git')
  if root == nil then
    return nil
  end

  local relative = vim.fs.relpath(root, name)
  if relative == nil then
    return nil
  end

  local command = { 'git', 'show', 'HEAD:' .. relative }
  local result = vim.system(command, { cwd = root, text = true }):wait(5000)
  if result.code ~= 0 then
    return nil
  end

  local lines = vim.split(result.stdout, '\n')
  table.remove(lines)
  return lines
end

-- hunks touching [line_start, line_end]
-- pure deletion sits before buffer line `new_start + 1` => normalized to that insert point
local function hunks_touching(base, current, line_start, line_end)
  local base_text = table.concat(base, '\n') .. '\n'
  local current_text = table.concat(current, '\n') .. '\n'
  local hunks = vim.text.diff(base_text, current_text, { result_type = 'indices' })

  local touched = {}
  for _, hunk in ipairs(hunks) do
    local base_start, base_count, new_start, new_count = unpack(hunk)
    local touches = false
    if new_count == 0 then
      new_start = new_start + 1
      touches = line_start < new_start and new_start <= line_end
    else
      touches = new_start <= line_end and new_start + new_count - 1 >= line_start
    end
    if touches then
      table.insert(touched, {
        base_start = base_start,
        base_count = base_count,
        new_start = new_start,
        new_count = new_count,
      })
    end
  end

  return touched
end

local function push_prefixed(code, prefix, lines, first, last)
  for i = first, last do
    table.insert(code, prefix .. lines[i])
  end
end

-- touched hunks kept whole => unified lines and the widened range
local function selection_diff(base, current, line_start, line_end)
  local touched = hunks_touching(base, current, line_start, line_end)
  if #touched == 0 then
    return nil
  end

  local first, last = touched[1], touched[#touched]
  local range_start = math.min(line_start, first.new_start)
  local range_end = math.max(line_end, last.new_start + last.new_count - 1)

  local code = {}
  local line = range_start
  for _, hunk in ipairs(touched) do
    push_prefixed(code, ' ', current, line, hunk.new_start - 1)
    push_prefixed(code, '-', base, hunk.base_start, hunk.base_start + hunk.base_count - 1)
    push_prefixed(code, '+', current, hunk.new_start, hunk.new_start + hunk.new_count - 1)
    line = hunk.new_start + hunk.new_count
  end
  push_prefixed(code, ' ', current, line, range_end)

  return { code = code, line_start = range_start, line_end = range_end }
end

-- selection in a changed file => diff against HEAD; nil when nothing changed in it
local function head_diff(buf, line_start, line_end)
  local base = head_lines(buf)
  if base == nil then
    return nil
  end

  local current = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  return selection_diff(base, current, line_start, line_end)
end

-- extmarks follow edits => read positions back into the notes before save / render
local function marks_sync()
  local by_id = {}
  for _, note in ipairs(store.notes) do
    by_id[note.id] = note
  end

  for id, mark in pairs(marks) do
    local note = by_id[id]
    if note ~= nil and vim.api.nvim_buf_is_valid(mark.buf) then
      local pos = vim.api.nvim_buf_get_extmark_by_id(mark.buf, ns, mark.id, { details = true })
      if #pos > 0 and not pos[3].invalid then
        note.line_start = pos[1] + 1
        note.line_end = (pos[3].end_row or pos[1]) + 1
      end
    end
  end
end

local function marks_place(buf)
  if not vim.api.nvim_buf_is_loaded(buf) or vim.bo[buf].buftype ~= '' then
    return
  end

  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

  local path = buf_path(buf)
  local line_count = vim.api.nvim_buf_line_count(buf)
  for _, note in ipairs(store.notes) do
    if note.path == path and note.line_start <= line_count then
      local id = vim.api.nvim_buf_set_extmark(buf, ns, note.line_start - 1, 0, {
        end_row = math.min(note.line_end, line_count) - 1,
        end_col = 0,
        invalidate = true,
        sign_text = SIGN_TEXT,
        sign_hl_group = 'DiagnosticInfo',
        virt_text = { { '  ' .. vim.split(note.comment, '\n')[1], 'Comment' } },
        virt_text_pos = 'eol',
      })
      marks[note.id] = { buf = buf, id = id }
    end
  end
end

local function marks_place_all()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    marks_place(buf)
  end
end

local function sync_and_save()
  marks_sync()
  store_save()
end

local function save_and_redraw()
  store_save()
  marks_place_all()
end

-- fence longer than any backtick run in the code => code can't close it
local function fence_for(code)
  local ticks_max = 2
  for _, line in ipairs(code) do
    for ticks in line:gmatch '`+' do
      ticks_max = math.max(ticks_max, #ticks)
    end
  end

  return string.rep('`', ticks_max + 1)
end

local function render(notes)
  local lines = {}
  for i, note in ipairs(notes) do
    local range = tostring(note.line_start)
    if note.line_end ~= note.line_start then
      range = range .. '-' .. note.line_end
    end
    table.insert(lines, ('## %d. `%s:%s`'):format(i, note.path, range))
    table.insert(lines, '')

    local fence = fence_for(note.code)
    table.insert(lines, fence .. note.lang)
    vim.list_extend(lines, note.code)
    table.insert(lines, fence)
    table.insert(lines, '')

    vim.list_extend(lines, vim.split(note.comment, '\n'))
    table.insert(lines, '')
  end

  table.remove(lines)
  return lines
end

-- comment = lines after the block's closing fence (backticks-only line), blank edges trimmed
local function parse_comment(body)
  local first = 1
  for i, line in ipairs(body) do
    if line:match '^```+%s*$' then
      first = i + 1
    end
  end

  return vim.trim(table.concat(body, '\n', first))
end

-- `## N.` headers => block index; missing index => deleted in the float
local function parse(lines)
  local comments = {}
  local index, body = nil, {}
  for _, line in ipairs(lines) do
    local block_number = line:match '^## (%d+)%. '
    if block_number ~= nil then
      if index ~= nil then
        comments[index] = parse_comment(body)
      end
      index, body = tonumber(block_number), {}
    elseif index ~= nil then
      table.insert(body, line)
    end
  end

  if index ~= nil then
    comments[index] = parse_comment(body)
  end

  return comments
end

local function add(line_start, line_end)
  if #store.notes >= NOTES_MAX then
    local message = 'review: ' .. NOTES_MAX .. ' comments max, copy and clear first'
    vim.notify(message, vim.log.levels.WARN)
    return
  end

  local buf = vim.api.nvim_get_current_buf()
  local note = {
    path = buf_path(buf),
    line_start = line_start,
    line_end = line_end,
    lang = vim.bo[buf].filetype,
    code = vim.api.nvim_buf_get_lines(buf, line_start - 1, line_end, false),
  }

  local location = diff_location(buf, line_start, line_end)
  if location ~= nil then
    note.path = location.path
    note.line_start = location.line_start
    note.line_end = location.line_end
    note.lang = 'diff'
  else
    local changes = head_diff(buf, line_start, line_end)
    if changes ~= nil then
      note.line_start = changes.line_start
      note.line_end = changes.line_end
      note.code = changes.code
      note.lang = 'diff'
    end
  end
  if note.path == nil then
    vim.notify('review: buffer has no file', vim.log.levels.WARN)
    return
  end

  vim.ui.input({ prompt = 'review: ' }, function(comment)
    if comment == nil or vim.trim(comment) == '' then
      return
    end

    note.id, note.comment = store.next_id, vim.trim(comment)
    store.next_id = store.next_id + 1
    table.insert(store.notes, note)

    marks_sync()
    save_and_redraw()
  end)
end

local function add_visual()
  local line_start, line_end = vim.fn.line 'v', vim.fn.line '.'
  vim.api.nvim_feedkeys(vim.keycode '<Esc>', 'nx', false)
  add(math.min(line_start, line_end), math.max(line_start, line_end))
end

local function list_save(buf, view)
  local comments = parse(vim.api.nvim_buf_get_lines(buf, 0, -1, false))

  local kept = {}
  for i, note in ipairs(view) do
    if comments[i] ~= nil then
      note.comment = comments[i]
      table.insert(kept, note)
    end
  end
  store.notes = kept
  save_and_redraw()

  -- renumber; view now mirrors the store
  for i = #view, 1, -1 do
    view[i] = nil
  end
  vim.list_extend(view, kept)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, render(kept))
  vim.bo[buf].modified = false
end

local function list_jump(view)
  local line = vim.fn.search('^## \\d\\+\\. ', 'bcnW')
  if line == 0 then
    return
  end

  local note = view[tonumber(vim.fn.getline(line):match '^## (%d+)%.')]
  if note == nil then
    return
  end

  vim.api.nvim_win_close(0, true)
  vim.cmd.edit(vim.fn.fnameescape(note.path))
  vim.api.nvim_win_set_cursor(0, { math.min(note.line_start, vim.api.nvim_buf_line_count(0)), 0 })
end

local function list()
  marks_sync()
  if #store.notes == 0 then
    vim.notify 'review: no comments'
    return
  end

  local name = 'review://' .. store.cwd
  if vim.fn.bufexists(name) == 1 then
    vim.api.nvim_buf_delete(vim.fn.bufnr(name), { force = true })
  end

  local view = vim.list_slice(store.notes)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(buf, name)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, render(view))

  vim.bo[buf].buftype = 'acwrite'
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].filetype = 'markdown'
  vim.bo[buf].modified = false

  local width, height = math.floor(vim.o.columns * 0.8), math.floor(vim.o.lines * 0.8)
  vim.api.nvim_open_win(buf, true, {
    relative = 'editor',
    width = width,
    height = height,
    col = math.floor((vim.o.columns - width) / 2),
    row = math.floor((vim.o.lines - height) / 2),
    title = ' review: :w saves, <CR> jumps, q closes ',
    title_pos = 'center',
  })

  vim.api.nvim_create_autocmd('BufWriteCmd', {
    group = group,
    buffer = buf,
    callback = function()
      list_save(buf, view)
    end,
  })
  vim.keymap.set('n', 'q', '<Cmd>close<CR>', { buffer = buf, desc = 'Close review' })
  vim.keymap.set('n', '<CR>', function()
    list_jump(view)
  end, { buffer = buf, desc = 'Jump to comment' })
end

local function copy()
  marks_sync()
  if #store.notes == 0 then
    vim.notify 'review: no comments'
    return
  end

  vim.fn.setreg('+', table.concat(render(store.notes), '\n') .. '\n')
  vim.notify(('review: copied %d comments'):format(#store.notes))
end

-- newest comment covering the cursor line
local function delete()
  marks_sync()

  local path, line = buf_path(0), vim.fn.line '.'
  for i = #store.notes, 1, -1 do
    local note = store.notes[i]
    if note.path == path and note.line_start <= line and line <= note.line_end then
      table.remove(store.notes, i)
      save_and_redraw()
      return
    end
  end

  vim.notify 'review: no comment on this line'
end

local function clear()
  if vim.fn.confirm(('Clear %d review comments?'):format(#store.notes), '&Yes\n&No', 2) ~= 1 then
    return
  end

  store.notes = {}
  save_and_redraw()
end

store_load(vim.fn.getcwd())

vim.api.nvim_create_autocmd('BufReadPost', {
  group = group,
  callback = function(event)
    marks_place(event.buf)
  end,
})
vim.api.nvim_create_autocmd('BufWritePost', { group = group, callback = sync_and_save })
vim.api.nvim_create_autocmd('VimLeavePre', { group = group, callback = sync_and_save })
vim.api.nvim_create_autocmd('DirChanged', {
  group = group,
  callback = function()
    sync_and_save()
    store_load(vim.fn.getcwd())
    marks_place_all()
  end,
})

vim.keymap.set('n', '<leader>rc', function()
  add(vim.fn.line '.', vim.fn.line '.')
end, { desc = 'Review: add [c]omment' })
vim.keymap.set('x', '<leader>rc', add_visual, { desc = 'Review: add [c]omment' })
vim.keymap.set('n', '<leader>rl', list, { desc = 'Review: [l]ist comments' })
vim.keymap.set('n', '<leader>ry', copy, { desc = 'Review: [y]ank all as markdown' })
vim.keymap.set('n', '<leader>rd', delete, { desc = 'Review: [d]elete comment here' })
vim.keymap.set('n', '<leader>rx', clear, { desc = 'Review: clear all [x]' })
