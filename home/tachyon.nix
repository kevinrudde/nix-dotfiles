{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    ./default.nix
    ./features/ghostty
    ./features/hypr
    ./features/quickshell
    ./features/spindle
    ./features/theme
    ./features/vicinae
    ./features/wow-sync
  ];

  home.username = "kevin";
  home.homeDirectory = "/home/kevin";

  nixpkgs.config.allowUnfree = true;

  targets.genericLinux.enable = true;

  quickshell = {
    githubWidget = false;
    claudeUsageWidget = false;
  };

  # The AOC 2460G4 looks washed out next to the other panel. Hyprland ignores
  # the vcgt curve of an ICC profile here, so darken its gamma table instead.
  systemd.user.services.aoc-gamma = {
    Unit = {
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "dbus";
      BusName = "rs.wl-gammarelay";
      ExecStart = "${lib.getExe pkgs.wl-gammarelay-rs} run";
      ExecStartPost = "${pkgs.systemd}/bin/busctl --user set-property rs.wl-gammarelay /outputs/HDMI_A_1 rs.wl.gammarelay Gamma d 1.4";
      Restart = "on-failure";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
