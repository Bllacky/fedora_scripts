#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'HELP'
Usage
  ./setup-topgrade.sh [--help]

Run as your regular user to install a Fedora 45 Topgrade profile at
${XDG_CONFIG_HOME:-$HOME/.config}/topgrade.d/fedora45.toml.

Install Topgrade separately using the upstream Fedora instructions.
https://github.com/topgrade-rs/topgrade#installation

The Python steps need pip-review on PATH. The OneDriveGUI step uses
$HOME/.local/bin/update-onedrive-gui when that updater is executable.
On Topgrade 18, the profile's cleanup, retry, and pip-review options take
precedence over conflicting values in the main configuration.
Run topgrade --dry-run to preview the configured steps.
HELP
}

if [[ $# -eq 1 && ( $1 == --help || $1 == -h ) ]]; then
    usage
    exit 0
fi
if (( $# )); then
    usage >&2
    exit 2
fi
if (( EUID == 0 )); then
    printf 'Run this script as your regular user.\n' >&2
    exit 1
fi

case ${XDG_CONFIG_HOME:-} in
    /*) config_dir=$XDG_CONFIG_HOME ;;
    *)  config_dir=${HOME:?Set HOME}/.config ;;
esac
profile_dir=$config_dir/topgrade.d
profile=$profile_dir/fedora45.toml

umask 077
mkdir -p -- "$profile_dir"
# Topgrade reads regular files in topgrade.d, so stage inside a subdirectory.
staging_dir=$(mktemp -d -- "$profile_dir/.fedora45.XXXXXXXX")
staged_profile=$staging_dir/fedora45.toml
trap 'rm -f -- "$staged_profile"; rmdir -- "$staging_dir"' EXIT

cat > "$staged_profile" <<'TOML'
[misc]
ask_retry = false
cleanup = true

[python]
enable_pip_review = true
enable_pip_review_local = true

[commands]
OneDriveGUI = "sh -c 'if [ -x \"$HOME/.local/bin/update-onedrive-gui\" ]; then exec \"$HOME/.local/bin/update-onedrive-gui\"; fi'"
TOML

# Publish the complete profile without replacing an existing file or symlink.
if link -- "$staged_profile" "$profile" 2>/dev/null; then
    printf 'Installed %s\n' "$profile"
elif [[ -f $profile && ! -L $profile ]] && cmp -s -- "$staged_profile" "$profile"; then
    printf 'Already configured at %s\n' "$profile"
elif [[ -e $profile || -L $profile ]]; then
    printf 'Existing profile differs from this setup at %s\n' "$profile" >&2
    exit 1
else
    printf 'Could not install the profile at %s\n' "$profile" >&2
    exit 1
fi
