{ pkgs }:
let
  # The lab targets the Red Hat build of Keycloak 26.6.7, so the reference
  # server and kcadm use the same Red Hat distribution instead of the upstream
  # 26.7.0 build from nixpkgs.
  rhbkVersion = "26.6.7";
  rhbkBuild = "${rhbkVersion}.redhat-00003";
  rhbkDistUrl =
    "https://maven.repository.redhat.com/ga/org/keycloak/keycloak-quarkus-dist/${rhbkBuild}/keycloak-quarkus-dist-${rhbkBuild}.zip";

  keycloak = pkgs.keycloak.overrideAttrs (old: {
    version = rhbkVersion;

    src = pkgs.fetchurl {
      url = rhbkDistUrl;
      hash = "sha256-x4GcWxC85oqrI1JtUFgjQaetTW3fXNAHRb73txMRETQ=";
    };

    # `src` is the Red Hat zip, not the GitHub release zip that nixpkgs
    # normally unpacks, so the generic unpacker needs unzip.
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.unzip ];
  });

  keycloak-reference = pkgs.writeShellScriptBin "keycloak-reference" ''
    set -euo pipefail

    data_dir="''${KC_DATA_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/keycloak-reference}"
    mkdir -p "$data_dir"

    if [ ! -e "$data_dir/bin/kc.sh" ]; then
      cp -r ${keycloak}/. "$data_dir/"
      chmod -R u+w "$data_dir"
    fi

    # nixpkgs installs bin/kc.sh as a compiled launcher that always execs the
    # read-only store copy. Run the relocated script instead so Quarkus can
    # rewrite lib/quarkus inside the writable data directory.
    if [ -e "$data_dir/bin/.kc.sh-wrapped" ]; then
      cp "$data_dir/bin/.kc.sh-wrapped" "$data_dir/bin/kc.sh"
      chmod +x "$data_dir/bin/kc.sh"
    fi

    export JAVA_HOME="${pkgs.jre_headless}"
    export PATH="${pkgs.jre_headless}/bin:$PATH"
    export KC_HOME_DIR="$data_dir"
    export KC_CONF_DIR="$data_dir/conf"
    export KC_BOOTSTRAP_ADMIN_USERNAME="''${KC_BOOTSTRAP_ADMIN_USERNAME:-admin}"
    export KC_BOOTSTRAP_ADMIN_PASSWORD="''${KC_BOOTSTRAP_ADMIN_PASSWORD:-admin}"

    exec "$data_dir/bin/kc.sh" start-dev --http-port="''${KEYCLOAK_HTTP_PORT:-8082}" "$@"
  '';

  kcadm = pkgs.writeShellScriptBin "kcadm" ''
    exec ${keycloak}/bin/kcadm.sh "$@"
  '';
in
{
  inherit keycloak keycloak-reference kcadm;
}
