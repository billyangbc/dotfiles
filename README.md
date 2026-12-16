# dotfiles

Ansible playbooks that set up git, vim and zsh on Debian machines and on macOS,
plus Ghostty on macOS only, either on this machine or over SSH.

## What it does

| Role | Installs | Writes to the home directory |
|---|---|---|
| `git` | git | `~/.gitconfig`, `~/.gitignore_global` |
| `vim` | vim (Debian only; macOS uses the system vim) | `~/.vimrc`, `~/.vim/colors/`, `~/.vim/swap/` |
| `zsh` | zsh, tmux and more, plus oh-my-zsh | `~/.zshrc`, `~/.aliases`, `~/.oh-my-zsh/` |
| `ghostty` | Ghostty (macOS only) | `~/.config/ghostty/config.ghostty` |

It also makes zsh the login shell when it is not already. The `ghostty` role
is skipped entirely on Debian.

## Requirements

- Ansible with the `community.general` collection, on the machine you run from
  (`brew install ansible` or `pip install ansible` both include it).
- `sshpass` on the same machine: remote runs ask for the SSH password.
- Homebrew on macOS targets. SSH access and sudo on Debian targets.

## Usage

```bash
git clone https://github.com/billyangbc/dotfiles.git
cd dotfiles
cp preset-example preset   # then edit: your git identity
cp hosts-example hosts     # then edit: your remote machines, if any

./bootstrap.sh --check     # dry run: shows what would change, writes nothing
./bootstrap.sh --local     # this machine
./bootstrap.sh             # every host in ./hosts, over SSH
./bootstrap.sh pi_5        # one host or group
```

`--check` can be added to any of these. A local run asks for a sudo password only
when it needs one: for Linux packages, or when the login shell is not zsh yet.

A remote run logs in as `$DOTFILES_USER` (from `preset`, otherwise your local
user name) on every host, even where the inventory sets `ansible_user`.

**The first run overwrites `~/.gitconfig`, `~/.zshrc`, `~/.vimrc` and
`~/.config/ghostty/config.ghostty`**, keeping a
timestamped copy next to each. Move anything you want to keep into the matching
`.local` file first (see below).

To run a single role, call `ansible-playbook` directly:

```bash
source preset
ansible-playbook -i host-local dotfiles.yml --tags vim
```

## Customizing

Settings live in `roles/<role>/defaults/main.yml`: package lists per platform,
the git editor, the zsh theme and plugins. Ghostty's settings are the plain
file `roles/ghostty/files/config.ghostty`; its `defaults/main.yml` only holds
the list of casks. To change them for one host, set the
variable in the inventory:

```ini
[pi_5]
192.0.2.205 zsh_theme=simple
```

### Machine-specific settings

The files above are rewritten on every run. Anything that belongs to a single
machine goes into a file next to them, which the playbook never touches:

| Managed file | Yours |
|---|---|
| `~/.gitconfig` | `~/.gitconfig.local` |
| `~/.zshrc` | `~/.zshrc.local` |
| `~/.vimrc` | `~/.vimrc.local` |
| `~/.config/ghostty/config.ghostty` | `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty` |

PATH entries for pipx, pnpm or Go, for example, belong in `~/.zshrc.local`.
macOS loads the Ghostty file in `Application Support` after the one in
`.config`, so anything in it wins over the managed settings.

### Aliases

`roles/zsh/files/aliases` is copied to `~/.aliases`, which `~/.zshrc` sources.

## Private files

`hosts` and `preset` are not committed. Start from `hosts-example` and
`preset-example`.

## Checking the repository

```bash
ansible-lint
/Applications/Ghostty.app/Contents/MacOS/ghostty +validate-config \
  --config-file=roles/ghostty/files/config.ghostty
```

The Ghostty check runs against the installed version. It prints an error line
for every problem and nothing for a valid file; its exit code is 0 either way.
