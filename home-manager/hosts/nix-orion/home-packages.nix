{ self, pkgs, ... }:
let
  # --- util scripts that should be available in userspace ---

  git-dl = pkgs.writeScriptBin "git-dl" (builtins.readFile (self + /utils/git-dl.sh));
in
{
  home.packages =  [
    # wrappers

    # util scripts
    git-dl
  ];
}
