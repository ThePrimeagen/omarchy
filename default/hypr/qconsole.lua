-- The Quake console: a dimmed overlay that drops down over whatever workspace
-- you are on. It is its own special workspace, separate from the full-size
-- scratchpad on Super + S. Its bindings live in bindings/tiling.lua, and its
-- slide is animated below.

-- How much of the usable screen the console covers, measured from the top.
local share = 0.5

-- A console holding a single window is boxed into a centered panel this many
-- times wider than it is tall, rather than stretched the width of the screen.
-- A second app on the console gets the full width back: two windows splitting
-- a half-width column is worse than the band this replaced.
local box = 2

local CONSOLE = "special:qconsole"

-- Seed the console with the default agent the first time it opens, rather than
-- at boot, so nothing is running until it is wanted. The exec rule has to pin
-- the workspace itself: Hyprland only tags a spawn with the workspace it came
-- from while misc.initial_workspace_tracking is on, and looknfeel turns it off.
-- Omarchy ships without a default agent, so --pick offers the choice instead
-- of an empty console that explains nothing. One that has to be installed
-- first does so in a floating terminal and then moves into the console; see
-- omarchy-default-agent. A console created by moving a window onto it is not
-- empty, and is left alone.
hl.on("workspace.created", function(ws)
  if ws and ws.name == CONSOLE and ws.is_empty then
    hl.exec_cmd("omarchy-agent --pick", { workspace = CONSOLE .. " silent" })
  end
end)

-- Dimming only applies while a special workspace is open, so the console gets
-- its separation from the workspace underneath without costing anything the
-- rest of the time.
hl.config({
  decoration = {
    dim_special = 0.6,
  },
})

-- The panel is always flush with the top and always centered, so two numbers
-- describe it: the gap down each side and the gap underneath.
--
-- Refitting replaces the rule in place rather than stacking a new one, but it
-- still schedules a monitor and window state refresh, and monitor.focused fires
-- on every hop between screens. Most of those hops do not change the gaps, so
-- only write the rule when it actually moves.
local beside, below = nil, nil

local function cover(side, bottom)
  if beside == side and below == bottom then
    return false
  end
  beside, below = side, bottom

  hl.workspace_rule({
    workspace = CONSOLE,
    gaps_in = 0,
    gaps_out = { top = 0, right = side, bottom = bottom, left = side },

    -- Nothing to highlight in a console that is only ever focused when it is
    -- open, and the active border reads as a stray frame around a panel that
    -- is already set apart by the dimming behind it.
    no_border = true,
  })

  return true
end

-- One window reads as a console and gets the panel. A second app has turned the
-- console into a workspace, and a workspace wants the whole width. Only tiled
-- windows count: the gaps are what size the panel, and a floating window on top
-- of the console is not laid out by them.
local function alone()
  local tiled = 0
  for _, window in ipairs(hl.get_workspace_windows(CONSOLE)) do
    if not window.floating then
      tiled = tiled + 1
    end
  end
  return tiled <= 1
end

-- Sizing the console with a window rule would freeze it at whatever the screen
-- measured when it first opened, because Hyprland resolves those expressions
-- once, as the window maps. Rescaling the monitor afterwards would leave a
-- console that is no longer half of anything. Gaps are re-applied by the layout
-- instead, so the console is sized by the area left around it, and that area is
-- recomputed whenever the monitor it opens on changes.
local function fit(monitor)
  -- A monitor handle whose output has gone away answers nil to every field, and
  -- layout changes are exactly when that happens, so this also covers reading
  -- width, height and reserved below.
  if not monitor or not monitor.scale or monitor.scale <= 0 then
    return false
  end

  -- Width and height are the panel's own pixels, so a monitor turned on its
  -- side still reports them the way the panel is built. The odd transforms are
  -- the quarter turns, and those are the ones that swap the work area.
  local width, height = monitor.width, monitor.height
  if monitor.transform % 2 == 1 then
    width, height = height, width
  end

  -- Monitor dimensions are in physical pixels; gaps are logical, so the scale
  -- has to come out before the reserved area (already logical) comes off.
  local reserved = monitor.reserved
  height = height / monitor.scale - reserved.top - reserved.bottom
  width = width / monitor.scale - reserved.left - reserved.right

  local tall = math.floor(height * share)
  local wide = width
  if alone() then
    wide = math.min(width, tall * box)
  end

  return cover(math.floor((width - wide) / 2), math.floor(height - tall))
end

-- The console keeps the geometry of the output it is open on: a follow_mouse hop
-- onto another screen must not resize a console that is already showing. While
-- it is hidden there is nothing to size but the output that will show it next.
local function console_monitor()
  local ws = hl.get_workspace(CONSOLE)
  local mon = ws and ws.visible and ws.monitor

  if mon and mon.scale and mon.scale > 0 then
    return mon
  end

  return hl.get_active_monitor()
end

local function refit(monitor)
  if fit(monitor or console_monitor()) then
    -- Land the new gaps in this pass rather than a frame later, so the console
    -- does not visibly resize itself once it has already dropped down.
    hl.exec_scheduled_prop_refresh_immediately()
  end
end

-- Until a monitor can be read, cover the whole work area rather than leaving
-- the console unruled, so it is never seeded without its placement. A reload
-- runs this again with the console already on screen, so it starts from the
-- output the console is on rather than whichever one the pointer is over.
cover(0, 0)
fit(console_monitor())

hl.on("monitor.layout_changed", function()
  refit()
end)

hl.on("monitor.focused", function()
  refit()
end)

-- A floated or pinned window left on a hidden console stays the active window
-- and captures whatever is launched next, which lands on the hidden special
-- workspace instead of the one on screen. Tile such windows back into the
-- console as it hides and put focus on the workspace underneath, so the
-- console is only ever hidden holding tiled windows.
local function workspace_underneath(monitor)
  -- The workspace actually on screen. When the console's own window holds
  -- focus, as a closing launcher can hand it back, the active workspace and
  -- the monitor's active workspace both report the console itself, hidden
  -- or not, so they cannot be trusted to name what is underneath it. The
  -- visible regular workspace can.
  if hl.get_workspaces then
    local visible = nil
    for _, workspace in ipairs(hl.get_workspaces()) do
      if workspace and not workspace.special and workspace.visible and workspace.id and workspace.id > 0 then
        if monitor and workspace.monitor and workspace.monitor.name == monitor.name then
          return workspace
        end
        visible = visible or workspace
      end
    end
    if visible then
      return visible
    end
  end

  local active = hl.get_active_workspace and hl.get_active_workspace()
  if active and not active.special and active.id and active.id > 0 then
    return active
  end

  local mon = hl.get_active_monitor and hl.get_active_monitor()
  active = mon and mon.active_workspace
  if active and not active.special and active.id and active.id > 0 then
    return active
  end

  return nil
end

local function settle_hidden()
  local ws = hl.get_workspace(CONSOLE)
  if not ws or ws.visible then
    return
  end

  for _, window in ipairs(hl.get_workspace_windows(CONSOLE)) do
    if window.pinned then
      hl.dispatch(hl.dsp.window.pin({ window = window }))
    end
    if window.floating then
      hl.dispatch(hl.dsp.window.float({ action = "off", window = window }))
    end
  end

  local active = workspace_underneath(ws.monitor)
  if active then
    -- Focusing the workspace underneath is a no-op when it is already the
    -- active one, which leaves the hidden console's window focused, so focus
    -- one of its windows instead to hand focus back on screen.
    local windows = hl.get_workspace_windows(tostring(active.id))
    local below = windows and windows[1]
    if below and below.address then
      hl.dispatch(hl.dsp.focus({ window = "address:" .. below.address }))
    else
      hl.dispatch(hl.dsp.focus({ workspace = tostring(active.id) }))
    end
  end
end

-- Special workspaces open on the monitor they are toggled on, not on whichever
-- output last happened to be focused when the rule was written, so this takes
-- the monitor it is handed rather than looking one up.
hl.on("workspace.special_active", function(ws, mon)
  local console = hl.get_workspace(CONSOLE)
  if (ws and ws.name == CONSOLE and not mon) or (console and not console.visible) then
    -- Let the hide land first, the way pop.lua waits out a move.
    hl.timer(settle_hidden, { timeout = 1, type = "oneshot" })
  elseif ws and ws.name == CONSOLE then
    refit(mon)
  end
end)

-- Windows that opened since the console was last shown on screen. A resident
-- is struck off the list when it takes focus while the console is showing, so
-- what remains is a window that has never been seen at home on the console:
-- one a launcher's activation token landed there, which taking focus there
-- while the console stays hidden gives away. A window moved onto the console
-- by hand is shown on it before it can be hidden again, and struck off then.
local newcomers = {}

-- Hiding the console is not the only way its window ends up active over a
-- hidden workspace: a launcher closing can hand focus back to it afterwards,
-- and a launch made then follows it off screen. Settle it again whenever it
-- takes focus while hidden, so it is tiled back in and focus is put on the
-- workspace underneath before anything spawned in the meantime maps. A
-- newcomer that takes focus there was landed on the console by activating
-- it, token landing included long after it first mapped elsewhere, so it is
-- moved to the workspace underneath rather than merely unfocused there.
hl.on("window.active", function(window)
  local console = hl.get_workspace(CONSOLE)
  if not (window and window.workspace and window.address and console) then
    return
  end
  if console.visible then
    newcomers[window.address] = nil
  elseif window.workspace.name == CONSOLE then
    settle_hidden()
    if newcomers[window.address] then
      local below = workspace_underneath(window.monitor or console.monitor)
      if below then
        newcomers[window.address] = nil
        hl.dispatch(hl.dsp.window.move({ workspace = tostring(below.id), follow = true, window = "address:" .. window.address }))
        hl.dispatch(hl.dsp.focus({ window = "address:" .. window.address }))
      end
    end
  end
end)

-- A launch made while a console window holds focus opens on the console
-- however it was launched, the menu's included, and no launcher-side pin
-- survives the focus a closing launcher hands back while the app starts.
-- Nothing legitimately opens onto a hidden console, so a window that does
-- is moved to the workspace on screen instead. A window moved onto the
-- console by hand is not an opening and is left where it was put.
local function settle_opened(window)
  if not (window and window.address) then
    return
  end

  local address = window.address
  newcomers[address] = true
  local tries = 0
  -- Let the landing settle first, the way pop.lua waits out a move, and keep
  -- checking until the window is seen off the console: a launcher closing
  -- while the window starts can hand focus back to the console after it
  -- maps, and a move asked for before the landing completes may not take.
  local function place()
    tries = tries + 1

    local console = hl.get_workspace(CONSOLE)
    local opened = hl.get_window and hl.get_window("address:" .. address)
    if not console or console.visible then
      return
    end
    if not opened then
      if tries < 40 then
        hl.timer(place, { timeout = 50, type = "oneshot" })
      end
      return
    end
    if not opened.workspace then
      if tries < 40 then
        hl.timer(place, { timeout = 50, type = "oneshot" })
      end
      return
    end
    if opened.workspace.name ~= CONSOLE then
      -- Its activation token can still land it on the console after a first
      -- sighting off it, as a menu launch's does, so keep checking for a
      -- while rather than settling on that first sighting. A window moved
      -- onto the console by hand comes later than this grace.
      if tries < 20 then
        hl.timer(place, { timeout = 50, type = "oneshot" })
      end
      return
    end

    local below = workspace_underneath(opened.monitor or console.monitor)
    if not below then
      if tries < 40 then
        hl.timer(place, { timeout = 50, type = "oneshot" })
      end
      return
    end

    hl.dispatch(hl.dsp.window.move({ workspace = tostring(below.id), follow = true, window = "address:" .. address }))
    hl.dispatch(hl.dsp.focus({ window = "address:" .. address }))

    if tries < 40 then
      hl.timer(place, { timeout = 50, type = "oneshot" })
    end
  end

  hl.timer(place, { timeout = 1, type = "oneshot" })
end

hl.on("workspace.move_to_monitor", function(ws, mon)
  if ws and ws.name == CONSOLE then
    refit(mon)
  end
end)

-- The panel is only centered while the console holds one tiled window, so the
-- count has to be rechecked as apps come and go: opened and closed, moved on or
-- off (Super+Shift+Grave, Super+Shift+1), and floated or tiled (Super+T, Super+O).
-- window.close is left out, since it still counts the window on its way out and
-- window.destroy follows it anyway. Measured on Hyprland 0.56.2, a move is
-- trailed by several window.update_rules, as is a float toggle, and the last of
-- those always reads the settled count; the earlier ones refit to what the rule
-- already is, which cover() skips.
--
-- Only while it is on screen, though. A hidden console is refitted on its way in
-- by workspace.special_active, and every window opened anywhere on the desktop
-- would otherwise rewrite the rule.
local function recount()
  local ws = hl.get_workspace(CONSOLE)
  if ws and ws.visible then
    refit()
  end
end

hl.on("window.open", function(window)
  recount()
  settle_opened(window)
end)
hl.on("window.destroy", function(window)
  recount()
  if window and window.address then
    newcomers[window.address] = nil
  end
end)
hl.on("window.move_to_workspace", recount)
hl.on("window.update_rules", recount)

-- The direction names the edge the offset is measured from, not where the
-- workspace goes: "slide top" drops it down into view, and "slide bottom"
-- retracts it back up the way a Quake console does.
hl.animation({ leaf = "specialWorkspaceIn", enabled = true, speed = 3, bezier = "easeOutQuint", style = "slide top" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true, speed = 2, bezier = "easeOutQuint", style = "slide bottom" })
