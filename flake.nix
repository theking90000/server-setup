{
  description = "Server-Setup Configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    # Dernière branche compatible avec les postes Intel (x86_64-darwin).
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    colmena.url = "github:zhaofengli/colmena";
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    jellarr = {
      url = "github:venkyr77/jellarr";
      flake = false;
    };
    rust-storage-streamer = {
      url = "github:theking90000/rust-storage-streamer";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-darwin,
      colmena,
      sops-nix,
      jellarr,
      rust-storage-streamer,
      ...
    }:
    {
      nixosModules.default = {
        imports = [
          sops-nix.nixosModules.sops
          (jellarr + "/nix/module")
          rust-storage-streamer.nixosModules.default
          ./nixos/modules
        ];
      };

      # Garder le noyau et le firmware du cache Pi avec les paquets de la flotte.
      lib.raspberryPiOverlays = nixos-raspberrypi:
        let
          pi = nixos-raspberrypi.legacyPackages.aarch64-linux;
        in
        [
          nixos-raspberrypi.overlays.bootloader
          nixos-raspberrypi.overlays.vendor-pkgs
          (_: _: {
            inherit (pi)
              linuxAndFirmware linux_rpi5 raspberrypifw raspberrypiWirelessFirmware
              raspberrypi-eeprom raspberrypi-utils;
            # NixOS 26.11 attend ces métadonnées après son override du noyau 26.05.
            linuxPackages_rpi5 = pi.linuxPackages_rpi5.extend (_: prev: {
              kernel = prev.kernel // {
                override = args: (prev.kernel.override args) // {
                  target = "Image";
                  buildDTBs = true;
                };
              };
            });
          })
        ];

      # On package ton script d'infection pour pouvoir le lancer n'importe où
      # Support multi-architecture (Linux & macOS)
      packages =
        nixpkgs.lib.genAttrs
          [
            "x86_64-linux"
            "aarch64-linux"
            "x86_64-darwin"
            "aarch64-darwin"
          ]
          (
            system:
            let
              isMac = nixpkgs.lib.hasSuffix "-darwin" system;
              pkgs = if isMac then nixpkgs-darwin.legacyPackages.${system} else nixpkgs.legacyPackages.${system};
              scripts = import ./scripts { inherit pkgs; };
            in
            scripts
            // {
              default = scripts.infect;
            }
          );

      checks.x86_64-linux = import ./checks.nix {
        inherit self nixpkgs colmena;
      };
    };
}
