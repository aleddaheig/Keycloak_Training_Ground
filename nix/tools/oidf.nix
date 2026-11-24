{ pkgs }:
let
  oidfCompose = pkgs.writeText "oidf-conformance-compose.yml" ''
    name: oidf-conformance

    services:
      mongodb:
        image: mongo@sha256:01ac386c1c55e0f26ae1a516383baac2f29937eefe4b6276f8def33d4016e6bd
        volumes:
          - ./mongo/data:/data/db
        logging:
          driver: json-file
          options:
            max-size: 500k
            max-file: "5"

      nginx:
        image: registry.gitlab.com/openid/conformance-suite/nginx@sha256:64bf577af28e5dca60da7587610558d5f03d10510eb15ec8a5bcba8b7c580ec6
        ports:
          - "''${OIDF_HTTPS_PORT:-8443}:8443"
          - "''${OIDF_MTLS_PORT:-8444}:8444"
        networks:
          default:
            aliases:
              - localhost.emobix.co.uk
        depends_on:
          - server
        logging:
          driver: json-file
          options:
            max-size: 500k
            max-file: "5"

      server:
        image: registry.gitlab.com/openid/conformance-suite@sha256:03a8e437200966d7f1528305f1944ed34ece5fabeec7eab4e8d70d994b66ba79
        environment:
          BASE_URL: ''${BASE_URL:-https://localhost.emobix.co.uk:8443}
          BASE_MTLS_URL: ''${BASE_MTLS_URL:-https://localhost.emobix.co.uk:8444}
          MONGODB_HOST: mongodb
          SPRING_PROFILES_ACTIVE: ''${SPRING_PROFILES_ACTIVE:-dev}
          OIDC_GOOGLE_CLIENTID: ''${OIDC_GOOGLE_CLIENTID:-google-client}
          OIDC_GOOGLE_SECRET: ''${OIDC_GOOGLE_SECRET:-google-secret}
          OIDC_GITLAB_CLIENTID: ''${OIDC_GITLAB_CLIENTID:-gitlab-client}
          OIDC_GITLAB_SECRET: ''${OIDC_GITLAB_SECRET:-gitlab-secret}
        depends_on:
          - mongodb
        logging:
          driver: json-file
          options:
            max-size: 500k
            max-file: "5"
  '';
in
pkgs.writeShellScriptBin "oidf-conformance-suite" ''
  set -euo pipefail

  data_dir="''${OIDF_DATA_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/oidf-conformance-suite}"
  compose_file="${oidfCompose}"
  mkdir -p "$data_dir/mongo/data"

  compose() {
    if docker compose version >/dev/null 2>&1; then
      (cd "$data_dir" && docker compose --project-directory "$data_dir" -f "$compose_file" "$@")
    elif command -v docker-compose >/dev/null 2>&1; then
      (cd "$data_dir" && docker-compose --project-directory "$data_dir" -f "$compose_file" "$@")
    else
      echo "error: docker compose (v2) or docker-compose is required" >&2
      exit 1
    fi
  }

  cmd="''${1:-up}"
  if [ "$#" -gt 0 ]; then
    shift
  fi

  case "$cmd" in
    up)
      compose up -d "$@"
      cat <<EOF
OIDF Conformance Suite 5.3.4 is starting.

  URL:        https://localhost.emobix.co.uk:''${OIDF_HTTPS_PORT:-8443}
  mTLS:       https://localhost.emobix.co.uk:''${OIDF_MTLS_PORT:-8444}
  Data:       $data_dir

The suite certificate is self-signed. Add this to /etc/hosts if needed:

  127.0.0.1 localhost.emobix.co.uk

Then open the URL and accept the certificate warning.
EOF
      ;;
    down)
      compose down "$@"
      ;;
    reset)
      compose down -v --remove-orphans "$@"
      ;;
    logs)
      compose logs -f "$@"
      ;;
    ps)
      compose ps "$@"
      ;;
    *)
      echo "usage: oidf-conformance-suite {up|down|reset|logs|ps}" >&2
      exit 2
      ;;
  esac
''
