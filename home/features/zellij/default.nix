{ ... }: {
  # The zellij binary comes from pacman (systems/hyperion/packages.txt); only
  # its config is managed here. "tokyo-night" is one of zellij's built-in
  # themes and matches the bar and launcher palette.
  xdg.configFile."zellij/config.kdl" = {
    force = true;
    text = ''
      theme "tokyo-night"
      show_startup_tips false
    '';
  };
}
