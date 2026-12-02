{ pkgs }:
let
  inherit (pkgs) lib;

  # Every target in the lab is a small localhost service. Five requests per
  # second keeps scans and fuzzers usable without overwhelming the lab (or the
  # host running it), and leaves headroom for the browser/proxy in front of it.
  requestsPerSecond = 5;
in
{
  inherit requestsPerSecond;

  /*
    Return `package` with `program` wrapped so that it starts with
    `flag <requestsPerSecond>`. The other binaries shipped by the package are
    kept, and the wrapper forwards every argument (including stdin/stdout),
    so the tool keeps its normal command line:

      nix run .#nuclei -- -u http://localhost:8080

    `subcommands` is for CLIs such as Schemathesis that only accept the rate
    option on a subcommand: the flag is inserted right after `run`/`fuzz` and
    every other invocation (--help, --version, ...) is passed through.
  */
  mkRateLimited =
    {
      package,
      program,
      flag,
      value,
      subcommands ? [ ],
    }:
    let
      exe = lib.getExe' package program;
      renderedValue = toString value;

      script =
        if subcommands == [ ] then
          ''
            exec ${exe} ${flag} ${renderedValue} "$@"
          ''
        else
          ''
            args=("$@")
            for i in "''${!args[@]}"; do
              case "''${args[$i]}" in
                ${lib.concatMapStringsSep "|" (name: name) subcommands})
                  exec ${exe} \
                    "''${args[@]:0:$((i + 1))}" \
                    ${flag} ${renderedValue} \
                    "''${args[@]:$((i + 1))}"
                  ;;
              esac
            done
            exec ${exe} "$@"
          '';

      wrapper = pkgs.writeShellScriptBin program ''
        set -euo pipefail
        ${script}
      '';
    in
    pkgs.runCommand "${program}-rate-limited"
      {
        meta = (package.meta or { }) // {
          mainProgram = program;
          description = "${
            package.meta.description or program
          } (wrapped to ${renderedValue} requests/second)";
        };
      }
      ''
        mkdir -p $out/bin
        for binary in ${package}/bin/*; do
          if [ "$(basename "$binary")" != "${program}" ]; then
            ln -s "$binary" "$out/bin/"
          fi
        done
        ln -s ${wrapper}/bin/${program} $out/bin/${program}
      '';
}
