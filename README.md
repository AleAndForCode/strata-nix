# Strata Nix flake

[Strata Terminal](https://github.com/Niko1221/Strata) for `x86_64-linux` NixOS hosts with an NVIDIA GPU and a CUDA 13-compatible driver.

## Run with Nix

`strata` is the default package. `strata-sandboxed` runs the same CLI through NixPak. Both launchers include the general CUDA engine for Flash-Next and the separate CUDA engine for Qwen4. Profiles that use component references select the appropriate engine on launch.

```sh
nix run github:AleAndForCode/strata-nix -- --help
nix run 'github:AleAndForCode/strata-nix#strata-sandboxed' -- --help
```

To check the sandboxed CUDA engine before setting up a model, run the component integrity check.

```sh
nix run 'github:AleAndForCode/strata-nix#strata-sandboxed' -- components engine --full
```

Run `launch` to open Strata's interactive model setup. Setup can download the model you select.

```sh
nix run 'github:AleAndForCode/strata-nix#strata-sandboxed' -- launch
```

## Models and assets in the sandbox

The sandbox gives Strata write access to `$XDG_DATA_HOME/strata`, with the standard per-user XDG data directory as the default base. To reuse an existing library in place, set `XDG_DATA_HOME` to the absolute path of the directory that contains your `strata` directory.

Keep model shards, packs, tokenizers, draft-model files, and run profiles in that library. If you relocate it, update any absolute asset paths in your profiles. Symlink targets must also be visible inside the sandbox. The sandbox gives Strata its own `strata` subdirectories under the XDG config, cache, and state directories.

Strata saves named launch presets under `$XDG_CONFIG_HOME/strata/launch-presets`, usually `~/.config/strata/launch-presets`. If an outer sandbox recreates your home directory, you can keep Strata's configuration in the persistent model library. With `XDG_DATA_HOME` set to that library's parent, run `mkdir -p -m 700 "$XDG_DATA_HOME/strata/xdg-config/strata"` and copy any existing Strata configuration there before recreating the outer sandbox. The sandboxed launcher uses this directory whenever you select that library. An explicit `XDG_CONFIG_HOME` takes precedence.

When choosing a location with `launch --data-dir`, point it inside the mounted library. To check a saved profile's files and GPU from inside the sandbox, set `XDG_DATA_HOME` as described above and replace `PROFILE.json` with the profile filename.

```sh
STRATA_NO_ACQUIRE=1 nix run 'github:AleAndForCode/strata-nix#strata-sandboxed' -- \
  components verify --profile "$XDG_DATA_HOME/strata/PROFILE.json" --live
```

## Use as a flake input

Add `strata` to your flake inputs and re-export either package. This example exposes both commands and makes the plain CLI the default.

```nix
{
  inputs.strata.url = "github:AleAndForCode/strata-nix";

  outputs = { strata, ... }: {
    packages.x86_64-linux = {
      inherit (strata.packages.x86_64-linux) default strata strata-sandboxed;
    };
  };
}
```
