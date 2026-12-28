-- Install: paste into your init.lua,
-- or save as ~/.config/nvim/plugin/multicursor-next.lua (sourced automatically).
--
-- KEYS (defaults)
--   Normal  s    Ctrl+D on a word: place a cursor at the start of the word under the
--                cursor and jump to its next whole-word match. Press again to add more.
--   Visual  s    Ctrl+D on a selection: add a cursor for the selection and select the
--                next match of the exact selected text. Press again to add more.
--   Visual  S    Ctrl+Shift+L: a cursor on every match of the selected text.
--
--   Normal  q=n  Skip a match.
--
-- With the default keys this REPLACES built-ins. Pick other keys below if
-- you use those.
--
-- Matching is exact: case-sensitive (ignores 'ignorecase'), literal (no regex), and
-- selections spanning several lines work.

local keys = {
  next_word = 'gb', -- normal mode: add cursor, go to next match of word
  next_selection = 'gb', -- visual mode: add cursor, go to next match of selection
  all_selection = 'gma', -- visual mode: cursor on every match of selection
  put_cursor_at_block = 'gmc', -- normal and visual mode: cursor on every line of current paragraph block
  select_every_match = 'gmm', -- normal and visual mode: toggles 'follow' mode
  skip_match = 'gmq', -- normal and visual mode: Skip a match.
}

if vim.fn.has('nvim-0.13') == 0 then
  return
end

local mc_ns = vim.api.nvim_create_namespace('nvim.multicursor')

-- Move the primary cursor onto an extra cursor's position, removing that extra cursor
local function take_primary(lnum, col)
  vim.api.nvim_win_set_cursor(0, { lnum, col })
  for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, mc_ns, { lnum - 1, col }, { lnum - 1, col }, {})) do
    vim.api.nvim_buf_del_extmark(0, mc_ns, m[1])
  end
end

-- Normal s: add a cursor at the current word, jump to its next whole-word match.
vim.keymap.set('n', keys.next_word, function()
  local word = vim.fn.expand('<cword>')
  if word == '' then
    return
  end
  vim.bo.follow = false -- off during the jump, so only the primary moves
  local pos = vim.fn.searchpos([[\<]], 'bcn', vim.fn.line('.'))
  vim.api.nvim_buf_set_extmark(0, mc_ns, pos[1] - 1, pos[2] - 1, {})
  -- like `*`, but exact case regardless of 'ignorecase'
  local pat = [[\V\C\<]] .. vim.fn.escape(word, [[\]]) .. [[\>]]
  vim.fn.setreg('/', pat)
  vim.v.searchforward = 1
  -- searchpos() moves the cursor without turning on 'hlsearch' like `n` would
  local m = vim.fn.searchpos(pat, 'W')
  if m[1] == 0 and vim.opt.wrapscan:get() then -- like `n`, wrap to the first match
    local save = vim.api.nvim_win_get_cursor(0)
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    m = vim.fn.searchpos(pat, 'cW')
    vim.api.nvim_win_set_cursor(0, save)
  end
  if m[1] == 0 then -- no next match: keep the cursor at the current word
    vim.bo.follow = true
    return
  end
  -- wrapped around onto an existing cursor: the primary takes its place
  take_primary(m[1], m[2] - 1)
  vim.bo.follow = true
end, { desc = 'Multicursor: add cursor and go to next match' })

-- Set the search pattern to the exact selected text. Returns selection start, end, pattern.
local function select_pattern()
  local s, e = vim.fn.getpos('v'), vim.fn.getpos('.')
  if s[2] > e[2] or (s[2] == e[2] and s[3] > e[3]) then
    s, e = e, s
  end
  local text = vim.fn.getregion(s, e, { type = vim.fn.mode() })
  local escaped = vim.tbl_map(function(l)
    return vim.fn.escape(l, [[\]])
  end, text)
  vim.fn.setreg('/', [[\V\C]] .. table.concat(escaped, [[\n]]))
  vim.bo.follow = false
  return s, e, vim.fn.getreg('/')
end

-- add a cursor for the selection and select the next match.
-- Cursors are placed with the native `zq` operator (not the extmark API), because only
-- `zq` gives each cursor its own selection. Placing cursors through the API can't do that
-- yet (neovim/neovim#42258).
vim.keymap.set('x', keys.next_selection, function()
  local s, e, pat = select_pattern()
  vim.cmd('normal! \27')
  -- run zq over the selection itself: this gives the new cursor its own selection
  vim.api.nvim_buf_set_mark(0, '<', s[2], s[3] - 1, {})
  vim.api.nvim_buf_set_mark(0, '>', e[2], e[3] - 1, {})
  vim.cmd('normal! gvzqgn')

  -- jump to the next match; wrap to the top if the selection is the last one
  vim.api.nvim_win_set_cursor(0, { e[2], e[3] - 1 })
  local m = vim.fn.searchpos(pat, 'W')
  if m[1] == 0 and vim.opt.wrapscan:get() then -- like `n`, wrap to the first match
    vim.api.nvim_win_set_cursor(0, { 1, 0 })
    m = vim.fn.searchpos(pat, 'c')
  end
  if m[1] == 0 then -- no further match: keep the selection as it was
    vim.cmd('normal! gv')
    vim.bo.follow = true
    return
  end

  take_primary(m[1], m[2] - 1)
  vim.cmd('normal! gn\27') -- the primary's own `gv` area is the new match
  vim.bo.follow = true
  -- Sent as if typed, so it repeats at every cursor and each one reselects its match.
  vim.api.nvim_feedkeys('gv', 'n', false)
end, { desc = 'Multicursor: add cursor and go to next match of selection' })

-- a cursor on every match of the selection.
vim.keymap.set('x', keys.all_selection, function()
  local s = select_pattern()
  vim.cmd('normal! \27')
  local view = vim.fn.winsaveview()
  vim.cmd('normal! ggVGzqgn')
  vim.fn.winrestview(view)
  take_primary(s[2], s[3] - 1)
  vim.cmd('normal! gn\27') -- the primary's own `gv` area is its match
  vim.bo.follow = true
  vim.api.nvim_feedkeys('gv', 'n', false) -- as if typed: selects the match at every cursor
end, { desc = 'Multicursor: add cursor at every match of selection' })
vim.keymap.set('n', keys.all_selection, 'zq*', { desc = 'Multicursor: add cursor at every match of <cword>' })

vim.keymap.set('n', keys.put_cursor_at_block, 'vipQ', { desc = 'Multicursor: Put cursor at every line' })
vim.keymap.set('x', keys.put_cursor_at_block, 'Q', { desc = 'Multicursor: Put cursor at every line' })

vim.keymap.set({ 'n', 'x' }, keys.select_every_match, 'zqgn', { desc = 'Multicursor: Put cursor at every match' })

vim.keymap.set({ 'n', 'x' }, keys.skip_match, function()
  if vim.bo.follow then
    return 'q=n<Cmd>noh<CR>q='
  end
  return 'n<Cmd>noh<CR>'
end, { desc = 'Multicursor: Skip a match', expr = true })

-- -- Stop, clear, redraw. Basically `:h CTRL-C` and `:h CTRL-L-default`.
-- local mc_clear = 'call nvim_buf_clear_namespace(0, nvim_create_namespace("nvim.multicursor"), 0, -1)'
-- local clear_cmds = { 'silent normal! <C-c>', 'let v:hlsearch = 0', 'diffupdate', mc_clear, 'silent normal! <C-l>' }
-- if vim.fn.has('nvim-0.13') == 0 then
--   table.remove(clear_cmds, 4)
-- end
-- {'<C-q>', '<Cmd>' .. table.concat(clear_cmds, '<CR><Cmd>') .. '<CR>', desc = 'Stop, clear, redraw' },

-- one two three four five six seven

-- - "zqw": every word.
-- - "zqgn": every match.
-- - "zq*gvc" changes each match of the word under the cursor.

-- Examples:
-- - "vipzqw": each word in the paragraph.
-- - "vipzqj" (or "zq+"): each line.
-- - "vipzq*": each match.
-- - "<C-V>3jzql": each line of the blockwise column.

-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
-- class User extends UserParent
