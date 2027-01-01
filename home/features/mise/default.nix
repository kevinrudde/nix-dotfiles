{ pkgs, lib, config, ... }:
{
  # Mise supplies fast-moving developer tools independently of nixpkgs.
  home.packages = [ pkgs.mise ];

  xdg.configFile."mise/config.toml" = {
    source = ./config.toml;
    force = true;
  };

  # Run after the profile and configuration symlinks exist. `install` handles
  # newly declared tools; `upgrade` refreshes the versions already installed.
  # Activation has a minimal PATH, and mise's `go:` backend needs `go` on it.
  home.activation.upgradeMiseTools = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    mise="${config.home.profileDirectory}/bin/mise"
    goPath="${config.programs.go.package}/bin"
    PATH="$goPath:$PATH" $DRY_RUN_CMD "$mise" install --yes
    PATH="$goPath:$PATH" $DRY_RUN_CMD "$mise" upgrade --yes
  '';
}
