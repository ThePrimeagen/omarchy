-- Hyprland moves a floating window to another monitor at the same offset from its origin,
-- so a popped-out window (Super+O) would land off-center or off a smaller screen.

require("default.hypr.helpers")

local function can_be_covered(window)
  return window and window.address and not window.pinned and (window.fullscreen or 0) < 2
    and (not window.workspace or (window.workspace.id or 1) >= 1)
end

local function covering_pop(window)
  if not (window.monitor and window.monitor.id and window.at and window.size and window.size.x > 0 and window.size.y > 0) then
    return nil
  end

  local bar_h = (hl.get_config and hl.get_config("plugin.hyprbars.bar_height")) or 0
  local win_bar = (window.floating and o.has_tag(window, "omarchy-titlebar")) and bar_h or 0
  for _, other in ipairs(hl.get_windows({ tag = "pop" }) or {}) do
    if other.pinned and not other.hidden
      and other.monitor and other.monitor.id == window.monitor.id
      and (not other.workspace or (other.workspace.id or 1) >= 1)
      and other.at and other.size
    then
      local bar = o.has_tag(other, "omarchy-titlebar") and bar_h or 0
      if other.at.x <= window.at.x and other.at.y - bar <= window.at.y - win_bar
        and other.at.x + other.size.x >= window.at.x + window.size.x
        and other.at.y + other.size.y >= window.at.y + window.size.y
      then
        return other
      end
    end
  end
end

local function geometry_file(address)
  local runtime_dir = os.getenv("XDG_RUNTIME_DIR")
  if not runtime_dir or runtime_dir == "" then
    return nil
  end

  local signature = os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or ""
  return runtime_dir .. "/omarchy/windows/" .. signature .. "/pop-" .. address .. "-geometry"
end

-- A window behind a covering pinned pop-out renders underneath it even when it
-- takes focus (on open, activation, or workspace switch), so keep focus on the
-- visible pop-out instead of losing input behind it.
hl.on("window.active", function(window)
  if not can_be_covered(window) or #(hl.get_windows({ tag = "pop" }) or {}) == 0 then return end

  local focused = window.address
  hl.timer(function()
    local active = hl.get_active_window()
    if not can_be_covered(active) or active.address ~= focused then return end

    local pop_win = covering_pop(active)
    if pop_win then
      hl.dispatch(hl.dsp.focus({ window = "address:" .. pop_win.address }))
    end
  end, { timeout = 1, type = "oneshot" })
end)

-- A dispatcher move fires this before the window lands, while window.monitor is still
-- the one it is leaving, so the center waits a loop. A mouse drag has already landed.
hl.on("window.move_to_workspace", function(window, workspace)
  if not (window and workspace and window.monitor and workspace.monitor) then return end
  if window.monitor.id == workspace.monitor.id or not o.has_tag(window, "pop") then return end

  local target = "address:" .. window.address
  hl.timer(function()
    hl.dispatch(hl.dsp.window.center({ window = target }))
  end, { timeout = 1, type = "oneshot" })
end)

-- Popping a floating window records its original geometry in the session runtime
-- directory. Remove that file when the window closes without being unpopped.
hl.on("window.destroy", function(window)
  if window and window.address then
    local path = geometry_file(window.address)
    if path then
      os.remove(path)
    end
  end
end)
