{ pkgs }:
let
  python = import ./python.nix { inherit pkgs; };
  burp = import ./tools/burp.nix { inherit pkgs; };
  keycloak = import ./tools/keycloak.nix { inherit pkgs; };
  oidf = import ./tools/oidf.nix { inherit pkgs; };
  jwtTool = import ./tools/jwt-tool.nix { inherit pkgs python; };
  sourceMapExplorer = import ./tools/source-map-explorer.nix { inherit pkgs; };

  packages = {
    arjun = pkgs.arjun;
    ffuf = pkgs.ffuf;
    hashcat = pkgs.hashcat;
    httpx = pkgs.httpx;
    jwt-tool = jwtTool;
    katana = pkgs.katana;
    mitmproxy = pkgs.mitmproxy;
    nmap = pkgs.nmap;
    nuclei = pkgs.nuclei;
    nuclei-templates = pkgs.nuclei-templates;
    oathtool = pkgs.oath-toolkit.overrideAttrs (old: {
      meta = old.meta // {
        mainProgram = "oathtool";
      };
    });
    oidf-conformance-suite = oidf;
    python-fido2 = python.fido2Wrapper;
    python-with-fido2 = python.withFido2;
    schemathesis = python.schemathesis;
    semgrep = pkgs.semgrep;
    source-map-explorer = sourceMapExplorer;
    sqlmap = pkgs.sqlmap;
    subfinder = pkgs.subfinder;
    testssl = pkgs.testssl;
  } // burp // keycloak;
in
{
  inherit packages;
  devShell = import ./shell.nix { inherit pkgs packages; };
}
