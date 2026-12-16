# dotfiles

Personal macOS configuration managed as symlinks.

## Fresh install

### 1. Xcode Command Line Tools

macOS doesn't ship with git or build tools. Install them first:

```bash
xcode-select --install
```

A dialog will appear — click **Install** and wait for it to finish. This gives you `git`, `make`, `curl`, and the compiler toolchain.

### 2. Clone this repo

```bash
git clone git@github.com:noeszc/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

> If you haven't set up SSH keys yet, clone with HTTPS instead:
> `git clone https://github.com/noeszc/dotfiles.git ~/dotfiles`

### 3. Run the setup

```bash
bash install/setup.sh
```

It stops at the first step that fails and names it. In order, it:

- runs `git submodule init` and `git submodule update` for the tmux plugin manager;
- runs `install/homebrew.sh`, which installs Homebrew, then loads `brew` into the same shell (`zsh/rc.zsh` loads it in every new shell);
- runs `install/packages.sh`: `brew bundle` against `install/Brewfile`, then node LTS through `fnm` if no version is installed;
- runs `install/bootsrap.sh`: symlinks every `links.prop` entry into your home directory and installs the pstack skills. If a file already exists it asks what to do (skip / overwrite / backup). It lists any failure with the command to retry it.

Homebrew asks for your password. To run one step alone, call that script with `bash`.

Spaceman requires Apple silicon and macOS 14 or later. Before opening it,
disable any other window manager. Open Spaceman, grant Accessibility access in
its setup tour, and select **Start Tiling**. Homebrew also installs its
`spaceman` CLI.

### 4. Generate an SSH key

```bash
bash git/keygen.sh
```

Creates `~/.ssh/id_ed25519`, adds it to the macOS keychain and SSH agent, and
prints the public key ready to paste into GitHub.

See [git/README.md](git/README.md) for full details on the identity setup,
including how to add a separate work commit identity.

### 5. Apply macOS settings

```bash
bash install/macos.sh
```

Configures keyboard repeat rate, remaps Caps Lock → Escape, sets Finder to
column view, and disables the Spotlight shortcut (for Raycast).

> Requires sudo. Log out and back in for all changes to take effect.

### 6. Restart

Log out and back in (or reboot) so all system-level changes apply cleanly.

---

## Structure

```
dotfiles/
├── git/          # gitconfig, SSH config, keygen script
├── ghostty/      # terminal emulator config
├── nvim/         # Neovim config (lazy.nvim)
├── tmux/         # tmux config + tpm
├── zsh/          # shell config
└── install/      # Brewfile, bootstrap, macOS defaults
```

Each directory contains a `links.prop` that maps dotfiles → home directory paths.

## Day-to-day

| Task | Command |
|------|---------|
| Add a new symlink | Edit the relevant `links.prop`, re-run `bash install/bootsrap.sh` |
| Install a new brew package | Add to `install/Brewfile`, run `brew bundle --file install/Brewfile` |
| Switch work identity | Edit `~/.work.gitconfig` with new email |
| New SSH key | Run `bash git/keygen.sh` |

### Claude Code

Own skills are linked piece by piece from `claude/links.prop`.
Third-party skills installed as-is live outside this repo; copies I keep live here,
with their source noted in `claude/third_party`. Any job's context lives outside too.
`ca` lists accounts; `ca work` or `ca me` starts Claude Code with that profile and
passes arguments through. `work` is a link to `~/.claude`.
On every start, `ca` links the shared skills into the account.
Settings, plugins and conversations stay per account, under `~/.claude-accounts/`.
Env vars such as `ANTHROPIC_API_KEY` override account login; unset them for subscriptions.
