{ pkgs, mkNixPak, runtime, entrypoint }:
let
  sandbox = mkNixPak {
    config =
      { sloth, ... }:
      let
        dataDir = sloth.concat' sloth.xdgDataHome "/strata";
        runtimeDir = sloth.concat' sloth.runtimeDir "/strata";
      in
      {
        app.package = entrypoint;
        flatpak.appId = "org.strataengine.Strata";
        gpu = {
          enable = true;
          provider = "nixos";
        };
        etc.sslCertificates.enable = true;
        bubblewrap = {
          network = true;
          clearEnv = true;
          sharePgid = true;
          tmpfs = [ "/run/strata/tmp" ];
          bind.rw = map sloth.mkdir [
            dataDir
            (sloth.concat' sloth.xdgConfigHome "/strata")
            (sloth.concat' sloth.xdgCacheHome "/strata")
            (sloth.concat' sloth.xdgStateHome "/strata")
            runtimeDir
          ];
          bind.ro = [
            [ "${runtime}/usr" "/usr" ]
            [ "${runtime}/usr/lib64" "/lib64" ]
            [ "${runtime}/usr/bin" "/bin" ]
            [ (sloth.env "STRATA_NVIDIA_SMI") "/run/strata/bin/nvidia-smi" ]
          ];
          bind.dev = [
            "/dev/nvidia0"
            "/dev/nvidiactl"
            "/dev/nvidia-uvm"
            "/dev/nvidia-uvm-tools"
            "/dev/nvidia-modeset"
            "/dev/nvidia-caps"
          ];
          env = {
            HOME = sloth.homeDir;
            XDG_DATA_HOME = sloth.xdgDataHome;
            XDG_CONFIG_HOME = sloth.xdgConfigHome;
            XDG_CACHE_HOME = sloth.xdgCacheHome;
            XDG_STATE_HOME = sloth.xdgStateHome;
            XDG_RUNTIME_DIR = runtimeDir;
            STRATA_DATA_DIR = dataDir;
            STRATA_NO_ACQUIRE = sloth.envOr "STRATA_NO_ACQUIRE" "";
            LANG = sloth.envOr "LANG" "C.UTF-8";
            TERM = sloth.envOr "TERM" "dumb";
            COLORTERM = sloth.envOr "COLORTERM" "";
            TMPDIR = "/run/strata/tmp";
            PATH = "/run/strata/bin:/usr/bin";
          };
        };
      };
  };
in
pkgs.writeShellApplication {
  name = "strata-sandboxed";
  runtimeInputs = [ pkgs.coreutils ];
  meta.mainProgram = "strata-sandboxed";
  passthru.nixpak = sandbox;
  text = ''
    if [[ -z "''${XDG_CONFIG_HOME:-}" && -n "''${XDG_DATA_HOME:-}" && -d "$XDG_DATA_HOME/strata/xdg-config/strata" ]]; then
      export XDG_CONFIG_HOME="$XDG_DATA_HOME/strata/xdg-config"
    fi
    state_home="''${XDG_STATE_HOME:-$HOME/.local/state}"
    export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-$state_home/strata/nixpak-runtime}"
    (umask 077; mkdir -p -- "$XDG_RUNTIME_DIR")
    nvidia_smi=$(type -P nvidia-smi || true)
    export STRATA_NVIDIA_SMI
    STRATA_NVIDIA_SMI=$(readlink -f -- "''${nvidia_smi:-/run/current-system/sw/bin/nvidia-smi}" \
      || printf '%s\n' /run/current-system/sw/bin/nvidia-smi)
    exec "${sandbox.config.script}/bin/strata" "$@"
  '';
}
