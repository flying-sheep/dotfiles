{  # https://nixcademy.com/2024/01/15/nix-on-macos/
  description = "Example Darwin system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin.url = "github:LnL7/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs@{ self, nix-darwin, nixpkgs }:
  let
    configuration = { pkgs, config, ... }: let
      # nix-darwin only exports environment.variables (e.g. NIX_SSL_CERT_FILE) and PATH to zsh/bash; this is for GUI apps and nu.
      # launchd doesn't expand $HOME
      launchdEnv = builtins.mapAttrs (_: builtins.replaceStrings ["$HOME"] ["/Users/${config.system.primaryUser}"]) (config.environment.variables // { PATH = config.environment.systemPath; });
    in {
      nixpkgs.config.allowUnfree = true;  # 1password

      # List packages installed in system profile. To search by name, run:
      # $ nix-env -qaP | grep wget
      environment.systemPackages =
        [ pkgs.nushell
          # not in nixpkgs.nushellPlugins; must match nushell’s plugin protocol version
          (pkgs.rustPlatform.buildRustPackage rec {
            pname = "nu_plugin_dns";
            version = "4.0.15";
            src = pkgs.fetchCrate { inherit pname version; hash = "sha256-imie20ZSepUSQvIPekwd1qeuTy/0XDw5X+XPVjAuqi4="; };
            cargoHash = "sha256-P26sg7Yeh9cYjaK1bYH/e+mNBlsmad/FTrOYUpJJUFo=";
            # nixpkgs sets AWS_LC_SYS_USE_SYSTEM=1
            nativeBuildInputs = [ pkgs.pkg-config ];
            buildInputs = [ pkgs.aws-lc ];
            doCheck = false;
          })
          pkgs.starship
          pkgs.carapace
          pkgs.fish  # for nushell completion
          pkgs.rustup
          pkgs.fd
          pkgs.fnm
          pkgs.pandoc
          pkgs.tree-sitter
          pkgs.biome
          pkgs.delta
          pkgs.jaq
          pkgs.pest-ide-tools
          pkgs.hugo
          pkgs.dart-sass
          # https://github.com/NixOS/nixpkgs/issues/593553: hdf5’s bin output only has relative rpaths, but its dylibs live in $out
          (pkgs.hdf5.overrideAttrs (old: {
            postFixup = (old.postFixup or "") + ''
              for f in $bin/bin/*; do
                install_name_tool -add_rpath $out/lib "$f" 2>/dev/null && codesign -f -s - "$f" || true
              done
            '';
          }))
          pkgs.R
          pkgs.git
          pkgs.git-lfs
          pkgs.gh
          pkgs.mob
          pkgs.llvm
          pkgs.clang
          pkgs.cmake
          pkgs.binaryen
          pkgs.ocamlPackages.cpdf
          pkgs.yt-dlp
          pkgs.ffmpeg
          pkgs.deno
          pkgs.espflash
          # ['gfortran'], ['flang'], ['nvfortran'], ['pgfortran'], ['ifort'], ['ifx'], ['g95']
          pkgs.gfortran
          pkgs.just
          pkgs.curl
          pkgs.grpc-tools
          pkgs.awscli2
          pkgs.opentofu
          pkgs.topgrade
          pkgs._1password-cli
          #pkgs._1password-gui
          pkgs.claude-code
          # package/tool managers
          pkgs.direnv
          pkgs.pipx
          pkgs.pixi
          pkgs.cargo-update
          pkgs.cargo-generate
          pkgs.cargo-leptos
          # system libs
          pkgs.pkg-config
          pkgs.openssl.dev
          pkgs.libpng.dev
          pkgs.zlib.dev
          pkgs.openblas.dev
          pkgs.libusb1.dev
          pkgs.iconv.dev
          pkgs.python3
          pkgs.libcxx
        ];

      system.primaryUser = "philipp.angerer";

      # Ends up in /etc/zshenv as `export PATH=…` (unquoted, so $HOME expands). Same list as env.sh and nushell/env.nu
      environment.systemPath = nixpkgs.lib.mkBefore (map (p: "$HOME/" + p) (nixpkgs.lib.splitString "\n" (nixpkgs.lib.trim (builtins.readFile ../path))));
      # launchctl setenv doesn’t survive a reboot, so set it at login. Also runs on darwin-rebuild: nix-darwin reloads agents whose plist changed
      launchd.user.agents.env.serviceConfig = {
        ProgramArguments = [ "/bin/sh" "-c" (nixpkgs.lib.concatStringsSep "\n" (nixpkgs.lib.mapAttrsToList (k: v: "/bin/launchctl setenv ${k} ${nixpkgs.lib.escapeShellArg v}") launchdEnv)) ];
        RunAtLoad = true;
      };
      # Persistent launchd PATH for apps (stored in /var/db/com.apple.xpc.launchd/config/user.plist); overrides setenv for GUI apps, applies after reboot
      system.activationScripts.postActivation.text = ''
        launchctl config user path ${nixpkgs.lib.escapeShellArg launchdEnv.PATH}
      '';
      environment.variables.PKG_CONFIG_PATH = nixpkgs.lib.strings.concatMapStringsSep ":" (pkg: pkg + /lib/pkgconfig) [pkgs.openssl.dev pkgs.libpng.dev pkgs.zlib.dev pkgs.openblas.dev pkgs.libusb1.dev pkgs.python3];
      environment.variables.LIBRARY_PATH = nixpkgs.lib.strings.concatMapStringsSep ":" (pkg: pkg + /lib) [pkgs.iconv pkgs.libcxx];
      #"${pkgs.openssl.dev}/lib/pkgconfig:${pkgs.zlib.dev}/lib/pkgconfig";

      nix.enable = true;
      #nix.package = pkgs.nix;

      # Necessary for using flakes on this system.
      nix.settings.experimental-features = "nix-command flakes";

      #nix.configureBuildUsers = true;

      # Create /etc/zshrc that loads the nix-darwin environment.
      programs.zsh.enable = true;  # default shell on catalina
      # programs.nushell.enable = true;

      # Set Git commit hash for darwin-version.
      system.configurationRevision = self.rev or self.dirtyRev or null;

      security.pam.services.sudo_local.touchIdAuth = true;

      # Used for backwards compatibility, please read the changelog before changing.
      # $ darwin-rebuild changelog
      system.stateVersion = 5;
      ids.gids.nixbld = 101;

      # https://github.com/MatthiasBenaets/nixos-config/blob/master/darwin/macbook.nix
      system.defaults = {
        #dock.autohide = true;
        #dock.mru-spaces = false;
        finder.AppleShowAllExtensions = true;
        finder.FXPreferredViewStyle = "clmv";
        # Don’t reopen apps at login: they’d race org.nixos.env’s `launchctl setenv` and start with a bare PATH
        # (`launchctl config user path` doesn’t reach GUI apps). This is the default of the logout dialog’s checkbox.
        CustomUserPreferences."com.apple.loginwindow".TALLogoutSavesState = false;
      };

      # The platform the configuration will be used on.
      nixpkgs.hostPlatform = "aarch64-darwin";
    };
  in
  {
    # Build darwin flake using:
    # $ darwin-rebuild switch --flake .
    # ???
    # $ darwin-rebuild build
    # (if hostname doesn’t match: $ darwin-rebuild build --flake .#MBXC7VYCV7C6)
    darwinConfigurations."MBXC7VYCV7C6" = nix-darwin.lib.darwinSystem {
      modules = [ configuration ];
    };

    # Expose the package set, including overlays, for convenience.
    darwinPackages = self.darwinConfigurations."MBXC7VYCV7C6".pkgs;
  };
}
