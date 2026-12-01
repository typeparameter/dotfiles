#!/usr/bin/env bash

set -euo pipefail

readonly DOTFILES_REPOSITORY_URL='https://github.com/typeparameter/dotfiles'
readonly DOTFILES_BRANCH="${DOTFILES_BRANCH:-main}"

readonly COLOR_RED=$'\033[31m'
readonly COLOR_GREEN=$'\033[32m'
readonly COLOR_CYAN=$'\033[36m'
readonly COLOR_RESET=$'\033[0m'

use_stdout_color='false'
use_stderr_color='false'
if [[ -z "${NO_COLOR+x}" && "${TERM:-}" != 'dumb' ]]; then
  if [[ -t 1 ]]; then
    use_stdout_color='true'
  fi
  if [[ -t 2 ]]; then
    use_stderr_color='true'
  fi
fi
readonly use_stdout_color
readonly use_stderr_color

info() {
  if [[ "$use_stdout_color" == 'true' ]]; then
    printf '%s%s%s\n' "$COLOR_CYAN" "$*" "$COLOR_RESET"
  else
    printf '%s\n' "$*"
  fi
}

success() {
  if [[ "$use_stdout_color" == 'true' ]]; then
    printf '%s%s%s\n' "$COLOR_GREEN" "$*" "$COLOR_RESET"
  else
    printf '%s\n' "$*"
  fi
}

die() {
  if [[ "$use_stderr_color" == 'true' ]]; then
    printf '%serror: %s%s\n' "$COLOR_RED" "$*" "$COLOR_RESET" >&2
  else
    printf 'error: %s\n' "$*" >&2
  fi
  exit 1
}

prompt_with_default() {
  local label="$1"
  local default_value="$2"
  local value

  printf '%s [%s]: ' "$label" "$default_value" >&3
  IFS= read -r value <&3 || die 'Could not read from the terminal.'

  if [[ -z "$value" ]]; then
    value="$default_value"
  fi

  printf '%s' "$value"
}

prompt_required() {
  local label="$1"
  local value

  while true; do
    printf '%s: ' "$label" >&3
    IFS= read -r value <&3 || die 'Could not read from the terminal.'

    if [[ -n "$value" ]]; then
      printf '%s' "$value"
      return
    fi

    printf 'A value is required.\n' >&3
  done
}

run_attached() {
  if [[ "$interactive" == 'true' ]]; then
    "$@" <&3
  else
    "$@" </dev/null
  fi
}

nix_escape() {
  local value="$1"

  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  value="${value//\$/\\\$}"

  printf '%s' "$value"
}

interactive='false'
if [[ -z "${NONINTERACTIVE:-}" ]] && : <>/dev/tty 2>/dev/null; then
  interactive='true'
  exec 3<>/dev/tty
fi
readonly interactive

if ! command -v nix >/dev/null 2>&1; then
  die 'Nix must be installed and available before running this installer.'
fi

if ! nix --version </dev/null >/dev/null 2>&1; then
  die 'Nix is installed but is not working for the current user.'
fi

# Enable flakes until Home Manager's nix.conf takes over
export NIX_CONFIG='extra-experimental-features = nix-command flakes'

if ! system="$(nix eval --impure --raw --expr builtins.currentSystem </dev/null)" || [[ -z "$system" ]]; then
  die 'Could not determine the Nix system type.'
fi

if ! username="$(id -un 2>/dev/null)" || [[ -z "$username" ]]; then
  die 'Could not determine the current username.'
fi

home_directory="${HOME:-}"
if [[ -z "$home_directory" || "$home_directory" != /* ]]; then
  die 'HOME must be set to an absolute path before running this installer.'
fi

printf '\n'
info 'This installer will:'
printf '%s\n' \
  "  - Clone ${DOTFILES_REPOSITORY_URL} into ~/.config/home-manager" \
  '  - Generate the local Home Manager configuration' \
  '  - Install and activate Home Manager'
printf '\n'

if [[ "$interactive" == 'true' ]]; then
  username="$(prompt_with_default 'Username' "$username")"

  while true; do
    requested_home_directory="$(prompt_with_default 'Home directory' "$home_directory")"
    if [[ "$requested_home_directory" == /* ]]; then
      home_directory="$requested_home_directory"
      break
    fi
    printf 'The home directory must be an absolute path.\n' >&3
  done

  git_user_name="$(prompt_required 'Git user name')"
  git_user_email="$(prompt_required 'Git user email')"
else
  info 'Running non-interactively with:'
  printf '  Username: %s\n' "$username"
  printf '  Home directory: %s\n' "$home_directory"
  printf '\n'
fi

if [[ ! -d "$home_directory" ]]; then
  die "The home directory '${home_directory}' does not exist."
fi

config_directory="${home_directory}/.config/home-manager"
if [[ -e "$config_directory" || -L "$config_directory" ]]; then
  die "An existing Home Manager configuration was found at '${config_directory}'. It will not be overwritten."
fi

mkdir -p "${home_directory}/.config"

info 'Cloning the dotfiles repository...'
if ! run_attached nix shell nixpkgs#git --command \
  git clone --branch "$DOTFILES_BRANCH" "$DOTFILES_REPOSITORY_URL" "$config_directory"
then
  die "Could not clone '${DOTFILES_REPOSITORY_URL}'. Check the repository URL and network connection."
fi

# Keep local edits to local.nix out of git
if ! run_attached nix shell nixpkgs#git --command \
  git -C "$config_directory" update-index --skip-worktree local.nix
then
  die "Could not mark '${config_directory}/local.nix' as skip-worktree."
fi

{
  cat <<EOF
{
  system = "$(nix_escape "$system")";

  module = {
    home.username = "$(nix_escape "$username")";
    home.homeDirectory = "$(nix_escape "$home_directory")";
EOF

  if [[ "$interactive" == 'true' ]]; then
    cat <<EOF

    programs.git.settings.user = {
      name = "$(nix_escape "$git_user_name")";
      email = "$(nix_escape "$git_user_email")";
    };
EOF
  fi

  printf '%s\n' '  };' '}'
} > "${config_directory}/local.nix"

info 'Installing and activating Home Manager...'

export HOME="$home_directory"
export USER="$username"
unset XDG_CONFIG_HOME
cd "$config_directory"

if ! run_attached nix run --inputs-from "$config_directory" home-manager -- switch; then
  die "Home Manager installation failed. The dotfiles checkout remains at '${config_directory}'."
fi

success 'Home Manager is installed and the dotfiles are active.'
