-- nvim reports `nvim -S <session>` over OSC 7577 => nvim/lua/custom/rex_resume.lua
-- -S sources the file as a script => trust only nvim's own sessions dir
rex.set('resume.trust.nvim', {
  command = { 'nvim', '-S', rex.match.under '~/.local/state/nvim/sessions' },
})
