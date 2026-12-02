{ pkgs }:
let
  python = import ./python.nix { inherit pkgs; };
  burp = import ./tools/burp.nix { inherit pkgs; };
  keycloak = import ./tools/keycloak.nix { inherit pkgs; };
  oidf = import ./tools/oidf.nix { inherit pkgs; };
  jwtTool = import ./tools/jwt-tool.nix { inherit pkgs python; };
  sourceMapExplorer = import ./tools/source-map-explorer.nix { inherit pkgs; };

  rateLimit = import ./lib/rate-limit.nix { inherit pkgs; };
  inherit (rateLimit) mkRateLimited requestsPerSecond;

  # Options used by the wrappers below:
  #   --rate-limit / -rl / -rate : requests per second (projectdiscovery tools
  #                                and ffuf), so 5 is passed straight through;
  #   --delay                    : seconds between requests (sqlmap), so the
  #                                equivalent of 5 req/s is 0.2s;
  #   --rate-limit 5/s           : Schemathesis' "<limit>/<duration>" form.
  packages = {
    arjun = mkRateLimited {
      package = pkgs.arjun;
      program = "arjun";
      flag = "--rate-limit";
      value = requestsPerSecond;
    };
    ffuf = mkRateLimited {
      package = pkgs.ffuf;
      program = "ffuf";
      flag = "-rate";
      value = requestsPerSecond;
    };
    hashcat = pkgs.hashcat;
    httpx = mkRateLimited {
      package = pkgs.httpx;
      program = "httpx";
      flag = "-rl";
      value = requestsPerSecond;
    };
    jwt-tool = jwtTool;
    katana = mkRateLimited {
      package = pkgs.katana;
      program = "katana";
      flag = "-rl";
      value = requestsPerSecond;
    };
    mitmproxy = pkgs.mitmproxy;
    nmap = pkgs.nmap;
    nuclei = mkRateLimited {
      package = pkgs.nuclei;
      program = "nuclei";
      flag = "-rl";
      value = requestsPerSecond;
    };
    nuclei-templates = pkgs.nuclei-templates;
    oathtool = pkgs.oath-toolkit.overrideAttrs (old: {
      meta = old.meta // {
        mainProgram = "oathtool";
      };
    });
    oidf-conformance-suite = oidf;
    python-fido2 = python.fido2Wrapper;
    python-with-fido2 = python.withFido2;
    schemathesis = mkRateLimited {
      package = python.schemathesis;
      program = "schemathesis";
      flag = "--rate-limit";
      value = "${toString requestsPerSecond}/s";
      subcommands = [
        "run"
        "fuzz"
      ];
    };
    semgrep = pkgs.semgrep;
    source-map-explorer = sourceMapExplorer;
    sqlmap = mkRateLimited {
      package = pkgs.sqlmap;
      program = "sqlmap";
      flag = "--delay";
      value = "0.2"; # 1 / 5 s between requests
    };
    subfinder = mkRateLimited {
      package = pkgs.subfinder;
      program = "subfinder";
      flag = "-rl";
      value = requestsPerSecond;
    };
    testssl = pkgs.testssl;
  } // burp // keycloak;
in
{
  inherit packages;
  devShell = import ./shell.nix { inherit pkgs packages; };
}
