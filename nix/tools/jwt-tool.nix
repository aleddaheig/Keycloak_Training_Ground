{ pkgs, python }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "jwt-tool";
  version = "2.3.0";

  src = pkgs.fetchurl {
    url = "https://github.com/ticarpi/jwt_tool/archive/refs/tags/v2.3.0.tar.gz";
    hash = "sha256-D4wyqp9nzqQxLl34HUj3LcXa9X88wM4J1n23jiP75FE=";
  };

  nativeBuildInputs = [
    pkgs.makeWrapper
    pkgs.python3
  ];

  postPatch = ''
    ${pkgs.python3}/bin/python3 - <<'PY'
    import re
    from pathlib import Path

    path = Path("jwt_tool.py")
    source = path.read_text()

    # Python 3.14's configparser refuses to write keys containing ':'. These
    # entries are only comments in the generated INI file, so drop them.
    source = re.sub(r"\s*'#[^']*': None,?", "", source)

    # First-run setup should continue with the config it just wrote instead of
    # exiting and asking the user to run the command again.
    source = source.replace(
        "    exit(1)\n\n\n@sleep_and_retry",
        "    return\n\n\n@sleep_and_retry",
    )
    source = source.replace(
        "        createConfig()\n    if config['services']['jwt_tool_version']",
        "        createConfig()\n        config.read(configFileName)\n    if config['services']['jwt_tool_version']",
    )

    # The bundled data files live next to the script in the Nix store, not in
    # the user's current directory.
    share = "${placeholder "out"}/share/jwt-tool"
    source = source.replace("'wordlist': 'jwt-common.txt'", f"'wordlist': '{share}/jwt-common.txt'")
    source = source.replace("'commonHeaders': 'common-headers.txt'", f"'commonHeaders': '{share}/common-headers.txt'")
    source = source.replace("'commonPayloads': 'common-payloads.txt'", f"'commonPayloads': '{share}/common-payloads.txt'")

    # A previous failed write can leave a config with only some sections.
    # Validate it and rebuild instead of failing later with KeyError.
    source = source.replace(
        "    if (os.path.isfile(configFileName)):\n        config.read(configFileName)\n        print(configFileName)\n",
        "    def configIsComplete(cfg):\n"
        "        return (cfg.has_section('crypto')\n"
        "            and cfg.has_section('customising')\n"
        "            and cfg.has_section('services')\n"
        "            and cfg.has_option('services', 'jwt_tool_version')\n"
        "            and cfg.has_section('input')\n"
        "            and cfg.has_section('argvals'))\n"
        "\n"
        "    if (os.path.isfile(configFileName)):\n"
        "        config.read(configFileName)\n"
        "        print(configFileName)\n"
        "        if not configIsComplete(config):\n"
        "            cprintc(\"Existing config file is incomplete - backing it up and rebuilding.\", \"red\")\n"
        "            os.replace(configFileName, configFileName+\".broken\")\n"
        "            createConfig()\n"
        "            config.read(configFileName)\n",
    )

    # Write atomically so an interrupted/failed write cannot leave a partial
    # config behind again.
    source = source.replace(
        "    with open(configFileName, 'w') as configfile:\n        config.write(configfile)\n",
        "    configTmpFileName = configFileName + '.tmp'\n"
        "    with open(configTmpFileName, 'w') as configfile:\n"
        "        config.write(configfile)\n"
        "    os.replace(configTmpFileName, configFileName)\n",
    )

    path.write_text(source)
    PY
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/jwt-tool $out/bin
    cp jwt_tool.py common-headers.txt common-payloads.txt jwks-common.txt jwt-common.txt $out/share/jwt-tool/
    makeWrapper ${python.withJwtTool}/bin/python3 $out/bin/jwt_tool \
      --add-flags $out/share/jwt-tool/jwt_tool.py
    runHook postInstall
  '';

  meta = {
    description = "Toolkit for testing, tweaking and cracking JSON Web Tokens";
    homepage = "https://github.com/ticarpi/jwt_tool";
    mainProgram = "jwt_tool";
  };
}
