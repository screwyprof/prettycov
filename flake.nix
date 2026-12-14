{
  # PROJECT flake — a devShell and nothing else, layered ON TOP of the session flake's ambient base.
  #
  # `nix develop` here prepends its PATH, so what this declares wins wherever the two overlap. That
  # ordering is the point: an editor terminal must compile with the same toolchain as the gates.
  #
  # Adding a packages.default brings back a vendorHash, which nothing can derive from go.sum and no
  # gate here can check without nix in CI. `go install` is how this ships.
  description = "prettycov — pretty Go coverage output";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      # The two systems this is actually built on — the cage and the operator's Mac. Not a
      # default-systems sweep: every extra entry is eval work for a platform nobody builds here.
      systems = [
        "aarch64-linux"
        "aarch64-darwin"
      ];

      perSystem =
        { pkgs, ... }:
        {
          devShells.default = pkgs.mkShell {
            packages = [
              # 1.27.2 or later: 1.27.0 and 1.27.1 miscount statements (golang/go#80974).
              # ponytail: 1.27.5 fixes GO-2026-7038, which nixpkgs-unstable lacks until
              # NixOS/nixpkgs#599489 leaves staging; back to plain pkgs.go_1_27 then.
              (pkgs.go_1_27.overrideAttrs (_: rec {
                version = "1.27.5";
                src = pkgs.fetchurl {
                  url = "https://go.dev/dl/go${version}.src.tar.gz";
                  hash = "sha256-cri6xmlmaxpycG8HA7q/iTbzFhg6/UzcR5rbKlmzR3k=";
                };
              }))
              pkgs.gopls
              pkgs.gotools
              pkgs.pre-commit
              pkgs.gnumake
              # No target uses it; `go test -json ./... | tparse` by hand does.
              pkgs.tparse
              # column(1), for test-cover-txt.
              pkgs.util-linux
              # xdg-open, the Linux half of $(OPEN).
              pkgs.xdg-utils
            ];

            # Register the hook on shell entry so nix users never have to remember `make hooks`.
            # Guarded and quiet: entering the shell must not fail because of it.
            # On every entry, not only when missing: nixpkgs' hook runs pre-commit by store path, which
            # a lock update and a garbage collection leave dangling.
            shellHook = ''
              if [ -d .git ]; then
                pre-commit install >/dev/null 2>&1 || true
              fi
            '';
          };
        };
    };
}
