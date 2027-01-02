hl.window_rule({
  name = "suppress-maximize-events",
  match = { class = ".*" },
  suppress_event = "maximize",
})

-- Proton games run under Xwayland and rarely declare Wayland's game content
-- type, so direct scanout (render.direct_scanout = 2) would never kick in.
-- Tearing is opted into per window here because allow_tearing only permits it.
hl.window_rule({
  name = "steam-games",
  match = { class = "^steam_app_\\d+$" },
  content = "game",
  immediate = true,
})
