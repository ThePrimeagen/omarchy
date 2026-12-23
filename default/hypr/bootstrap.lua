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

-- `hyprctl configerrors` reports nothing for a module that fails to load
-- through require(), even though Hyprland shows the same error in its
-- error bar. Record the failure where the hyprctl wrapper in
-- ~/.local/bin can print it for `hyprctl configerrors`, then rethrow it
-- unchanged so the error bar still shows it.
local state_home = os.getenv("XDG_STATE_HOME")
if not state_home or state_home == "" then
  state_home = home .. "/.local/state"
end
local config_error_path = state_home .. "/omarchy/hyprland-config-error"

local stale_error = io.open(config_error_path, "w")
if stale_error then
  stale_error:close()
end

local original_require = require
require = function(module)
  local ok, result = pcall(original_require, module)
  if ok then
    return result
  end

  local file = io.open(config_error_path, "w")
  if file then
    file:write(tostring(result) .. "\n")
    file:close()
  end

  error(result, 0)
end
