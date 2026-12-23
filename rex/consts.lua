-- rex config constants; `local consts = require("consts")`
local consts = {}

-- tmux `set -g prefix C-a`
consts.PREFIX = 'ctrl+a'
consts.SHELL = 'com.superlogical.terminal.shell'
consts.TERMINAL = 'com.superlogical.terminal'
consts.FILE_BROWSER = 'com.superlogical.fs.browser'

-- tmux display-popup -w 92% -h 92%, centered; { x, y, w, h } fractions
consts.POPUP_BOUNDS = { 0.04, 0.04, 0.92, 0.92 }
-- scratch => client.quick_terminal.toggle
-- consts.SCRATCH_LABEL = 'scratch'
-- -- one scratch pane for every session parks here while hidden; tmux `new-session -A -s scratch`
-- consts.SCRATCH_SESSION_LABEL = 'scratch'
-- floating popups owned by popups.lua; tmux shows one at a time, session save skips them
-- consts.POPUP_LABELS = { lazygit = true } -- => rxb_diff
-- consts.POPUP_LABELS = { rxb_diff = true } -- => + files
-- consts.POPUP_LABELS = { rxb_diff = true, files = true } -- => + rxb_task
consts.POPUP_LABELS = { rxb_diff = true, rxb_task = true, files = true } -- [consts.SCRATCH_LABEL] = true => no scratch

-- session save/restore => built-in session restore
-- consts.SESSIONS_PATH = os.getenv 'HOME' .. '/.local/state/rex-sessions.json'
-- consts.SESSIONS_MAX = 64
-- consts.LAYOUT_DEPTH_MAX = 32

return consts
