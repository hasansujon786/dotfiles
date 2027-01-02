-- persist-queue.lua
-- Saves the current mpv playlist on shutdown and restores it once on the next
-- empty startup. The queue is stored at ~/.local/state/mpv/last_queue.m3u.
-- Relative local paths are normalized to absolute paths so they restore correctly.

local mp = require('mp')
local utils = require('mp.utils')

local queue_file = mp.command_native({ 'expand-path', '~/.local/state/mpv/last_queue.m3u' })
local restored = false

local function is_url(path)
  return type(path) == 'string' and path:find('^%a[%w+.-]*://') ~= nil
end

local function is_absolute(path)
  return type(path) == 'string'
    and (path:sub(1, 1) == '/' or path:match('^%a:[/\\]') ~= nil)
end

local function ensure_parent_dir(path)
  local dir = utils.split_path(path)
  if dir and dir ~= '' then
    os.execute('mkdir -p ' .. string.format('%q', dir))
  end
end

-- Save the current playlist when mpv closes
mp.register_event('shutdown', function()
  local playlist = mp.get_property_native('playlist')
  if not playlist or #playlist == 0 then
    os.remove(queue_file)
    return
  end

  ensure_parent_dir(queue_file)

  local cwd = mp.get_property('working-directory') or ''
  local file = io.open(queue_file, 'w')
  if not file then
    mp.msg.warn('persist-queue: failed to write ' .. queue_file)
    return
  end

  for _, item in ipairs(playlist) do
    local path = item.filename
    if type(path) == 'string' and path ~= '' then
      if not is_url(path) and not is_absolute(path) then
        path = utils.join_path(cwd, path)
      end
      file:write(path .. '\n')
    end
  end

  file:close()
end)

-- Reload the saved queue once if mpv is launched with no files/arguments
mp.register_event('idle', function()
  if restored then return end
  if mp.get_property_number('playlist-count', 0) ~= 0 then
    restored = true
    return
  end

  local file = io.open(queue_file, 'r')
  if not file then
    restored = true
    return
  end
  file:close()

  restored = true
  mp.commandv('loadlist', queue_file, 'replace')
end)
