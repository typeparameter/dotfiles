# dotfiles

These are my personal dotfiles for configuring development environments on macOS and Linux. The configuration is managed declaratively with [Nix] and [Home Manager], using platform-specific settings where appropriate.

## Installation

A working Nix installation is required. The `nix` command must be available in the current shell.

Run the installer from an interactive terminal.

```bash
curl -fsSL https://raw.githubusercontent.com/typeparameter/dotfiles/main/install.sh | bash
```

The installer performs the following steps.

- Detect and confirm the username and home directory
- Prompt for the Git user name and email
- Clone this repository to `~/.config/home-manager`
- Generate the machine-specific `local.nix`
- Install and activate Home Manager

### Non-interactive installation

When no controlling terminal is available, the installer runs non-interactively. This can also be requested explicitly.

```bash
curl -fsSL https://raw.githubusercontent.com/typeparameter/dotfiles/main/install.sh | NONINTERACTIVE=1 bash
```

Non-interactive installs use the username from `id -un` and the current `$HOME` without configuring a Git identity.

## Machine-specific configuration

`local.nix` holds settings for one machine. The repository contains a placeholder, which the installer replaces with your settings. Changes to it stay local and are never committed.

```nix
{
  system = "aarch64-darwin";

  # Home Manager settings for this machine
  module = { pkgs, ... }: {
    home.username = "drew";
    home.homeDirectory = "/Users/drew";
  };
}
```

When copying the configuration to a machine without git, write `local.nix` by hand.

## License

These dotfiles are licensed under the [MIT License](LICENSE), so others can build upon and tweak them as they see fit.


[Nix]: https://nixos.org/
[Home Manager]: https://github.com/nix-community/home-manager
