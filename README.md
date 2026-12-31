# 🛠️ rodericusifo's Dotfiles

Personal development environment configuration.

This repository is managed using the **Git Bare Repository** pattern to keep the home directory (`$HOME`) clean and free of unnecessary symlinks.

---

## 🚀 Quick Installation (New Machine / OS)

Run the following one-liner in your terminal to automatically set up dependencies, [Antidote](https://antidote.sh/), [Oh My Posh](https://ohmyposh.dev/), and apply all dotfiles configurations:

```bash
curl -fsSL https://raw.githubusercontent.com/rodericusifo/dotfiles/main/install.sh | bash
```

The remote repository is the source of truth. Local files that differ are backed up to `~/.dotfiles-backup/` before being replaced.

## 🔄 Daily Usage

Change a file and publish it:

```bash
dotfiles add ~/.zshrc
dotfiles commit -m "update zshrc"
dotfiles push
```

Get the latest version on another machine:

```bash
dotfiles pull --ff-only
```

- Put machine-specific settings in `~/.zshrc.local`. Never commit that file, and keep secrets in a password manager or Keychain instead.
- Plugins are pinned in `~/.zsh_plugins.txt`. To update one, change its commit SHA.
