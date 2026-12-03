local M = {}

---@type number?
local pane_id = nil

---@class WezHistoryEntry
---@field cmd string
---@field cwd? string

---@type WezHistoryEntry[]
local history = {}

---@class WezRunnerConfig
---@field direction? "horizontal"|"right"|"left"|"top"|"bottom" Split direction (default: "horizontal")
---@field percent? number Split size percentage 1-99 (default: 50)
---@field restart_delay? number Default delay in ms between Ctrl+C and rerun (default: 150)
---@field save_on_send? boolean Save modified file buffers before sending commands (default: false)
---@field default_keymaps? boolean Register <leader>w* keymaps automatically (default: true)
---@field keymaps? table<string, string|false> Override individual keymaps (set to false to disable)

---@class WezRunnerSendOpts
---@field focus? boolean Whether to focus the runner pane (default: false)
---@field cwd? string Optional directory to start the split in or cd into
---@field record? boolean Whether to record this command in session history (default: true)
---@field delay? number Custom defer time in milliseconds for restart()

---@type WezRunnerConfig
local config = {
  direction = 'horizontal',
  percent = 50,
  restart_delay = 150,
  save_on_send = false,
  default_keymaps = true,
  keymaps = {
    send = '<leader>ws',
    send_focus = '<leader>wS',
    rerun = '<leader>wr',

    focus = false, -- '<leader>wf',
    toggle = false, -- '<leader>wt',
    clear = false, -- '<leader>wl',
    close = false, -- '<leader>wq',

    cmd = false, -- '<leader>wc',
    history = false, -- '<leader>wh',
    stop = false, -- '<leader>wx',
    restart = false, -- '<leader>wR',
  },
}

--- Get the pane ID where Neovim is currently running
---@return string?
local function get_current_pane_id()
  if vim.env.WEZTERM_PANE and vim.env.WEZTERM_PANE ~= '' then
    return vim.env.WEZTERM_PANE
  end

  local res = vim.system({ 'wezterm', 'cli', 'list-clients', '--format', 'json' }, { text = true }):wait()
  if res.code == 0 and res.stdout then
    local ok, clients = pcall(vim.json.decode, res.stdout)
    if ok and type(clients) == 'table' and clients[1] and clients[1].focused_pane_id then
      return tostring(clients[1].focused_pane_id)
    end
  end
  return nil
end

--- Fetch metadata for a specific pane ID from WezTerm
---@param id number?
---@return table?
local function get_pane_info(id)
  if not id then
    return nil
  end
  local res = vim.system({ 'wezterm', 'cli', 'list', '--format', 'json' }, { text = true }):wait()
  if res.code ~= 0 or not res.stdout then
    return nil
  end

  local ok, panes = pcall(vim.json.decode, res.stdout)
  if not ok or type(panes) ~= 'table' then
    return nil
  end

  for _, p in ipairs(panes) do
    if p.pane_id == id then
      return p
    end
  end
  return nil
end

--- Check if the cached pane still exists in WezTerm
---@param id number?
---@return boolean
local function pane_exists(id)
  return get_pane_info(id) ~= nil
end

--- Record a command in deduplicated session history (newest at index 1)
---@param cmd string
---@param cwd? string
local function record_history(cmd, cwd)
  for i, entry in ipairs(history) do
    if entry.cmd == cmd and entry.cwd == cwd then
      table.remove(history, i)
      break
    end
  end
  table.insert(history, 1, { cmd = cmd, cwd = cwd })
end

--- Save current buffer if it is a normal, modified, named file buffer
local function maybe_save_buffer()
  if not config.save_on_send then
    return
  end
  if vim.bo.buftype == '' and vim.bo.modified and vim.api.nvim_buf_get_name(0) ~= '' then
    vim.cmd('silent! update')
  end
end

--- Get the existing runner pane or create a new split
---@param opts? WezRunnerSendOpts
---@return number?, boolean created True if a brand-new pane was just spawned
function M.get_or_create_pane(opts)
  local should_focus = opts and opts.focus or false
  local cwd = opts and opts.cwd and vim.fn.expand(opts.cwd) or nil

  if pane_exists(pane_id) then
    if should_focus then
      vim.system({ 'wezterm', 'cli', 'activate-pane', '--pane-id', tostring(pane_id) }):wait()
    end
    return pane_id, false
  end

  local nvim_pane = not should_focus and get_current_pane_id() or nil
  local split_cmd = {
    'wezterm',
    'cli',
    'split-pane',
    '--' .. config.direction,
    '--percent',
    tostring(config.percent),
  }

  if cwd and cwd ~= '' then
    table.insert(split_cmd, '--cwd')
    table.insert(split_cmd, cwd)
  end

  local res = vim.system(split_cmd, { text = true }):wait()
  if res.code == 0 and res.stdout then
    pane_id = tonumber(vim.trim(res.stdout))

    if not should_focus and nvim_pane then
      vim.system({ 'wezterm', 'cli', 'activate-pane', '--pane-id', nvim_pane }):wait()
    end

    return pane_id, true
  end

  vim.notify('Failed to split WezTerm pane: ' .. (res.stderr or ''), vim.log.levels.ERROR)
  return nil, false
end

--- Send a command string to the dedicated WezTerm pane
---@param cmd string
---@param opts? WezRunnerSendOpts
function M.send(cmd, opts)
  local clean_cmd = cmd:gsub('[\r\n]+$', '')
  if vim.trim(clean_cmd) == '' then
    return
  end

  maybe_save_buffer()

  local id, created = M.get_or_create_pane(opts)
  if not id then
    return
  end

  if not opts or opts.record ~= false then
    record_history(clean_cmd, opts and opts.cwd or nil)
  end

  -- Unzoom Neovim's pane if the runner was hidden via M.toggle()
  local nvim_pane = get_current_pane_id()
  if nvim_pane then
    vim.system({ 'wezterm', 'cli', 'zoom-pane', '--pane-id', nvim_pane, '--unzoom' }):wait()
  end

  local newline = vim.fn.has('win32') == 1 and '\r' or '\n'
  local exec_cmd = clean_cmd

  -- If pane already existed and cwd=... was explicitly passed, cd into it first
  if not created and opts and opts.cwd and opts.cwd ~= '' then
    local expanded_cwd = vim.fn.expand(opts.cwd)
    exec_cmd = string.format('cd %s && %s', vim.fn.shellescape(expanded_cwd), exec_cmd)
  end

  vim.system({
    'wezterm',
    'cli',
    'send-text',
    '--pane-id',
    tostring(id),
    '--no-paste',
    exec_cmd .. newline,
  })
end

--- Re-run the most recently sent command
---@param opts? WezRunnerSendOpts
function M.rerun(opts)
  local last = history[1]
  if not last then
    vim.notify('WezTerm: No previous command in history', vim.log.levels.WARN)
    return
  end

  M.send(last.cmd, {
    focus = opts and opts.focus or false,
    cwd = (opts and opts.cwd) or last.cwd,
  })
end

--- Open a picker to select and re-run a command from session history
---@param opts? WezRunnerSendOpts
function M.history(opts)
  if #history == 0 then
    vim.notify('WezTerm: Command history is empty', vim.log.levels.WARN)
    return
  end

  vim.ui.select(history, {
    prompt = 'WezTerm History:',
    format_item = function(item)
      local preview = item.cmd:gsub('\n', ' ↵ ')
      if item.cwd then
        return string.format('[%s] %s', item.cwd, preview)
      end
      return preview
    end,
  }, function(choice)
    if choice then
      M.send(choice.cmd, {
        focus = opts and opts.focus or false,
        cwd = choice.cwd,
      })
    end
  end)
end

--- Send Ctrl+C (SIGINT) to stop the currently running process in the runner pane
function M.stop()
  if not pane_exists(pane_id) then
    return
  end

  vim
    .system({
      'wezterm',
      'cli',
      'send-text',
      '--pane-id',
      tostring(pane_id),
      '--no-paste',
      '\x03',
    })
    :wait()
end

--- Send Ctrl+C and re-run the last command after a configurable defer delay
---@param opts? WezRunnerSendOpts
function M.restart(opts)
  if not history[1] then
    vim.notify('WezTerm: No previous command to restart', vim.log.levels.WARN)
    return
  end

  local delay = (opts and opts.delay) or config.restart_delay or 150

  M.stop()
  vim.defer_fn(function()
    M.rerun(opts)
  end, delay)
end

--- Clear the runner pane screen (Ctrl+L)
function M.clear()
  if not pane_exists(pane_id) then
    return
  end

  vim.system({
    'wezterm',
    'cli',
    'send-text',
    '--pane-id',
    tostring(pane_id),
    '--no-paste',
    '\x0c',
  })
end

--- Focus the runner pane (creates it if it does not exist yet)
function M.focus_runner()
  local nvim_pane = get_current_pane_id()
  if nvim_pane then
    vim.system({ 'wezterm', 'cli', 'zoom-pane', '--pane-id', nvim_pane, '--unzoom' }):wait()
  end
  M.get_or_create_pane({ focus = true })
end

--- Hide or reveal the runner pane without killing its running process
function M.toggle()
  if not pane_exists(pane_id) then
    M.get_or_create_pane({ focus = false })
    return
  end

  local nvim_pane = get_current_pane_id()
  if not nvim_pane then
    return
  end

  local nvim_info = get_pane_info(tonumber(nvim_pane))
  if nvim_info and nvim_info.is_zoomed then
    vim.system({ 'wezterm', 'cli', 'zoom-pane', '--pane-id', nvim_pane, '--unzoom' }):wait()
  else
    vim.system({ 'wezterm', 'cli', 'zoom-pane', '--pane-id', nvim_pane, '--zoom' }):wait()
  end
end

--- Destroy the runner pane and clear the cached ID
function M.close()
  if pane_exists(pane_id) then
    vim.system({ 'wezterm', 'cli', 'kill-pane', '--pane-id', tostring(pane_id) }):wait()
  end
  pane_id = nil
end

--- Extract `cwd=...` and `delay=...` flags from command arguments
---@param args string[]
---@return { cwd?: string, delay?: number } flags, string[] remaining_args
local function parse_flags(args)
  local flags = {}
  local remaining = {}

  for _, arg in ipairs(args) do
    local cwd_val = arg:match('^cwd=(.+)$')
    local delay_val = arg:match('^delay=(%d+)$')

    if cwd_val then
      flags.cwd = cwd_val
    elseif delay_val then
      flags.delay = tonumber(delay_val)
    else
      table.insert(remaining, arg)
    end
  end

  return flags, remaining
end

local function command_completion(arg_lead, cmd_line)
  local parts = vim.split(cmd_line, '%s+')
  if #parts <= 2 then
    local items = {
      'send',
      'cmd',
      'rerun',
      'history',
      'stop',
      'restart',
      'clear',
      'focus',
      'toggle',
      'close',
      'cwd=',
    }
    return vim.tbl_filter(function(item)
      return vim.startswith(item, arg_lead)
    end, items)
  end

  if parts[2] == 'restart' then
    local restart_items = { 'delay=', 'cwd=' }
    return vim.tbl_filter(function(item)
      return vim.startswith(item, arg_lead)
    end, restart_items)
  end

  local cwd_prefix = arg_lead:match('^cwd=(.*)$')
  if cwd_prefix then
    local dirs = vim.fn.getcompletion(cwd_prefix, 'dir')
    return vim.tbl_map(function(d)
      return 'cwd=' .. d
    end, dirs)
  end

  if vim.startswith('cwd=', arg_lead) then
    return { 'cwd=' }
  end

  return {}
end

local function wez_command(opts)
  local subcmd = opts.fargs[1]
  local focus = opts.bang

  local raw_args = {}
  local start_idx = 2
  if subcmd and (subcmd:match('^cwd=') or subcmd:match('^delay=')) then
    subcmd = 'send'
    start_idx = 1
  end
  for i = start_idx, #opts.fargs do
    table.insert(raw_args, opts.fargs[i])
  end

  local flags, remaining_args = parse_flags(raw_args)

  if not subcmd or subcmd == 'send' then
    local lines = vim.api.nvim_buf_get_lines(0, opts.line1 - 1, opts.line2, false)
    local text = table.concat(lines, '\n')
    if vim.trim(text) ~= '' then
      M.send(text, { focus = focus, cwd = flags.cwd })
    end
  elseif subcmd == 'cmd' then
    local inline_cmd = table.concat(remaining_args, ' ')
    if inline_cmd ~= '' then
      M.send(inline_cmd, { focus = focus, cwd = flags.cwd })
    else
      vim.ui.input({ prompt = 'WezTerm cmd: ' }, function(input)
        if input and input ~= '' then
          M.send(input, { focus = focus, cwd = flags.cwd })
        end
      end)
    end
  elseif subcmd == 'rerun' then
    M.rerun({ focus = focus, cwd = flags.cwd })
  elseif subcmd == 'history' then
    M.history({ focus = focus })
  elseif subcmd == 'stop' then
    M.stop()
  elseif subcmd == 'restart' then
    -- Accept either `delay=500` or bare `:Wez restart 500`
    local delay = flags.delay or tonumber(remaining_args[1])
    M.restart({ focus = focus, cwd = flags.cwd, delay = delay })
  elseif subcmd == 'clear' then
    M.clear()
  elseif subcmd == 'focus' then
    M.focus_runner()
  elseif subcmd == 'toggle' then
    M.toggle()
  elseif subcmd == 'close' then
    M.close()
  else
    vim.notify('Unknown :Wez subcommand: ' .. subcmd, vim.log.levels.ERROR)
  end
end

--- Register the unified :Wez user command
local function register_command()
  vim.api.nvim_create_user_command('Wez', function(opts)
    wez_command(opts)
  end, {
    nargs = '*',
    range = true,
    bang = true,
    desc = 'Control WezTerm runner pane',
    complete = function(arg_lead, cmd_line)
      return command_completion(arg_lead, cmd_line)
    end,
  })
end

--- Register default keymaps unless disabled in setup()
local function register_keymaps()
  if not config.default_keymaps then
    return
  end

  local km = config.keymaps
  if km == nil then
    return
  end

  if km.send then
    vim.keymap.set({ 'n', 'x' }, km.send, ':Wez send<CR>', { silent = true, desc = 'WezTerm: Send line or selection' })
  end
  if km.send_focus then
    vim.keymap.set({ 'n', 'x' }, km.send_focus, ':Wez! send<CR>', { silent = true, desc = 'WezTerm: Send and focus' })
  end
  if km.cmd then
    vim.keymap.set('n', km.cmd, '<cmd>Wez cmd<CR>', { desc = 'WezTerm: Send custom command' })
  end
  if km.rerun then
    vim.keymap.set('n', km.rerun, '<cmd>Wez rerun<CR>', { desc = 'WezTerm: Rerun last command' })
  end
  if km.history then
    vim.keymap.set('n', km.history, '<cmd>Wez history<CR>', { desc = 'WezTerm: Command history' })
  end
  if km.stop then
    vim.keymap.set('n', km.stop, '<cmd>Wez stop<CR>', { desc = 'WezTerm: Stop process (Ctrl+C)' })
  end
  if km.restart then
    vim.keymap.set('n', km.restart, '<cmd>Wez restart<CR>', { desc = 'WezTerm: Restart last command' })
  end
  if km.focus then
    vim.keymap.set('n', km.focus, '<cmd>Wez focus<CR>', { desc = 'WezTerm: Focus runner pane' })
  end
  if km.toggle then
    vim.keymap.set('n', km.toggle, '<cmd>Wez toggle<CR>', { desc = 'WezTerm: Toggle runner pane visibility' })
  end
  if km.clear then
    vim.keymap.set('n', km.clear, '<cmd>Wez clear<CR>', { desc = 'WezTerm: Clear runner pane' })
  end
  if km.close then
    vim.keymap.set('n', km.close, '<cmd>Wez close<CR>', { desc = 'WezTerm: Close/kill runner pane' })
  end
end

--- Initialize the WezTerm runner module
---@param opts? WezRunnerConfig
function M.setup(opts)
  config = vim.tbl_deep_extend('force', config, opts or {})
  register_command()
  register_keymaps()
end

return M
