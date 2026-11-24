{ pkgs }:
let
  inherit (pkgs) lib;

  burpApi = pkgs.fetchurl {
    name = "burp-extender-api-2.1.jar";
    url = "https://repo1.maven.org/maven2/net/portswigger/burp/extender/burp-extender-api/2.1/burp-extender-api-2.1.jar";
    hash = "sha256-B6SBA5J1NmKrfoGWPoGmAVhM/IBvlO/j/nUrk3Cvg4k=";
  };

  jsonJar = pkgs.fetchurl {
    name = "json-20220320.jar";
    url = "https://repo1.maven.org/maven2/org/json/json/20220320/json-20220320.jar";
    hash = "sha256-Ht9/zqeaFrjf3TvJiN3sf4kIsfd2L98A05rLA3VCdHo=";
  };

  autorize = pkgs.fetchurl {
    name = "Autorize-1.9.4.jar";
    url = "https://portswigger.net/bappstore/bapps/download/f9bbac8c4acf4aefa4d7dc92a991af2f/36";
    hash = "sha256-ertX3UXOxXztsK6SyX7jdWvCrwLv057+1vZ6A4fM110=";
  };

  jwtEditor = pkgs.fetchurl {
    name = "JWT-Editor-2.6.2.jar";
    url = "https://portswigger.net/bappstore/bapps/download/26aaa5ded2f74beea19e2ed8345a93dd/22";
    hash = "sha256-XB7j1U72voNMYqvFKZnDlGaOvo8euNjN9HibXsj0njs=";
  };

  samlRaider = pkgs.fetchurl {
    name = "SAML-Raider-2.5.2.jar";
    url = "https://portswigger.net/bappstore/bapps/download/c61cfa893bb14db4b01775554f7b802e/29";
    hash = "sha256-u1xZfT8SUlUJyNwBgrPZE5Tky1GiyelnguAFbzNacJA=";
  };

  paramMiner = pkgs.fetchurl {
    name = "Param-Miner-1.59.jar";
    url = "https://portswigger.net/bappstore/bapps/download/17d2949a985c4b7ca092728dba871943/39";
    hash = "sha256-WYboVBHjnTNh0q3ePyUSAkgvl4ll9ie0MetbYH1yWXo=";
  };

  turboIntruder = pkgs.fetchurl {
    name = "Turbo-Intruder-2.0.1.jar";
    url = "https://portswigger.net/bappstore/bapps/download/9abaa233088242e8be252cd4ff534988/69";
    hash = "sha256-cc2lkE1/hX4cvIzN5r9N8YGQ9I8WYp/cnm8UM6gH/Uo=";
  };

  oauthscan = pkgs.stdenvNoCC.mkDerivation {
    pname = "oauthscan";
    version = "1.2";

    src = pkgs.fetchurl {
      url = "https://github.com/akabe1/OAUTHScan/archive/ef61603999bcc03b8c0cf7e323f6dbd6d1fc7de5.tar.gz";
      hash = "sha256-eHY3imiJreYSY7SECK/a9iehvJriz2CGGnGD5EMmi5M=";
    };

    nativeBuildInputs = [ pkgs.jdk21 ];

    buildPhase = ''
      runHook preBuild
      mkdir -p build/classes
      find src -name '*.java' -print > sources.txt
      ${pkgs.jdk21}/bin/javac --release 8 \
        -cp ${burpApi}:${jsonJar} \
        -d build/classes @sources.txt
      (cd build/classes && ${pkgs.jdk21}/bin/jar xf ${jsonJar})
      ${pkgs.jdk21}/bin/jar cf build/OAUTHScan-1.2.jar -C build/classes .
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm644 build/OAUTHScan-1.2.jar \
        $out/share/burp/extensions/OAUTHScan-1.2.jar
      install -Dm644 README.md $out/share/doc/oauthscan/README.md
      runHook postInstall
    '';

    meta = {
      description = "Burp Suite extension to verify OAuth 2.0 and OpenID security";
      homepage = "https://github.com/akabe1/OAUTHScan";
      license = lib.licenses.gpl3Only;
    };
  };

  burp-extensions = pkgs.stdenvNoCC.mkDerivation {
    pname = "burp-extensions";
    version = "2026.11";

    dontUnpack = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out/share/burp/extensions $out/bin

      install -m644 ${autorize} $out/share/burp/extensions/Autorize-1.9.4.jar
      install -m644 ${jwtEditor} $out/share/burp/extensions/JWT-Editor-2.6.2.jar
      install -m644 ${samlRaider} $out/share/burp/extensions/SAML-Raider-2.5.2.jar
      install -m644 ${paramMiner} $out/share/burp/extensions/Param-Miner-1.59.jar
      install -m644 ${turboIntruder} $out/share/burp/extensions/Turbo-Intruder-2.0.1.jar
      install -m644 ${oauthscan}/share/burp/extensions/OAUTHScan-1.2.jar \
        $out/share/burp/extensions/OAUTHScan-1.2.jar

      cat > $out/share/burp/extensions/README.txt <<'EOF'
        Burp extensions pinned by the Nix flake
        =======================================
        Autorize       1.9.4   (BApp Store serial 36)
        JWT Editor     2.6.2   (BApp Store serial 22)
        SAML Raider    2.5.2   (BApp Store serial 29)
        Param Miner    1.59    (BApp Store serial 39)
        Turbo Intruder 2.0.1   (BApp Store serial 69)
        OAUTHScan      1.2     (built from akabe1/OAUTHScan)

        Load them in Burp: Extensions -> Installed -> Add -> select the JAR.
        Param Miner and Turbo Intruder need Burp 2025.x or newer
        (MinPlatformVersion 27).
      EOF

      {
        printf '%s\n' '#!/bin/sh'
        printf 'echo "%s"\n' "${placeholder "out"}/share/burp/extensions"
      } > $out/bin/burp-extensions
      chmod +x $out/bin/burp-extensions

      runHook postInstall
    '';

    meta = {
      description = "Pinned Burp Suite extensions for the lab scenarios";
      mainProgram = "burp-extensions";
    };
  };

  burp = pkgs.writeShellScriptBin "burp" ''
    set -euo pipefail

    if [ -n "''${BURP_BIN:-}" ]; then
      exec "$BURP_BIN" "$@"
    fi

    java="''${BURP_JAVA:-${pkgs.jdk21}/bin/java}"
    jar="''${BURP_JAR:-}"

    if [ -z "$jar" ] && [ -n "''${BURP_HOME:-}" ]; then
      for candidate in \
        "$BURP_HOME/burpsuite_pro.jar" \
        "$BURP_HOME/burpsuite_community.jar"
      do
        if [ -f "$candidate" ]; then
          jar="$candidate"
          break
        fi
      done
    fi

    if [ -z "$jar" ]; then
      for candidate in \
        "$HOME/BurpSuiteProfessional/burpsuite_pro.jar" \
        "$HOME/BurpSuiteCommunity/burpsuite_community.jar" \
        "$HOME/.local/share/BurpSuiteProfessional/burpsuite_pro.jar" \
        "$HOME/.local/share/BurpSuiteCommunity/burpsuite_community.jar" \
        "/opt/BurpSuiteProfessional/burpsuite_pro.jar" \
        "/opt/BurpSuiteCommunity/burpsuite_community.jar"
      do
        if [ -f "$candidate" ]; then
          jar="$candidate"
          break
        fi
      done
    fi

    if [ -n "$jar" ]; then
      exec "$java" -jar "$jar" "$@"
    fi

    for candidate in \
      "$HOME/BurpSuiteProfessional/BurpSuiteProfessional" \
      "$HOME/BurpSuiteCommunity/BurpSuiteCommunity" \
      "/opt/BurpSuiteProfessional/BurpSuiteProfessional" \
      "/opt/BurpSuiteCommunity/BurpSuiteCommunity"
    do
      if [ -x "$candidate" ]; then
        exec "$candidate" "$@"
      fi
    done

    cat >&2 <<'EOF'
    Burp Suite was not found.

    Burp is proprietary and is not redistributed by this flake. Install it
    from https://portswigger.net/burp/releases, then either:

      export BURP_JAR=/path/to/burpsuite_pro.jar
      export BURP_HOME=/path/to/BurpSuiteProfessional
      export BURP_BIN=/path/to/BurpSuiteProfessional

    The wrapper uses Java 21 by default; override it with BURP_JAVA.
    EOF
    exit 1
  '';
in
{
  inherit burp burp-extensions;
}
