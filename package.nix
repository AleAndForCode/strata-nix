{ pkgs }:
let
  inherit (pkgs) lib;
  controlVersion = "0.1.78";
  cudaTarget = "linux-x86_64-cuda-cuda13";
  releases = "https://github.com/Niko1221/Strata/releases/download";
  runtimeLibs = with pkgs; [
    stdenv.cc.cc.lib
    libxcrypt-legacy
    zlib
  ];

  terminal = pkgs.runCommand "strata-control-${controlVersion}" {
    src = pkgs.fetchurl {
      url = "${releases}/v0.2.29/strata-control-${controlVersion}-linux-x86_64.tar.gz";
      hash = "sha256-WyQKY7ME7xX10C63mX/0o6WKqgFnW0Et50JD2fFp6qg=";
    };
  } ''
    mkdir -p "$out"
    tar -xzf "$src" -C "$out" --exclude='data/experimental-speed-projection'
    patchShebangs --host "$out/bin/strata"
    test -x "$out/bin/strata"
  '';

  mkEngine = { component, version, release, hash }:
    let
      name = "${component}-${version}-${cudaTarget}";
    in
    pkgs.runCommand name {
      src = pkgs.fetchurl {
        url = "${releases}/${release}/${name}.tar.gz";
        inherit hash;
      };
      passthru.componentDir = "${version}-${cudaTarget}-nix";
    } ''
      mkdir -p "$out"
      # The signed component manifest covers the original archive members.
      tar -xzf "$src" -C "$out"
      test -x "$out/strata"
      test -f "$out/engine-component.json"
    '';

  engine = mkEngine {
    component = "strata-engine";
    version = "0.1.73";
    release = "v0.2.25";
    hash = "sha256-yya3Sk5isPgg5gDj2tDTDTO7afjeDyrTkW+ciCzuQaI=";
  };
  qwen4Engine = mkEngine {
    component = "strata-q4-lite";
    version = "0.1.77";
    release = "v0.2.29";
    hash = "sha256-0VgSUEWokvTkA/YzsAwnLDL/XemdvFw29FgbmgmMfEE=";
  };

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

    link_engine() {
      local engine_link="$STRATA_COMPONENTS_DIR/$1" target="$2"
      if [[ $(readlink -- "$engine_link") != "$target" ]]; then
        if [[ -e "$engine_link" && ! -L "$engine_link" ]]; then
          printf 'Strata engine path already exists: %s\n' "$engine_link" >&2
          exit 1
        fi
        mkdir -p -- "$(dirname -- "$engine_link")"
        ln -sfnT -- "$target" "$engine_link"
      fi
    }
    link_engine "engine/${engine.componentDir}" "${engine}"
    link_engine "shapes/q4_lite/engine/${qwen4Engine.componentDir}" "${qwen4Engine}"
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
