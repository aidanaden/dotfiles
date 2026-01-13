{
  description = "M4 Nix for macOS configuration";

  ##################################################################################################################
  #
  # Want to know Nix in details? Looking for a beginner-friendly tutorial?
  # Check out https://github.com/ryan4yin/nixos-and-flakes-book !
  #
  ##################################################################################################################

  # This is the standard format for flake.nix. `inputs` are the dependencies of the flake,
  # Each item in `inputs` will be passed as a parameter to the `outputs` function after being pulled and built.
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-25.11-darwin";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-25.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    darwin = {
      url = "github:lnl7/nix-darwin/nix-darwin-25.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim/nixos-25.11";
      # If using a stable channel you can use `url = "github:nix-community/nixvim/nixos-<version>"`
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nvf = {
      url = "github:notashelf/nvf";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    fff-nvim = {
      url = "github:dmtrKovalenko/fff.nvim";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nixpkgs-zsh-fzf-tab = {
      url = "github:nixos/nixpkgs/8193e46376fdc6a13e8075ad263b4b5ca2592c03";
    };

    zig = {
      url = "github:mitchellh/zig-overlay";
    };

    # spicetify-nix = {
    #   url = "github:Gerg-L/spicetify-nix";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };

    stylix = {
      url = "github:danth/stylix/release-25.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    shamir.url = "github:aidanaden/shamir-zig";
    schnorr.url = "github:aidanaden/schnorr-zig";
    flow.url = "github:aidanaden/flow";
    msgvault.url = "github:wesm/msgvault";

    mac-app-util.url = "github:hraban/mac-app-util";
    # rustmission.url = "github:intuis/rustmission";
  };

  # The `outputs` function will return all the build results of the flake.
  # A flake can have many use cases and different types of outputs,
  # parameters in `outputs` are defined in `inputs` and can be referenced by their names.
  # However, `self` is an exception, this special parameter points to the `outputs` itself (self-reference)
  # The `@` syntax here is used to alias the attribute set of the inputs's parameter, making it convenient to use inside the function.
  outputs =
    {
      self,
      nixpkgs,
      darwin,
      home-manager,
      zig,
      stylix,
      ...
    }@inputs:
    let
      nixpkgsConfig = {
        allowUnfree = true;
        allowUnsupportedSystem = false;
      };
      overlays = with inputs; [
        zig.overlays.default
        (self: super: {
          nodejs = super.nodejs_22;
          nodejs-slim = super.nodejs-slim_22;
        })

      ];
      user = "aidan";
      system = "aarch64-darwin";
      hostname = "m4";
      terminal = "kitty";
      # Import nixpkgs with config and overlays applied
      pkgs = import nixpkgs {
        inherit system;
        config = nixpkgsConfig;
        overlays = overlays;
      };
      pkgs-unstable = import inputs.nixpkgs-unstable {
        inherit system;
        config = nixpkgsConfig;
      };
      zerobrewVersion = "0.1.2";
      zerobrewZbBin = pkgs.fetchurl {
        url = "https://github.com/lucasgelfond/zerobrew/releases/download/v${zerobrewVersion}/zb-darwin-arm64";
        hash = "sha256-nBIEkj4q06AXbvCujklxDgwpNSEthGp98lvCkHKwJfo=";
      };
      zerobrewZbxBin = pkgs.fetchurl {
        url = "https://github.com/lucasgelfond/zerobrew/releases/download/v${zerobrewVersion}/zbx-darwin-arm64";
        hash = "sha256-jjApD1QHRwQ92u/2jup/9iDFmFQL+TfSMxWpOddsy30=";
      };
      zerobrewPackage = pkgs.stdenvNoCC.mkDerivation {
        pname = "zerobrew";
        version = zerobrewVersion;
        dontUnpack = true;
        installPhase = ''
          runHook preInstall
          mkdir -p "$out/bin"
          install -m755 ${zerobrewZbBin} "$out/bin/zb"
          install -m755 ${zerobrewZbxBin} "$out/bin/zbx"
          runHook postInstall
        '';
        meta = with pkgs.lib; {
          description = "Fast Homebrew-compatible package installer";
          homepage = "https://github.com/lucasgelfond/zerobrew";
          license = [
            licenses.mit
            licenses.asl20
          ];
          platforms = platforms.darwin;
          mainProgram = "zb";
        };
      };
    in
    {
      # nix code formatter
      formatter.${system} = nixpkgs.legacyPackages.${system}.nixfmt-rfc-style;

      # nix-darwin with home-manager for macOS
      darwinConfigurations.${hostname} = darwin.lib.darwinSystem {
        inherit system pkgs;
        # makes all inputs availble in imported files
        specialArgs = {
          inherit
            inputs
            user
            hostname
            terminal
            ;
        };
        modules = [
          inputs.nix-index-database.darwinModules.nix-index
          inputs.mac-app-util.darwinModules.default
          ../default.nix
          (
            { lib, ... }:
            {
              system.activationScripts.postActivation.text = lib.mkAfter ''
                /bin/mkdir -p /opt/zerobrew

                for dir in store db cache locks bin Cellar; do
                  /bin/mkdir -p "/opt/zerobrew/$dir"
                done

                /usr/sbin/chown -R ${user}:staff /opt/zerobrew
              '';
            }
          )
          (
            { pkgs, inputs, ... }:
            {
              system = {
                stateVersion = 5;
                configurationRevision = self.rev or self.dirtyRev or null;
              };
            }
          )
          home-manager.darwinModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "hm-backup";
              # makes all inputs available in imported files for hm
              extraSpecialArgs = {
                inherit inputs stylix terminal pkgs-unstable;
                pkgs-zsh-fzf-tab = import inputs.nixpkgs-zsh-fzf-tab { inherit system; };
              };
              users.${user} =
                { lib, ... }:
                with inputs;
                {
                  imports = [
                    inputs.nixvim.homeModules.nixvim
                    stylix.homeModules.stylix
                    ../../home/darwin.nix
                    {
                      home.packages = [ zerobrewPackage ];

                      home.sessionVariables = {
                        ZEROBREW_ROOT = "/opt/zerobrew";
                        ZEROBREW_PREFIX = "/opt/zerobrew";
                      };

                      home.sessionPath = [ "/opt/zerobrew/bin" ];
                    }
                    mac-app-util.homeManagerModules.default
                  ];
                  home.stateVersion = "25.11";
                };
            };
          }
        ];
      };
    };
}
