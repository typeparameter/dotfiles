{
  inputs = {
    nixpkgs = {
      url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, ... }:
    let
      local = import ./local.nix;

      home = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.${local.system};
        modules = [
          ./home.nix
          local.module
        ];
      };
    in
    {
      homeConfigurations.${home.config.home.username} = home;
    };
}
