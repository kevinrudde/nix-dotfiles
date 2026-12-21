{ config, pkgs, lib, inputs, ... }:

{
  imports = [
    ./default.nix
    ./features/ghostty
    ./features/container-engine
    ./features/hypr
    ./features/quickshell
    ./features/speaker-tuning
    ./features/theme
    ./features/spindle
    ./features/tuxpods
    ./features/vicinae
    ./features/wow-sync
    ./features/zellij
  ];

  home.username = "kevin";
  home.homeDirectory = "/home/kevin";

  nixpkgs.config.allowUnfree = true;

  targets.genericLinux.enable = true;

  home.packages = [ pkgs.mysql84 ];

  quickshell.airpodsWidget = true;

  programs.ghostty.settings = {
    mouse-scroll-multiplier = "precision:0.1,discrete:1";
    quit-after-last-window-closed = true;
    quit-after-last-window-closed-delay = "5m";
  };
}
