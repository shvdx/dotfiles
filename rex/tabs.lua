-- tab goto by index in this session; client.tab.goto indexes every session's tabs in the sidebar
local TAB_INDEX_MAX = 9

-- id of the one app client labelled `label` in client.list `result`
local function app_client_id(result, label)
  assert(label ~= nil)
  local found = nil
  for _, client in ipairs(result.clients or {}) do
    if client.info ~= nil then
      if client.info.kind == 'app' and client.info.label == label then
        -- same label on 2 apps => can't tell ours apart
        assert(found == nil, 'session_select: 2+ apps labelled ' .. label)
        found = client.client_id
      end
    end
  end
  if found == nil then
    error('session_select: no app labelled ' .. label .. ' on the session server', 0)
  end
  return found
end

-- session.select `args` on the pressing app
-- session.focus_window => server active tab only; app keeps its own tab => client action
local function session_select(ctx, args)
  assert(args.session_id ~= nil)
  if ctx.server == nil then
    rex.client.queue('session.select', args)
    return
  end

  -- app resolves ids on the server it got the request from => remote id via local "not found"
  -- => client.perform through the session's server, on our app's client there (same label)
  -- rex.client => local server; rex.call => session's server
  local here, err_inspect = rex.client.inspect {}
  if err_inspect ~= nil then
    error(err_inspect, 0)
  end
  assert(here.client.info.label ~= nil)

  local remote = rex.server(ctx.server)
  local there, err_list = remote.call('client.list', {})
  if err_list ~= nil then
    error(err_list, 0)
  end

  local client_id = app_client_id(there, here.client.info.label)
  local _, err_perform = remote.call('client.perform', {
    client_id = client_id,
    action = 'session.select',
    args = args,
    origin = ctx.origin,
  })
  if err_perform ~= nil then
    error(err_perform, 0)
  end
end

-- tab `index` (1-based, session window order) => active tab; index past last tab => no-op like tmux
local function tab_goto(ctx, index)
  assert(ctx.session_id ~= nil)
  assert(type(index) == 'number')
  assert(index == math.floor(index))
  assert(index >= 1)
  assert(index <= TAB_INDEX_MAX)

  local view, err = rex.call('session.view', { session_id = ctx.session_id })
  if err ~= nil then
    error(err, 0)
  end

  local window = (view.windows or {})[index]
  if window == nil then
    return
  end
  assert(window.window_id ~= nil)

  session_select(ctx, { session_id = ctx.session_id, window_id = window.window_id })
end

rex.action {
  name = 'tab_goto',
  title = 'Go to Tab in Session',
  run = function(ctx, args)
    tab_goto(ctx, args.index)
  end,
}
