{ inputs, pkgs, ... }:

{
  imports = [ inputs.spindle.homeManagerModules.default ];

  programs.spindle = {
    enable = true;

    # Same reason as librepods: Spindle draws with OpenGL, and on generic-linux
    # home-manager the libEGL of Nix cannot find the system Mesa drivers.
    # nixGLIntel serves any Mesa GPU, the AMD desktop included.
    nixGL = inputs.nixgl.packages.${pkgs.stdenv.hostPlatform.system}.nixGLIntel;

    # The first start from Vicinae becomes the daemon, closing the window leaves
    # it running, and the next start from Vicinae shows the window again.
    daemon = true;
  };
}
