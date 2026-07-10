{
  description = "everdro1d's nix server flake";
  # --- --- --- ---

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixos.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    neovim-dotfiles.url = "github:everdro1d/neovim-dotfiles";

  };

  # --- --- --- ---
  outputs = inputs: import ./flake-outputs.nix inputs;
}
