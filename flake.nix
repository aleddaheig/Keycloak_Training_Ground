{
  description = "Reproducible pentest tooling for the security sandbox lab";

  # Pinned nixos-unstable revision (the narHash is recorded in flake.lock).
  # Keep the revision here rather than the branch: `nix flake update` would
  # otherwise move every nixpkgs-provided tool to a newer version.
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/2786a2a72088ecf32aea5b3ec52099e6a7cff78f";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      mkFor =
        system:
        import ./nix/default.nix {
          pkgs = import nixpkgs { inherit system; };
        };

      perSystem = f: nixpkgs.lib.genAttrs systems (system: f (mkFor system));
    in
    {
      packages = perSystem (env: env.packages);

      devShells = perSystem (env: {
        default = env.devShell;
      });

      # Use the toolset from another flake, e.g.
      #   nixpkgs.overlays = [ inputs.pentest-toolset.overlays.default ];
      overlays.default = final: prev: (import ./nix/default.nix { pkgs = prev; }).packages;
    };
}
