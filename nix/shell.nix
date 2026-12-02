{ pkgs, packages }:
pkgs.mkShell {
  packages = [
    packages.arjun
    packages.burp
    packages.burp-extensions
    packages.ffuf
    packages.hashcat
    packages.httpx
    packages.jwt-tool
    packages.katana
    packages.kcadm
    packages.keycloak
    packages.keycloak-reference
    packages.mitmproxy
    packages.nmap
    packages.nuclei
    packages.nuclei-templates
    packages.oathtool
    packages.oidf-conformance-suite
    packages.python-fido2
    packages.python-with-fido2
    packages.schemathesis
    packages.semgrep
    packages.source-map-explorer
    packages.sqlmap
    packages.subfinder
    packages.testssl

    pkgs.curl
    pkgs.git
    pkgs.jq
    pkgs.openssl
  ];

  shellHook = ''
    export BURP_EXTENSIONS="${packages.burp-extensions}/share/burp/extensions"
    export NUCLEI_TEMPLATES_DIR="${packages.nuclei-templates}/share/nuclei-templates"
    export OIDF_CONFORMANCE_HOME="''${OIDF_CONFORMANCE_HOME:-''${XDG_DATA_HOME:-$HOME/.local/share}/oidf-conformance-suite}"

    echo "pentest toolset ready"
    echo "  Burp extensions:   $BURP_EXTENSIONS"
    echo "  Nuclei templates:  $NUCLEI_TEMPLATES_DIR"
    echo "  OIDF suite:        oidf-conformance-suite up"
    echo "  Keycloak reference: keycloak-reference  (port 8082)"
    echo "  Request cap:       5 req/s (ffuf, arjun, httpx, katana, nuclei, schemathesis, sqlmap, subfinder)"
  '';
}
