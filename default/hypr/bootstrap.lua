-- Hyprland bootstrap for Omarchy's Lua module path.

local home = os.getenv("HOME")
local reload_prefixes = {
  "default.hypr",
  "hypr",
  "omarchy.current.theme",
}

local function should_reload_module(module)
  for _, prefix in ipairs(reload_prefixes) do
    if module == prefix or module:sub(1, #prefix + 1) == prefix .. "." then
      return true
    end
  end

  return false
end

-- Hyprland shows a config load error red bar but never returns it from
-- `hyprctl configerrors` (and `hyprctl reload` still replies ok), so record
-- the error of the load in progress here for the hyprctl wrapper in
-- default/hyprctl to surface. The load marker lets that wrapper tell a
-- finished load from one still running when reload replies.
local state_home = os.getenv("XDG_STATE_HOME")
if not state_home or state_home == "" then
  local home = os.getenv("HOME")
  state_home = home and (home .. "/.local/state") or nil
end

local config_error_path = state_home and (state_home .. "/omarchy/hypr-config-error") or nil
local config_load_path = state_home and (state_home .. "/omarchy/hypr-config-load") or nil

local function write_state(path, content)
  if not path then
    return
  end

  local file = io.open(path, "w")
  if file then
    file:write(content)
    file:close()
  end
end

if config_error_path then
  os.remove(config_error_path)
end
write_state(config_load_path, "loading\n")

local real_require = require
require = function(module)
  local ok, result = pcall(real_require, module)
  if not ok then
    write_state(config_error_path, tostring(result) .. "\n")
    error(result, 0)
  end

  return result
end

if hl and hl.on then
  hl.on("config.reloaded", function()
    local errors = config_error_path and io.open(config_error_path, "r")
    if errors then
      errors:close()
      return
    end

    write_state(config_load_path, "ok\n")
  end)
end

local modules_to_reload = {}
for module in pairs(package.loaded) do
  if should_reload_module(module) then
    table.insert(modules_to_reload, module)
  end
end

for _, module in ipairs(modules_to_reload) do
  package.loaded[module] = nil
end

-- Load generated state from ~/.local/state, user modules from ~/.config, and
-- Omarchy defaults from $OMARCHY_PATH.
package.path = home
  .. "/.local/state/?.lua;"
  .. home
  .. "/.config/?.lua;"
  .. (os.getenv("OMARCHY_PATH") or "/usr/share/omarchy")
  .. "/?.lua;"
  .. package.path
