# dotfiles

Ansible playbooks that set up git, vim and zsh on Debian machines and on macOS.
On macOS they also set up the base tools (Homebrew, uv with Python, fnm with
Node) and Ghostty, either on this machine or over SSH.

## What it does

| Role | Installs | Writes to the home directory |
|---|---|---|
| `homebrew` | Xcode command line tools, Homebrew (macOS only) | — |
| `git` | git | `~/.gitconfig`, `~/.gitignore_global` |
| `vim` | vim (Debian only; macOS uses the system vim) | `~/.vimrc`, `~/.vim/colors/`, `~/.vim/swap/` |
| `zsh` | zsh, tmux and more, plus oh-my-zsh | `~/.zshrc`, `~/.aliases`, `~/.oh-my-zsh/`, `~/.local/state/fnm_multishells/` on macOS |
| `python` | uv, Python 3.15 through uv (macOS only) | — |
| `node` | fnm, Node 24 LTS (macOS only) | — |
| `ghostty` | Ghostty (macOS only) | `~/.config/ghostty/config.ghostty` |

It also makes zsh the login shell when it is not already. On macOS, `~/.zshrc`
puts `~/.local/bin`, Homebrew and fnm on the PATH. The `homebrew`, `python`,
`node` and `ghostty` roles are skipped entirely on Debian.

## macOS base

The macOS roles need a native Apple Silicon terminal, not Rosetta.

- **Xcode command line tools.** When missing, Apple's install dialog is opened
  and the run waits up to 15 minutes for it to finish.
- **Homebrew.** Installed as a clone of `Homebrew/brew` in `/opt/homebrew`: the
  end state of Homebrew's own installer, as plain steps. Creating the prefix
  and adding it to `/etc/paths.d` are the two steps that need the admin
  password. A Homebrew that is already there is kept as it is.
- **uv and Python 3.15**, through `uv python install`. The system Python is left
  alone.
- **fnm and Node 24 LTS.** When nvm, volta, asdf or mise is in charge, nothing
  is installed and the run says so.

Whatever is already there is kept and never upgraded. Homebrew does not update,
clean up or send analytics because of a run; this lasts for the run only.

## On a new Mac

A Mac straight out of the box has no usable git, no Homebrew and no key that
GitHub knows of. The playbook installs git and Homebrew, but it cannot start by
itself: it has to be cloned with git and run with Ansible, and Ansible comes
with Homebrew. So three things come first, then the playbook takes over.

1. **Homebrew, which brings git.** On a new Mac `/usr/bin/git` and
   `/usr/bin/python3` are stubs that only offer to install Apple's command line
   developer tools, and git is part of those tools. Homebrew's installer
   installs them when they are missing (through Software Update, or through
   Apple's dialog if that fails) and asks for the admin password to create
   `/opt/homebrew`. It puts Homebrew on the PATH of every new shell, through
   `/etc/paths.d/homebrew`; for the shell you are in:

   ```bash
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   eval "$(/opt/homebrew/bin/brew shellenv)"
   ```

2. **Ansible.** Homebrew's package includes the `community.general` collection.

   ```bash
   brew install ansible     # and sshpass, to run the playbook on other machines
   ```

3. **The repository.** Clone over HTTPS, as in Usage below: the repository is
   public, so the clone needs nothing from the new Mac.

Then continue with Usage. The playbook installs Homebrew's git and the rest of
the table above, and keeps the Homebrew from step 1 as it is.

### Pushing from the new Mac

Over HTTPS, git asks for the GitHub user name and a personal access token
(https://github.com/settings/tokens) at the first push, and the macOS keychain
keeps them from then on.

To work with the SSH URL (`git@github.com:billyangbc/dotfiles.git`) instead,
the new Mac needs a key of its own on GitHub:

```bash
ssh-keygen -t ed25519 -C "$(scutil --get ComputerName)"   # Enter accepts the defaults
pbcopy < ~/.ssh/id_ed25519.pub                             # the public key, on the clipboard
```

The comment becomes the name of the key on GitHub, so it says which Mac the
key is from. Add it at https://github.com/settings/ssh/new, then check that
GitHub knows the Mac (answer `yes` when asked about github.com):

```bash
ssh -T git@github.com     # Hi <user>! You've successfully authenticated
```

### Run it from another Mac

When another Mac is already set up, the new one needs none of the three steps
above: run the playbook from there, over SSH (see Usage). The new Mac needs
Apple's command line developer tools first (`xcode-select --install`; Ansible
needs their python3), Remote Login turned on (System Settings → General →
Sharing), and an entry in `hosts`.

## Requirements

- Ansible with the `community.general` collection, on the machine you run from
  (`brew install ansible` or `pip install ansible` both include it).
- `sshpass` on the same machine: remote runs ask for the SSH password.
- SSH access and sudo on the targets. A Mac does not need git or Homebrew
  beforehand: the playbook installs both when they are missing. Only Ansible
  has to be there first; on a Mac that has none of them, see
  [On a new Mac](#on-a-new-mac).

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
when it needs one: for Linux packages, when the login shell is not zsh yet, or
when Homebrew still has to be installed.

A dry run reports package installs, config changes and Homebrew itself. The two
install commands that have no fixed target path, `uv python install` and
`fnm install`, only show as skipped.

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
the git editor, the zsh theme and plugins, and the Homebrew formulae on top of
the base (`homebrew_optional_packages`, empty unless you add to it, for example
`[macmon]`). Ghostty's settings are the plain
file `roles/ghostty/files/config.ghostty`; its `defaults/main.yml` only holds
the list of casks. To change them for one host, set the
variable in the inventory:

```ini
[pi_5]
192.0.2.205 zsh_theme=simple
```

### Versions

Every version the playbook sets lives in `versions.yml` at the repository root:
the Python release uv installs, the Node LTS line fnm installs, and the branch
Homebrew/brew and oh-my-zsh are cloned from. Upgrading one of them is a
one-line change there. Homebrew formulae and casks are not pinned: Homebrew
installs the latest of those, and the playbook never upgrades what is already
there.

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
