-- rex keybindings ported from tmux/tmux.conf
-- tmux window => rex tab; prefix => `PREFIX>` sequence
local consts = require 'consts'
local PREFIX = consts.PREFIX

-- prefix; C-a C-a => send-prefix
rex.bind(PREFIX .. '>' .. PREFIX, 'pane.send_key', { key = PREFIX })

-- --------------------------- UNBIND -------------------------------
-- app defaults replaced by prefix binds; unbound => key goes to the terminal;
-- key + action => no-op if a later app version rebinds the key
rex.unbind 'cmd+shift+left'
rex.unbind 'cmd+shift+right'
rex.unbind 'cmd+shift+up'
rex.unbind 'cmd+shift+down'

-- tabs => prefix c / shift+x, alt+n / alt+p
rex.unbind('cmd+t', 'client.tab.new')
rex.unbind('alt+cmd+w', 'client.tab.close')
rex.unbind('ctrl+tab', 'client.tab.next')
rex.unbind('shift+cmd+]', 'client.tab.next')
rex.unbind('ctrl+shift+tab', 'client.tab.previous')
rex.unbind('shift+cmd+[', 'client.tab.previous')

-- splits => prefix | \ - _
rex.unbind('cmd+d', 'pane.split.right')
rex.unbind('shift+cmd+d', 'pane.split.down')
rex.unbind('cmd+enter', 'pane.split.auto')

-- focus => prefix hjkl
rex.unbind('alt+cmd+left', 'pane.focus.left')
rex.unbind('alt+cmd+right', 'pane.focus.right')
rex.unbind('alt+cmd+up', 'pane.focus.up')
rex.unbind('alt+cmd+down', 'pane.focus.down')
rex.unbind('cmd+]', 'pane.focus_next')
rex.unbind('cmd+[', 'pane.focus_previous')

-- move => prefix alt+hjkl
rex.unbind('alt+shift+cmd+left', 'pane.move.left')
rex.unbind('alt+shift+cmd+right', 'pane.move.right')
rex.unbind('alt+shift+cmd+up', 'pane.move.up')
rex.unbind('alt+shift+cmd+down', 'pane.move.down')

-- zoom => prefix z
rex.unbind('shift+cmd+enter', 'pane.zoom')

-- command palette => prefix w
rex.unbind('shift+cmd+p', 'client.palette.toggle')

-- close pane => prefix x; cmd+w also holds client.close => drop whole key, else cmd+w closes window
rex.unbind 'cmd+w'
-- --------------------------- UNBIND -------------------------------

-- --------------------------- TMUX BIND -------------------------------
-- splits (| \ - _ on US layout), new tab; shift => opposite direction
rex.bind(PREFIX .. '>shift+\\', 'pane.split', { direction = 'right' })
rex.bind(PREFIX .. '>\\', 'pane.split', { direction = 'left' })
rex.bind(PREFIX .. '>-', 'pane.split', { direction = 'down' })
rex.bind(PREFIX .. '>shift+-', 'pane.split', { direction = 'up' })
rex.bind(PREFIX .. '>c', 'client.tab.new')

-- pane focus with prefix
rex.bind(PREFIX .. '>h', 'pane.focus', { direction = 'left' })
rex.bind(PREFIX .. '>j', 'pane.focus', { direction = 'down' })
rex.bind(PREFIX .. '>k', 'pane.focus', { direction = 'up' })
rex.bind(PREFIX .. '>l', 'pane.focus', { direction = 'right' })

-- pane move with prefix; alt => shift+l taken by session.previous
rex.bind(PREFIX .. '>alt+h', 'pane.move', { direction = 'left' })
rex.bind(PREFIX .. '>alt+j', 'pane.move', { direction = 'down' })
rex.bind(PREFIX .. '>alt+k', 'pane.move', { direction = 'up' })
rex.bind(PREFIX .. '>alt+l', 'pane.move', { direction = 'right' })

-- real pane move (re-split beside neighbor), not swap => panes.lua
rex.bind(PREFIX .. '>shift+left', 'pane_move', { direction = 'left' })
rex.bind(PREFIX .. '>shift+down', 'pane_move', { direction = 'down' })
rex.bind(PREFIX .. '>shift+up', 'pane_move', { direction = 'up' })
rex.bind(PREFIX .. '>shift+right', 'pane_move', { direction = 'right' })

-- resize without prefix (alt+shift+hjkl)
rex.bind('alt+shift+h', 'pane.resize', { direction = 'left', amount = 5 })
rex.bind('alt+shift+j', 'pane.resize', { direction = 'down', amount = 5 })
rex.bind('alt+shift+k', 'pane.resize', { direction = 'up', amount = 5 })
rex.bind('alt+shift+l', 'pane.resize', { direction = 'right', amount = 5 })

-- resize with prefix (alt+arrows); first step, then `resize` mode repeats until esc => panes.lua
-- rex.bind(PREFIX .. '>alt+left', 'pane.resize', { direction = 'left', amount = 5 }) -- => pane_resize_repeat
-- rex.bind(PREFIX .. '>alt+down', 'pane.resize', { direction = 'down', amount = 5 }) -- => pane_resize_repeat
-- rex.bind(PREFIX .. '>alt+up', 'pane.resize', { direction = 'up', amount = 5 }) -- => pane_resize_repeat
-- rex.bind(PREFIX .. '>alt+right', 'pane.resize', { direction = 'right', amount = 5 }) -- => pane_resize_repeat
rex.mode('resize', { exclusive = true })
for _, direction in ipairs { 'left', 'down', 'up', 'right' } do
  rex.bind(PREFIX .. '>alt+' .. direction, 'pane_resize_repeat', { direction = direction })
  rex.bind('resize/' .. direction, 'pane.resize', { direction = direction, amount = 5 })
  rex.bind('resize/alt+' .. direction, 'pane.resize', { direction = direction, amount = 5 })
end
for key, direction in pairs { h = 'left', j = 'down', k = 'up', l = 'right' } do
  rex.bind('resize/' .. key, 'pane.resize', { direction = direction, amount = 5 })
end
rex.bind('resize/=', 'pane.balance')
rex.bind('resize/enter', 'client.mode.exit')

-- tab navigation without prefix; tmux base-index 1; this session only => tabs.lua
for index = 1, 9 do
  rex.bind('alt+' .. index, 'tab_goto', { index = index })
end
rex.bind('alt+n', 'client.tab.next')
rex.bind('alt+p', 'client.tab.previous')
rex.bind('alt+shift+n', 'session.next')
rex.bind('alt+shift+p', 'session.previous')

-- quick actions
-- rex.bind(PREFIX .. '>x', 'pane.close') -- => pane_close
rex.bind(PREFIX .. '>x', 'pane_close')
rex.bind(PREFIX .. '>shift+x', 'client.tab.close')
rex.bind(PREFIX .. '>z', 'pane.zoom')
rex.bind(PREFIX .. '>=', 'pane.balance')
-- rex.bind(PREFIX .. '>f', 'pane.float') -- => pane_float
rex.bind(PREFIX .. '>f', 'pane_float')
-- rex.bind(PREFIX .. '>m', 'pane.minimize_floating') -- => float_minimize
-- rex.bind(PREFIX .. '>shift+m', 'pane.minimize_all_floating') -- => float_minimize_all
-- minimize => focus back on the tiled pane left for the float => panes.lua
rex.bind(PREFIX .. '>m', 'float_minimize')
rex.bind(PREFIX .. '>shift+m', 'float_minimize_all')

rex.bind(PREFIX .. '>shift+f', 'float_new')

-- tmux defaults: `!` break-pane, `o` next pane, `w` choose-tree; `<` `>` => swap-window -t -1/+1
rex.bind(PREFIX .. '>shift+1', 'pane.move_to_new_tab')
rex.bind(PREFIX .. '>o', 'pane.focus_next')
-- rex.bind(PREFIX .. '>w', 'pane.go_to') -- => client.palette.toggle
-- rex.bind(PREFIX .. '>w', 'tab_pick') -- => client.palette.toggle
rex.bind(PREFIX .. '>w', 'client.palette.toggle')
rex.bind(PREFIX .. '>shift+,', 'client.tab.move.backward')
rex.bind(PREFIX .. '>shift+.', 'client.tab.move.forward')
-- tmux copy-mode-vi C-u / C-d / g / G; prefix only enters `scroll` mode, then 0.3 page back / forward until esc
rex.mode('scroll', { exclusive = true })
for key, count in pairs { u = -0.3, d = 0.3 } do
  rex.bind(PREFIX .. '>ctrl+' .. key, 'client.mode.enter', { name = 'scroll' })
  rex.bind('scroll/ctrl+' .. key, 'client.scroll.pages', { count = count })
  rex.bind('scroll/' .. key, 'client.scroll.pages', { count = count })
end
rex.bind('scroll/g', 'client.scroll.top')
rex.bind('scroll/shift+g', 'client.scroll.bottom')
rex.bind('scroll/enter', 'client.mode.exit')

-- tmux copy-mode-vi; v / ctrl+v / y / $ match tmux.conf; `_` => `0` or `^` in rex
rex.bind(PREFIX .. '>[', 'pane.copy_mode.enter')
-- tmux.conf `_` start-of-line; mode name `copy_mode` unverified => app may not route it
rex.bind('copy_mode/shift+-', 'pane.copy_mode.move', { to = 'line_start' })

-- floats of this tab, minimized too => palette pick => shown + focused => panes.lua
rex.bind(PREFIX .. '>shift+w', 'float_pick')

-- floating pane snap, size kept: ctrl+hjkl => push to edge (corner => two edges), ctrl+c => center;
-- ctrl+f => fill (popup size) => panes.lua
for key, position in pairs {
  h = 'left',
  j = 'bottom',
  k = 'top',
  l = 'right',
  -- y = 'top_left', -- => ctrl+h, ctrl+k
  -- u = 'top_right', -- => ctrl+l, ctrl+k
  -- b = 'bottom_left', -- => ctrl+h, ctrl+j
  -- n = 'bottom_right', -- => ctrl+l, ctrl+j
  c = 'center',
  f = 'fill',
} do
  rex.bind(PREFIX .. '>ctrl+' .. key, 'float_place', { position = position })
end
-- floating pane: ctrl+shift+hjkl => resize right/bottom edge, then `float_resize` mode repeats until esc
rex.mode('float_resize', { exclusive = true })
for key, direction in pairs { h = 'left', j = 'down', k = 'up', l = 'right' } do
  rex.bind(PREFIX .. '>ctrl+shift+' .. key, 'float_resize_repeat', { direction = direction })
  rex.bind('float_resize/' .. key, 'float_resize', { direction = direction })
  rex.bind('float_resize/ctrl+shift+' .. key, 'float_resize', { direction = direction })
  rex.bind('float_resize/' .. direction, 'float_resize', { direction = direction })
end
rex.bind('float_resize/enter', 'client.mode.exit')

-- tmux M-k clear-history
rex.bind('alt+k', 'com.superlogical.terminal.clear')

-- nvim <M-j>; ESC j directly => works without option-as-alt (macOS option+j => ∆)
rex.bind('alt+j', 'com.superlogical.terminal.write', { data = '\27j' })

-- sessions; tmux `L` switch-client -l => session_last => tabs.lua
rex.bind(PREFIX .. '>s', 'session.switch')
-- rex.bind(PREFIX .. '>shift+l', 'session.previous') -- => session_last
rex.bind(PREFIX .. '>shift+l', 'session_last')
-- list modes active only while open; ctrl => plain j/k still types into the filter
for _, list in ipairs { 'switcher', 'palette', 'activity' } do
  rex.bind(list .. '/ctrl+j', 'client.list.next')
  rex.bind(list .. '/ctrl+k', 'client.list.previous')
end

-- tmux defaults: `,` rename-window, `$` rename-session (shift+4 on US layout)
rex.bind(PREFIX .. '>,', 'client.tab.rename')
rex.bind(PREFIX .. '>shift+4', 'session.rename')
-- pane name => float_pick rows
rex.bind(PREFIX .. '>.', 'pane.rename')

-- save all sessions => ~/.local/state/rex-sessions.json
-- rex.bind(PREFIX .. '>ctrl+s', 'session_save') -- => built-in session restore

-- popups
-- rex.bind('alt+l', 'lazygit_popup') -- => rxb_diff_popup
-- rex.bind('alt+l', 'rxb_diff_popup') -- => alt+d
rex.bind('alt+d', 'rxb_diff_popup')
rex.bind('alt+t', 'rxb_task_popup')
rex.bind('alt+e', 'files_popup')
rex.bind('alt+g', 'client.quick_terminal.toggle')
rex.bind('ctrl+`', 'client.visibility.toggle')

rex.bind(PREFIX .. '>r', 'client.config.reload')
