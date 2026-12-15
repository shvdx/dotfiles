-- tab goto by index in this session; client.tab.goto indexes every session's tabs in the sidebar
local TAB_INDEX_MAX = 9

-- tab `index` (1-based, session window order) => active tab; index past last tab => no-op like tmux
-- session.focus_window => server active tab only; app keeps its own tab => queue client actions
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

  local windows = view.windows or {}
  if windows[index] == nil then
    return
  end

  if ctx.server == nil then
    rex.client.queue('session.select', { session_id = ctx.session_id, window_id = windows[index].window_id })
    return
  end

  -- remote: app looks session ids up on the local server => "not found"; client.perform => Remote Control
  -- => id-less steps from the active tab (app syncs it to active_window_id)
  local active = nil
  for i, window in ipairs(windows) do
    if window.window_id == view.active_window_id then
      active = i
    end
  end
  assert(active ~= nil)

  -- collapsed session => next/previous no-op; id-less expand => selected session
  rex.client.queue 'session.expand'
  local step = index > active and 'client.tab.next' or 'client.tab.previous'
  for _ = 1, math.abs(index - active) do
    rex.client.queue(step)
  end
end

rex.action {
  name = 'tab_goto',
  title = 'Go to Tab in Session',
  run = function(ctx, args)
    tab_goto(ctx, args.index)
  end,
}

-- tmux switch-client -l; focus history is per server => local sessions only
-- remote or no other session in history => session.previous (sidebar order)
local function session_last(ctx)
  assert(ctx.session_id ~= nil)

  if ctx.server ~= nil then
    rex.client.queue 'session.previous'
    return
  end

  local last, err = rex.call('focus_history.reverse', { not_session_id = ctx.session_id })
  if err ~= nil then
    error(err, 0)
  end
  if last == nil or last.session_id == nil then
    rex.client.queue 'session.previous'
    return
  end
  assert(last.session_id ~= ctx.session_id)

  rex.client.queue('session.select', { session_id = last.session_id, window_id = last.window_id })
end

rex.action {
  name = 'session_last',
  title = 'Go to Last Session',
  run = function(ctx)
    session_last(ctx)
  end,
}
