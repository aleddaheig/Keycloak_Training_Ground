{ pkgs }:
let
  inherit (pkgs) lib;

  jsonschemaRsWheel =
    if pkgs.stdenv.hostPlatform.isAarch64 then
      pkgs.fetchurl {
        url = "https://files.pythonhosted.org/packages/01/6d/3ba304a10a8d12f09e34b170361f99109f2f83a9df4a568b007fe117d1cf/jsonschema_rs-0.61.2-cp310-abi3-manylinux_2_28_aarch64.whl";
        hash = "sha256-ZDbRg7kvK8eJnlLUxYF1p+ZiU3BuO2qwlgXVd4RS2Zo=";
      }
    else
      pkgs.fetchurl {
        url = "https://files.pythonhosted.org/packages/f6/55/cea8729869eb926830596effc581bc80d42def04061c90dd51c9da1489c9/jsonschema_rs-0.61.2-cp310-abi3-manylinux2014_x86_64.manylinux_2_17_x86_64.whl";
        hash = "sha256-LsxlMUTTtwgDvMe5Wz+HFL3DrUofgI1qp0dXLMzJWk0=";
      };

  python = pkgs.python3.override {
    packageOverrides = final: prev: {
      # Not in nixpkgs at all.
      harfile = final.buildPythonPackage {
        pname = "harfile";
        version = "0.7.1";
        pyproject = true;

        src = pkgs.fetchurl {
          url = "https://files.pythonhosted.org/packages/ca/de/d17bfc3b3f40948e73aecb60bececddfc042328a970a9ff2740f9ba1424f/harfile-0.7.1.tar.gz";
          hash = "sha256-FJKKVYz/VyUAjMzLe916TLzULgjm0aUUbgVqHZ4ta9M=";
        };

        build-system = [ final.hatchling ];
        doCheck = false;
      };

      hypothesis-graphql = final.buildPythonPackage {
        pname = "hypothesis-graphql";
        version = "0.13.7";
        pyproject = true;

        src = pkgs.fetchurl {
          url = "https://files.pythonhosted.org/packages/8c/fd/421946ed4edfe9ef30cccd0ed7dc3f75bf33015a342c05fd0cf2f2868a17/hypothesis_graphql-0.13.7.tar.gz";
          hash = "sha256-iWs4lfiThQPMNyKNn8ILj1C1zEl9a6Jnlc4iwaW5gAk=";
        };

        build-system = [ final.hatchling ];
        dependencies = with final; [
          graphql-core
          hypothesis
        ];
        doCheck = false;
      };

      # jwt_tool dependency; nixpkgs has no package for it.
      cprint = final.buildPythonPackage {
        pname = "cprint";
        version = "1.2.2";
        pyproject = true;

        src = pkgs.fetchurl {
          url = "https://files.pythonhosted.org/packages/54/de/2961e14022de7149375301c14aae3ce64e869eb25f81a2149893c3e6fb4f/cprint-1.2.2.tar.gz";
          hash = "sha256-g0aSdNskk5snqbOgPVKY/sbwdAjDF13A/CHVuiBvUcg=";
        };

        build-system = [ final.setuptools ];
        doCheck = false;
      };

      # Schemathesis 4.33.4 needs >=0.61.2; nixpkgs ships 0.46.5.
      # The wheel is abi3 (cp310+), so it works with Python 3.13.
      jsonschema-rs = final.buildPythonPackage {
        pname = "jsonschema-rs";
        version = "0.61.2";
        format = "wheel";
        src = jsonschemaRsWheel;

        nativeBuildInputs = [ pkgs.autoPatchelfHook ];
        buildInputs = [ pkgs.stdenv.cc.cc.lib ];
        doCheck = false;
      };
    };
  };

  ps = python.pkgs;

  withFido2 = python.withPackages (p: [ p.fido2 ]);

  schemathesis = ps.buildPythonApplication {
    pname = "schemathesis";
    version = "4.33.4";
    pyproject = true;

    src = pkgs.fetchurl {
      url = "https://files.pythonhosted.org/packages/8e/73/7a691f6088a8bf9e1f67010b9cca84e03376d42b356f8c37e2287bff4910/schemathesis-4.33.4.tar.gz";
      hash = "sha256-a5svF9EuZHTVpT2KYdDY4QYgwlkknLMKLXzyzWaItW0=";
    };

    build-system = [ ps.hatchling ];
    dependencies = with ps; [
      anyio
      click
      harfile
      hypothesis-graphql
      hypothesis
      jsonschema-rs
      pyrate-limiter
      pytest
      pyyaml
      requests
      rich
      typing-extensions
      werkzeug
    ];

    doCheck = false;
    pythonImportsCheck = [ "schemathesis" ];

    meta = {
      description = "Adaptive API testing for OpenAPI, GraphQL and gRPC";
      homepage = "https://schemathesis.readthedocs.io/";
      license = lib.licenses.mit;
      mainProgram = "schemathesis";
    };
  };
in
{
  inherit python schemathesis withFido2;

  withJwtTool = python.withPackages (
    p: with p; [
      cprint
      pycryptodomex
      ratelimit
      requests
      termcolor
    ]
  );

  fido2Wrapper = pkgs.writeShellScriptBin "python-fido2" ''
    exec ${withFido2}/bin/python3 "$@"
  '';
}
