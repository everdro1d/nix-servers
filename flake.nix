{
  description = "everdro1d's nix server flake";
  # --- --- --- ---

  inputs = {
    # --- CORE ---

    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixos.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-secrets = {
      url = "git+file:///etc/nixos/nix-secrets";
      inputs.nixpkgs.follows = "nixpkgs";
      flake = true;
    };

    # --- APPS ---

    neovim-dotfiles.url = "github:everdro1d/neovim-dotfiles";

  };

  # --- --- --- ---
  outputs = inputs: import ./outputs.nix inputs;
}
