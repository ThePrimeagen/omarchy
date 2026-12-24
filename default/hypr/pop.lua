-- Hyprland moves a floating window to another monitor at the same offset from its origin,
-- so a popped-out window (Super+O) would land off-center or off a smaller screen.

local function popped(window)
  for _, tag in ipairs(window.tags or {}) do
    if tag == "pop" then
      return true
    end
  end

  return false
end

local function geometry_file(address)
  local runtime_dir = os.getenv("XDG_RUNTIME_DIR")
  if not runtime_dir or runtime_dir == "" then
    return nil
  end

  local signature = os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or ""
  return runtime_dir .. "/omarchy/windows/" .. signature .. "/pop-" .. address .. "-geometry"
end

-- A dispatcher move fires this before the window lands, while window.monitor is still
-- the one it is leaving, so the center waits a loop. A mouse drag has already landed.
hl.on("window.move_to_workspace", function(window, workspace)
  if not (window and workspace and window.monitor and workspace.monitor) then return end
  if window.monitor.id == workspace.monitor.id or not popped(window) then return end

  local target = "address:" .. window.address
  hl.timer(function()
    -- A window popped on a larger display can be bigger than this one's work
    -- area, where centring would leave it hanging off the edge.
    local monitor = workspace.monitor
    local size = window.size
    if monitor and monitor.width and monitor.height and monitor.scale and monitor.scale > 0
      and size and size.x and size.y and hl.dsp.window.resize and hl.dsp.window.move then
      local width = math.floor(monitor.width / monitor.scale + 0.5)
      local height = math.floor(monitor.height / monitor.scale + 0.5)

      if (monitor.transform or 0) % 2 == 1 then
        width, height = height, width
      end

      local reserved = monitor.reserved or {}
      local area_x = (monitor.x or 0) + (reserved.left or 0)
      local area_y = (monitor.y or 0) + (reserved.top or 0)
      local area_w = width - (reserved.left or 0) - (reserved.right or 0)
      local area_h = height - (reserved.top or 0) - (reserved.bottom or 0)

      if area_w > 0 and area_h > 0 then
        local target_w = math.min(math.floor(size.x), area_w)
        local target_h = math.min(math.floor(size.y), area_h)
        hl.dispatch(hl.dsp.window.resize({ window = target, x = target_w, y = target_h }))
        hl.dispatch(hl.dsp.window.move({
          window = target,
          x = area_x + math.floor((area_w - target_w) / 2),
          y = area_y + math.floor((area_h - target_h) / 2),
        }))
        return
      end
    end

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
