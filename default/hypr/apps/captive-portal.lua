-- Captive portal sign-in: a small floating window, like macOS's, that
-- omarchy-network-captive-portal keeps it open until the user closes it.
local captive_portal = "^chrome-ping\\.omacom\\.io__.*$"
o.window(captive_portal, { tag = "-chromium-based-browser" })
o.window(captive_portal, { float = true, center = true, size = { 900, 760 } })
