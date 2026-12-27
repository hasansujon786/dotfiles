local Path = require('plenary.path')

local is_windows = require('hasan.utils').is_windows()
local is_mac = require('hasan.utils').is_mac()
local os_sep = is_windows and '\\' or '/'

local M = {}

M.get_root_dir = function()
  return vim.loop.cwd()
end

--- @param buffer number
--- @return string
M.get_buf_name_relative = function(buffer)
  return Path:new(vim.api.nvim_buf_get_name(buffer)):make_relative(M.get_root_dir())
end

function M.convert_path_to_windows(path)
  return path:gsub('/', '\\')
end

function M.resolve_relative_path(base, relative)
  base = vim.fs.normalize(base)
  relative = vim.fs.normalize(relative)
  local base_parts = vim.split(base, '/', { plain = true })

  for part in relative:gmatch('[^/]+') do
    if part == '..' then
      table.remove(base_parts)
    elseif part ~= '.' then
      table.insert(base_parts, part)
    end
  end
  return table.concat(base_parts, '/')
end

function M.get_relative_path(current_path, asset_path)
  local type = require('hasan.utils.file').get_path_type(current_path)

  local from_parts = vim.split(current_path, '/', { plain = true })
  local to_parts = vim.split(asset_path, '/', { plain = true })

  if type == 'file' then
    table.remove(from_parts) -- Remove filename
  end

  -- Find common ancestor
  local common_idx = 1
  while from_parts[common_idx] and to_parts[common_idx] and from_parts[common_idx] == to_parts[common_idx] do
    common_idx = common_idx + 1
  end

  -- Construct relative path
  local up_moves = #from_parts - (common_idx - 1)
  local prefix = up_moves == 0 and './' or ('../'):rep(up_moves)

  return prefix .. table.concat(vim.list_slice(to_parts, common_idx), '/')
end

M.config_root = function()
  local pvim_config = os.getenv('PVIM')
  if pvim_config then
    return pvim_config .. '/config'
  end

  local config = vim.fn.stdpath('config')
  if type(config) == 'table' then
    return config[1]
  end
  return config
end

M.open_settings = function()
  local path = vim.fs.normalize(M.config_root() .. '/lua/core/state.lua')
  vim.cmd.split(path)
end

function M.dir_exists(cwd)
  -- Expand ~ to the home directory
  local expanded_path = cwd:gsub('^~', vim.fn.expand('$HOME'))
  local stat = vim.uv.fs_stat(expanded_path)
  return stat and stat.type == 'directory' or false
end

M.path_exists = function(fname, cwd)
  cwd = cwd and cwd or M.get_root_dir()
  local fpath = Path:new(cwd, fname)
  return fpath:exists(), fpath
end

M.is_file_exist = function(path)
  local f = io.open(path, 'r')
  if f ~= nil then
    io.close(f)
    return true
  else
    return false
  end
end

M.get_relative_fname = function()
  local fname = vim.fn.expand('%:p')
  return fname:gsub(vim.fn.getcwd() .. '/', '')
end

M.reload_ahk = function()
  vim.system({ 'explorer', 'C:\\Users\\hasan\\dotfiles\\scripts\\ahk\\reload.ahk' }, { text = true }):wait()
end

M.read_file = function(path)
  local fd = vim.loop.fs_open(path, 'r', 438)
  if fd == nil then
    return
  end

  local stat = vim.loop.fs_fstat(fd)
  if stat == nil then
    return
  end

  local data = vim.loop.fs_read(fd, stat.size, 0)
  vim.loop.fs_close(fd)

  return data
end

-- write_file writes the given string into given file
-- @tparam string path The path of the file
-- @tparam string content The content to be written in the file
-- @tparam string mode The mode for opening the file, e.g. 'w+'
M.write_file = function(path, content, mode)
  -- 644 sets read and write permissions for the owner, and it sets read-only
  -- mode for the group and others.
  vim.loop.fs_open(path, mode, tonumber('644', 8), function(err, fd)
    if not err then
      local fpipe = vim.loop.new_pipe(false)
      if fpipe == nil then
        return
      end

      vim.loop.pipe_open(fpipe, fd)
      vim.loop.write(fpipe, content)
    end
  end)
end

function M.openInCode(only_file)
  local positin = vim.api.nvim_win_get_cursor(0)
  local buf = vim.api.nvim_buf_get_name(0)
  local cmd = ''

  if only_file then
    cmd = string.format('! code --goto "%s":%d:%d', buf, positin[1], positin[2] + 1)
  else
    cmd = string.format('! code "%s" --goto "%s":%d:%d', vim.loop.cwd(), buf, positin[1], positin[2] + 1)
  end
  vim.cmd(cmd)
end

local js = {
  comment = '\\/\\/',
  log = 'console.log(',
}
local filetype_options = {
  lua = {
    comment = '--',
    log = 'print(',
  },
  dart = {
    comment = '\\/\\/',
    log = 'print(',
  },
  yaml = {
    comment = '\\#',
  },
  javascript = js,
  typescript = js,
  javascriptreact = js,
  typescriptreact = js,
}

function M.delete_lines_with(what_to_delete)
  local opts = filetype_options[vim.bo.filetype]
  if not opts or not opts[what_to_delete] then
    return
  end

  local prefix = '^\\s*'
  vim.cmd('g/' .. prefix .. opts[what_to_delete] .. '/d')
end

-- M.delete_all_lines_with('comment')
-- M.delete_all_lines_with('log')
-- require('hasan.utils.file').delete_lines_with('comment')

function M.reload()
  if vim.bo.buftype == '' then
    -- if vim.fn.exists(':LspStop') ~= 0 then
    --   vim.cmd('LspStop')
    -- end

    for name, _ in pairs(package.loaded) do
      if name:match('^config') or name:match('^hasan') or name:match('^core') then
        package.loaded[name] = nil
        R(name)
        -- P(name)
      end
    end
    print('Neovim reloaded')
  end
end

local qlook = { args = nil }

function M.quicklook(args)
  qlook.args = args

  if require('hasan.utils').is_windows() then
    local quicklook_path = vim.fn.exepath('quicklook.exe')
    if quicklook_path == '' then
      vim.notify('QuickLook is not found in the system', 'error', { title = 'QuickLook' })
      return
    end

    require('hasan.utils.async').async_cmd(quicklook_path, args, function(is_ok, _)
      if not is_ok then
        vim.notify('There someting went wrong while opening QuickLook', vim.log.levels.WARN, { title = 'QuickLook' })
        return
      end
    end, {})
  elseif require('hasan.utils').is_mac() then
    -- vim.fn.jobstart({ 'open', '-a', 'Preview', unpack(args or {}) })
    vim.fn.jobstart({ 'qlmanage', '-p', unpack(args or {}) })
  elseif require('hasan.utils').is_linux() then
    local files = args or {}
    if #files == 0 then
      return
    end

    local opener = nil
    local opener_args = {}
    if vim.fn.executable('xdg-open') == 1 then
      opener = 'xdg-open'
    elseif vim.fn.executable('gio') == 1 then
      opener = 'gio'
      opener_args = { 'open' }
    else
      for _, viewer in ipairs({ 'sxiv', 'nsxiv', 'feh', 'eog', 'loupe', 'ristretto', 'imv' }) do
        if vim.fn.executable(viewer) == 1 then
          opener = viewer
          break
        end
      end
    end

    if not opener then
      vim.notify('No file opener found (install xdg-open)', vim.log.levels.ERROR, { title = 'QuickLook' })
      return
    end

    for _, file in ipairs(files) do
      local cmd = { opener }
      vim.list_extend(cmd, opener_args)
      table.insert(cmd, file)
      vim.fn.jobstart(cmd, { detach = true })
    end
  else
    vim.notify('QuickLook is not supported on this system', vim.log.levels.WARN, { title = 'QuickLook' })
  end
end

function M.quicklook_toggle()
  M.quicklook(qlook.args)
end

---Open files/folder in system explorer
---@param file string
---@param opts? {reveal?:boolean, args?:string[], wait?:number}
function M.system_open(file, opts)
  opts = opts or {}
  local args = opts.args or {}

  if is_windows then
    file = file:gsub('/', '\\')
    local explorer_args = opts.reveal and ('/select,' .. file) or file
    vim.fn.jobstart({
      'powershell',
      '-NoProfile',
      '-WindowStyle',
      'Hidden',
      '-Command',
      'Start-Process',
      string.format("explorer.exe '%s'", explorer_args),
    })
  elseif is_mac then
    if opts.reveal then
      -- `open -R` reveals the file in Finder, selecting it
      table.insert(args, '-R')
    end
    table.insert(args, file)
    vim.fn.jobstart({ 'open', unpack(args) })
  else
    -- Linux: no universal "reveal and select" command like Finder/Explorer.
    -- Try common file managers that support selecting a file first,
    -- falling back to xdg-open on the containing directory (or file).
    local target = file
    local cmd = nil

    if opts.reveal then
      -- Try Nautilus (GNOME Files) - supports selecting the file
      if vim.fn.executable('nautilus') == 1 then
        cmd = { 'nautilus', '--select', file }
      -- Try Nemo (Cinnamon) - also supports --select? Not reliably; fall back
      elseif vim.fn.executable('nemo') == 1 then
        cmd = { 'nemo', file }
      -- Try dolphin (KDE) - supports --select
      elseif vim.fn.executable('dolphin') == 1 then
        cmd = { 'dolphin', '--select', file }
      -- Try thunar (XFCE) - no select support, open parent dir
      elseif vim.fn.executable('thunar') == 1 then
        cmd = { 'thunar', vim.fn.fnamemodify(file, ':h') }
      end
    end

    if not cmd then
      -- Fallback: xdg-open the containing directory if revealing,
      -- otherwise xdg-open the file/target itself.
      target = opts.reveal and vim.fn.fnamemodify(file, ':h') or file
      table.insert(args, target)
      cmd = { 'xdg-open', unpack(args) }
    end

    vim.fn.jobstart(cmd)
  end
end

---Check if path is file or directory
---@param path any
---@return "file"|"directory"|nil
function M.get_path_type(path)
  local stat = vim.uv.fs_stat(path)
  if stat then
    if stat.type == 'file' then
      return 'file'
    elseif stat.type == 'directory' then
      return 'directory'
    end
  end
  return nil
end

---Crate file
---@param file_path string
---@param default_text string|nil
M.create_file = function(file_path, default_text)
  local fd = vim.uv.fs_open(file_path, 'w', 438) -- 438 = 0o666 permission
  if not fd then
    vim.notify('Error: Could not create ' .. file_path, 'error')
    return
  end

  if default_text then
    vim.uv.fs_write(fd, default_text)
  end
  vim.uv.fs_close(fd)
end

function M.create_from_tree(base_path, tree, callback)
  local function create_node(path, node)
    if node.type == 'file' then
      M.create_file(path, node.content)
    else
      -- Create directory
      vim.uv.fs_mkdir(path, 511) -- 511 = 0o777 permissions

      -- Recursively create children
      if node.children then
        for _, child in ipairs(node.children) do
          create_node(path .. '/' .. child.name, child)
        end
      end
    end
  end

  -- Start processing the tree
  for _, node in ipairs(tree) do
    create_node(base_path .. '/' .. node.name, node)
  end

  -- Call the callback function if provided
  if callback then
    callback()
  end
end

return M

-- del lines            %s/\v(print).*/
-- insert end of lines  %s/\v(regex).*\zs/ \1
-- wrap all lines with quote %s/^\|$/'/g

-- :g/\zs-- /d only first match from a line
-- :g/foo/d - Delete all lines containing the string “foo”. ...
-- :g!/foo/d - Delete all lines not containing the string “foo”.
-- :g/^#/d - Remove all comments from a Bash script. ...
-- :g/^$/d - Remove all blank lines. ...
-- :g/^\s*$/d - Remove all blank lines.
