-- rex session restore (OSC 7577): autosave a session per instance, report `nvim -S <file>`
-- rex trusts only SESSIONS_DIR => rex/resume.lua

local SESSIONS_DIR = vim.fn.stdpath 'state' .. '/sessions'
local SESSIONS_MAX = 1024
local SESSION_AGE_MAX_S = 30 * 24 * 60 * 60
local SAVE_DELAY_MS = 1000

vim.o.sessionoptions = 'buffers,curdir,folds,help,tabpages,winsize'

-- drop from env so lazy git, LSP servers and :terminal don't inherit it
local token = vim.env.OSC7577_TOKEN
vim.env.OSC7577_TOKEN = nil

if token == nil then
  return
end

assert(#token >= 22)
assert(#token <= 64)

local session_path = nil
local reported_path = nil
local save_timer = assert(vim.uv.new_timer())

-- pid of the TUI; this nvim is its --embed child
local function report(fields)
  local body = ('pid=%d:time=%d:%s'):format(vim.uv.os_getppid(), os.time(), fields)
  local mac = vim.fn.sha256(body .. ':' .. token)

  io.stderr:write('\27]7577;', body, ':mac=', mac, '\27\\')
end

local function save()
  assert(session_path ~= nil)

  local ok, err = pcall(vim.cmd, 'mksession! ' .. vim.fn.fnameescape(session_path))
  if not ok then
    vim.notify('rex resume: ' .. err, vim.log.levels.WARN)
    return
  end

  if reported_path == session_path then
    return
  end

  local argv = { 'nvim', '-S', session_path }
  for i, arg in ipairs(argv) do
    argv[i] = vim.base64.encode(arg)
  end

  report('argv=' .. table.concat(argv, ','))
  reported_path = session_path
end

local function save_later()
  save_timer:stop()
  save_timer:start(SAVE_DELAY_MS, 0, vim.schedule_wrap(save))
end

local function prune(now)
  local count = 0

  for name, kind in vim.fs.dir(SESSIONS_DIR) do
    count = count + 1
    if count > SESSIONS_MAX then
      break
    end

    local path = SESSIONS_DIR .. '/' .. name
    local stat = vim.uv.fs_stat(path)
    if kind == 'file' and stat ~= nil and now - stat.mtime.sec > SESSION_AGE_MAX_S then
      os.remove(path)
    end
  end
end

local function on_suspend()
  save_timer:stop()
  save()
end

local function on_resume()
  reported_path = nil
  save()
end

-- lost TUI (server restart, SIGHUP) also exits with 'quit', but with 0 uis => keep for resume
local function on_leave()
  save_timer:stop()

  if vim.v.exitreason ~= 'quit' then
    return
  end
  if #vim.api.nvim_list_uis() == 0 then
    return
  end

  report 'clear=1'
  os.remove(session_path)
end

local group = vim.api.nvim_create_augroup('rex-resume', { clear = true })

local function start()
  if #vim.api.nvim_list_uis() == 0 then
    return
  end
  if vim.api.nvim_buf_get_name(0):find('/.git/', 1, true) then
    return
  end

  vim.fn.mkdir(SESSIONS_DIR, 'p')
  prune(os.time())

  -- resumed via -S => keep writing the same file
  if vim.startswith(vim.v.this_session, SESSIONS_DIR .. '/') then
    session_path = vim.v.this_session
  else
    session_path = ('%s/%d-%d.vim'):format(SESSIONS_DIR, os.time(), vim.fn.getpid())
  end

  save()

  vim.api.nvim_create_autocmd({ 'BufEnter', 'WinClosed', 'TabClosed', 'DirChanged', 'VimResized' }, { group = group, callback = save_later })
  vim.api.nvim_create_autocmd('VimSuspend', { group = group, callback = on_suspend })
  vim.api.nvim_create_autocmd('VimResume', { group = group, callback = on_resume })
  vim.api.nvim_create_autocmd('VimLeavePre', { group = group, callback = on_leave })
end

vim.api.nvim_create_autocmd('VimEnter', { group = group, once = true, callback = start })
