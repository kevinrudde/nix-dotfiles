{ config, lib, pkgs, ... }:

let
  cfg = config.wowSync;
in
{
  options.wowSync = {
    wowDir = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/Faugus/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_";
      description = "WoW Forever installation directory. Its WTF folder is synced.";
    };
    homelabTailnet = lib.mkOption {
      type = lib.types.str;
      default = "kevin.rudde1999@gmail.com";
      description = "Tailnet or account name from `tailscale switch --list` that reaches the sync hub.";
    };
  };

  config = {
    # Started and stopped by the `wowsync` fish function, so no target wants it.
    # Own unit and home: it never touches a general-purpose Syncthing setup.
    systemd.user.services.wow-syncthing = {
      Unit.Description = "Syncthing for WoW WTF";
      Service = {
        ExecStart = "${pkgs.syncthing}/bin/syncthing serve --no-browser --no-restart --home=%S/wow-syncthing --gui-address=127.0.0.1:8384";
        Environment = [ "STNOUPGRADE=1" ];
        Restart = "on-failure";
      };
    };

    programs.fish.functions.wowsync = {
      description = "Switch to the homelab tailnet, sync WoW WTF, switch back";
      body = ''
        set -l homelab_tailnet ${lib.escapeShellArg cfg.homelabTailnet}
        ${builtins.readFile ./wowsync.fish}
      '';
    };

    home.packages = [
      (pkgs.writers.writePython3Bin "wow-addons-lock" { doCheck = false; } (builtins.readFile ./addons-lock.py))
    ];

    # A real file, not a store symlink: Syncthing reads .stignore from the folder
    # it syncs, and the game directory is not managed by Nix.
    home.activation.wowSyncStignore = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ -d "${cfg.wowDir}/WTF" ]; then
        run install -m 644 ${./stignore-wtf} "${cfg.wowDir}/WTF/.stignore"
      fi
    '';
  };
}
