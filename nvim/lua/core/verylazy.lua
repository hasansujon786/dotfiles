require('nvim.lua.term_runner').setup({
  keymaps = {
    send = '<C-w><C-c>',
    send_focus = '<C-w><C-f>',
    rerun = '<C-w><C-w>',
    toggle = '<C-w><C-t>',
    close = '<C-w><C-q>',
  },
})
