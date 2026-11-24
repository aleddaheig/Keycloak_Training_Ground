{ pkgs }:
let
  # The lab compose runs Keycloak 26.7.0, so pin the reference/kcadm build too.
  keycloak = pkgs.keycloak.overrideAttrs (old: {
    version = "26.7.0";

    src = pkgs.fetchzip {
      url = "https://github.com/keycloak/keycloak/releases/download/26.7.0/keycloak-26.7.0.zip";
      hash = "sha256-QfPCgwUZYwiCWZgL8DVlVAYE3AoZnDHn99j+f/oo0Hs=";
    };
  });

  keycloak-reference = pkgs.writeShellScriptBin "keycloak-reference" ''
    set -euo pipefail

    data_dir="''${KC_DATA_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/keycloak-reference}"
    mkdir -p "$data_dir"

    if [ ! -e "$data_dir/bin/kc.sh" ]; then
      cp -r ${keycloak}/. "$data_dir/"
      chmod -R u+w "$data_dir"
    fi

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
