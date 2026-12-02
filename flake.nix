{
  description = "Dev environment with the Laravel CLI (Laravel for Rust)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  inputs.rust-overlay = {
    url = "github:oxalica/rust-overlay";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    { self, nixpkgs, rust-overlay }:
    let
      version = "0.3.0";
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f (
            import nixpkgs {
              inherit system;
              overlays = [ rust-overlay.overlays.default ];
            }
          )
        );

      artifacts = {
        x86_64-linux = {
          name = "laravel-cli-x86_64-unknown-linux-musl";
          sha256 = "6abf1302207c3dfecab6f2c9d22beb142792c2ced6d85f69659b4305a37ded31";
        };
        aarch64-linux = {
          name = "laravel-cli-aarch64-unknown-linux-gnu";
          sha256 = "005faf367ee41acd30b39bf7e86654fa37474c67ad662ec86392e48932840525";
        };
        x86_64-darwin = {
          name = "laravel-cli-x86_64-apple-darwin";
          sha256 = "25bbb13d242587d14ba32525305dd1b5ddf9f8804a6a0605f51676c3a27a6d61";
        };
        aarch64-darwin = {
          name = "laravel-cli-aarch64-apple-darwin";
          sha256 = "5611cc5afbf8270480443ca2820927b683d0f2e656bd87774e8ee987a1dfd24d";
        };
      };

      mkLaravelCli =
        pkgs:
        let
          artifact = artifacts.${pkgs.stdenv.hostPlatform.system};
        in
        pkgs.stdenv.mkDerivation {
          pname = "laravel-cli";
          inherit version;

          src = pkgs.fetchurl {
            url = "https://github.com/laravel/cli-releases/releases/download/v${version}/${artifact.name}.tar.xz";
            inherit (artifact) sha256;
          };

          nativeBuildInputs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.autoPatchelfHook ];
          buildInputs = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.stdenv.cc.cc.lib ];

          sourceRoot = artifact.name;

          dontConfigure = true;
          dontBuild = true;

          installPhase = ''
            runHook preInstall
            install -Dm755 laravel $out/bin/laravel
            runHook postInstall
          '';

          meta = {
            description = "Laravel CLI";
            homepage = "https://laravel.com/rust/docs/installation";
            mainProgram = "laravel";
          };
        };
    in
    {
      packages = forAllSystems (pkgs: rec {
        laravel-cli = mkLaravelCli pkgs;
        default = laravel-cli;
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            self.packages.${pkgs.stdenv.hostPlatform.system}.laravel-cli
            pkgs.nodejs
            pkgs.pnpm
            pkgs.pkg-config
            pkgs.openssl
            pkgs.worker-build
            (pkgs.rust-bin.stable.latest.default.override {
              targets = [ "wasm32-unknown-unknown" ];
            })
          ];

          shellHook = ''
            mkdir -p .laravel/bin
            ln -sfn ${self.packages.${pkgs.stdenv.hostPlatform.system}.laravel-cli}/bin/laravel .laravel/bin/laravel
            export PATH="$PWD/.laravel/bin:$PATH"
          '';
        };
      });
    };
}
