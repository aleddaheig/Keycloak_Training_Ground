{ pkgs }:
let
  inherit (pkgs) lib;
in
pkgs.buildNpmPackage {
  pname = "source-map-explorer";
  version = "2.5.3";

  src = pkgs.fetchurl {
    url = "https://github.com/danvk/source-map-explorer/archive/refs/tags/v2.5.3.tar.gz";
    hash = "sha256-nQStQuRNVcA+J+JK7RD2YGvotznNDr6nLCrOjNTaBrw=";
  };

  # npm 11 rejects the 2022 lockfile (fsevents); Node 22/npm 10 handles it.
  nodejs = pkgs.nodejs_22;
  npmDepsHash = "sha256-1yZrv1pe82r8GuJT/EXBB5NH+htezN4BJN8dX7v9zKE=";
  npmBuildScript = "build";
  makeCacheWritable = true;

  meta = {
    description = "Analyze and debug JavaScript bundle size";
    homepage = "https://github.com/danvk/source-map-explorer";
    license = lib.licenses.asl20;
    mainProgram = "source-map-explorer";
  };
}
