{ pkgs }:
let
  inherit (pkgs) lib;
  controlVersion = "0.1.75.2";
  engineVersion = "0.1.73";
  engineName = "${engineVersion}-linux-x86_64-cuda-cuda13";
  releases = "https://github.com/Niko1221/Strata/releases/download";
  runtimeLibs = with pkgs; [
    stdenv.cc.cc.lib
    libxcrypt-legacy
    zlib
  ];

  terminal = pkgs.runCommand "strata-control-${controlVersion}" {
    src = pkgs.fetchurl {
      url = "${releases}/v0.2.28/strata-control-${controlVersion}-linux-x86_64.tar.gz";
      hash = "sha256-9kLAlmTW/E+4z+pZfZM1N8XPwGJqxBCIGzbxOZrkmYs=";
    };
  } ''
    mkdir -p "$out"
    tar -xzf "$src" -C "$out" --exclude='data/experimental-speed-projection'
    patchShebangs --host "$out/bin/strata"
    test -x "$out/bin/strata"
  '';

  engine = pkgs.runCommand "strata-engine-${engineName}" {
    src = pkgs.fetchurl {
      url = "${releases}/v0.2.25/strata-engine-${engineName}.tar.gz";
      hash = "sha256-yya3Sk5isPgg5gDj2tDTDTO7afjeDyrTkW+ciCzuQaI=";
    };
  } ''
    mkdir -p "$out"
    # The signed component manifest covers the original archive members.
    tar -xzf "$src" -C "$out"
    test -x "$out/strata"
    test -f "$out/engine-component.json"
  '';

  meta = {
    description = "Strata Terminal and its NVIDIA CUDA 13 inference engine";
    homepage = "https://github.com/Niko1221/Strata";
    platforms = [ "x86_64-linux" ];
    mainProgram = "strata";
  };

  entrypoint = pkgs.writeShellScriptBin "strata" ''
    set -eu
    xdg_data="''${XDG_DATA_HOME:-$HOME/.local/share}"
    export STRATA_DATA_DIR="''${STRATA_DATA_DIR:-$xdg_data/strata}"
    export STRATA_COMPONENTS_DIR="''${STRATA_COMPONENTS_DIR:-$STRATA_DATA_DIR/components}"
    export STRATA_ENGINE_BACKEND=cuda
    export STRATA_NO_HANDOVER=1
    export STRATA_PYTHON="${terminal}/python/bin/python3"
    export LD_LIBRARY_PATH="/run/opengl-driver/lib:${lib.makeLibraryPath runtimeLibs}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export SSL_CERT_FILE="${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
    export REQUESTS_CA_BUNDLE="$SSL_CERT_FILE"

    engine_link="$STRATA_COMPONENTS_DIR/engine/${engineName}-nix"
    mkdir -p -- "$(dirname -- "$engine_link")"
    if [[ $(readlink -- "$engine_link") != "${engine}" ]]; then
      if [[ -e "$engine_link" && ! -L "$engine_link" ]]; then
        printf 'Strata engine path already exists: %s\n' "$engine_link" >&2
        exit 1
      fi
      ln -sfnT -- "${engine}" "$engine_link"
    fi
    exec "${terminal}/bin/strata" "$@"
  '';

  # Both launchers need the upstream ELF interpreter at /lib64.
  strata = pkgs.buildFHSEnv {
    pname = "strata";
    version = controlVersion;
    inherit meta;
    runScript = lib.getExe entrypoint;
    targetPkgs = _: runtimeLibs;
    dieWithParent = false;
  };
  runtime = strata.fhsenv;
in
{
  inherit strata runtime entrypoint;
}
