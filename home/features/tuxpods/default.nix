{ inputs, ... }:

{
  imports = [ inputs.tuxpods.homeManagerModules.default ];

  # The module owns the package and the user service; see the flake in
  # github.com/kevinrudde/tuxpods.
  services.tuxpods.enable = true;
}
