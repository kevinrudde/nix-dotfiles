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
}
