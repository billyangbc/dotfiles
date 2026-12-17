#!/usr/bin/env bash
#
# Thin wrapper around ansible-playbook. The playbook is dotfiles.yml; the
# inventory is ./hosts (remote machines) or ./host-local (this machine).
# If ./preset exists it is sourced first; see preset-example.

set -euo pipefail

ROOTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PRESET="$ROOTDIR/preset"
readonly ROOTDIR PRESET

usage() {
    cat <<'USAGE'
Usage: ./bootstrap.sh [--local] [--check] [host|group]

  (no arguments)   all hosts in ./hosts
  --local          this machine, via ./host-local
  --check          dry run: nothing is changed, differences are shown
  host|group       limit the run to one host or inventory group
  -h, --help       show this help
USAGE
}

die() {
    printf 'bootstrap: %s\n' "$*" >&2
    exit 1
}

if [ -f "$PRESET" ]; then
    # shellcheck source=/dev/null
    source "$PRESET"
fi

local_run=false
dry_run=false
target=''

while [ "$#" -gt 0 ]; do
    case "$1" in
        --local) local_run=true ;;
        --check) dry_run=true ;;
        -h | --help)
            usage
            exit 0
            ;;
        -*) die "unknown option: $1 (try --help)" ;;
        *)
            [ -z "$target" ] || die "only one host or group can be given: $1"
            target="$1"
            ;;
    esac
    shift
done

# Refuse to start without Ansible, instead of failing on the last line with a
# bare "command not found".
if ! command -v ansible-playbook >/dev/null 2>&1; then
    die "ansible-playbook not found. Install Ansible first (brew install ansible); on a new Mac see the README, On a new Mac."
fi

# Every run rewrites ~/.gitconfig, so refuse to start without a git identity.
if [ -z "${GIT_COMMITTER_NAME:-}" ] || [ -z "${GIT_COMMITTER_EMAIL:-}" ]; then
    die "GIT_COMMITTER_NAME and GIT_COMMITTER_EMAIL must be set. Put them in ./preset (see preset-example)."
fi
DOTFILES_USER="${DOTFILES_USER:-${USER:-$(id -un)}}"

if [ "$local_run" = true ]; then
    inventory="$ROOTDIR/host-local"
    [ -f "$inventory" ] || die "$inventory not found; the checkout is incomplete."
    # A local run never needs an SSH password. The admin password is needed for
    # Linux packages, for the login shell change, and once to create the Homebrew
    # prefix; Homebrew itself never needs root.
    if [ "$(uname)" != Darwin ] || [ "${SHELL:-}" != /bin/zsh ] || ! command -v brew >/dev/null 2>&1; then
        ask_pass=(--ask-become-pass)
    else
        ask_pass=()
    fi
else
    inventory="$ROOTDIR/hosts"
    [ -f "$inventory" ] || die "$inventory not found. Copy hosts-example to hosts and edit it."
    ask_pass=(--ask-pass --ask-become-pass)
fi
# A freshly copied hosts-example has every address commented out; without this
# check ansible would quietly run against nothing and report success.
if ! grep -qvE '^[[:space:]]*(#|;|\[|$)' "$inventory"; then
    die "$inventory lists no hosts. Edit it and uncomment at least one address."
fi

args=(-i "$inventory" "$ROOTDIR/dotfiles.yml")
if [ "$local_run" = false ]; then
    args+=(--extra-vars "ansible_user=$DOTFILES_USER")
fi
if [ -n "$target" ]; then
    args+=(--limit "$target")
fi
if [ "$dry_run" = true ]; then
    args+=(--check --diff)
fi

# ${arr[@]+...} keeps an empty ask_pass valid under `set -u` on bash 3.2 (macOS).
ansible-playbook "${args[@]}" ${ask_pass[@]+"${ask_pass[@]}"}
