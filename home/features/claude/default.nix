{ pkgs, lib, config, ... }:
let
  managed = ./settings.json;

  rmWithinCwd = pkgs.writers.writePython3Bin "rm-within-cwd" { flakeIgnore = [ "E501" ]; } (builtins.readFile ./rm_within_cwd.py);
in
{
  home.file.".claude/CLAUDE.md".source = ./CLAUDE.md;
  home.file.".claude/hooks/rm-within-cwd".source = lib.getExe rmWithinCwd;

  home.activation.claudeSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    claudeSettings="${config.home.homeDirectory}/.claude/settings.json"
    $DRY_RUN_CMD mkdir -p "$(dirname "$claudeSettings")"

    if [ -e "$claudeSettings" ]; then
      tmp="$(mktemp)"
      ${pkgs.jq}/bin/jq -s '.[0] * .[1]' "$claudeSettings" ${managed} > "$tmp"
      $DRY_RUN_CMD mv "$tmp" "$claudeSettings"
    else
      $DRY_RUN_CMD cp ${managed} "$claudeSettings"
    fi
    $DRY_RUN_CMD chmod 600 "$claudeSettings"
  '';
}
