-- Browser tags and styling.
o.window(o.chromium_browsers, { tag = "+chromium-based-browser" })
o.window("([fF]irefox|zen|librewolf)", { tag = "+firefox-based-browser" })
o.window({ tag = "chromium-based-browser" }, { tile = true })

-- Chrome's Live Caption / Live Translate bubble shares the browser class but stays floating.
o.window({ tag = "chromium-based-browser", title = "^(Live Caption|Live Translate|实时字幕)$" }, { float = true })

-- Video apps: remove the chromium browser tag so they can float.
o.window("(^.+-youtube\\.com__.*$|^.+-www\\.bilibili\\.com__.*$|^.+-www\\.netflix\\.com__.*$|^.+-app\\.zoom\\.us__wc_home.*$)", { tag = "-chromium-based-browser" })

-- Hide screen sharing notification windows.
o.window({ title = ".*is sharing.*" }, { workspace = "special silent" })
