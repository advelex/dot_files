# dot_files

My Neovim and zsh setup for macOS, plus the same prompt for PowerShell on
Windows. Every setting is commented in the files themselves, so start there.

The old Vim / bash / fish configs live in the [`old`](https://github.com/advelex/dot_files/tree/old) branch.

## What's here

| Path | Goes to | What it is |
|---|---|---|
| `nvim/` | `~/.config/nvim/` | Neovim 0.12 config: built-in plugin manager (`vim.pack`), LSP, fzf-lua, custom statusline |
| `nvim/lua/statusline.lua` | | Small dependency-free statusline (mode, buffer number, path, git branch, diagnostics) |
| `nvim/nvim-pack-lock.json` | | Exact plugin versions, written by `vim.pack` |
| `zsh/prompt.zsh` | `~/.config/zsh/` | Two-line prompt with async git status, no plugins |
| `zsh/zshrc` | append to `~/.zshrc` | Editor aliases (`vi`/`vim` → `nvim`), prompt, `ls` colours |
| `powershell/Microsoft.PowerShell_profile.ps1` | `$PROFILE` | The same two-line prompt for Windows PowerShell 5.1 and PowerShell 7: no oh-my-posh, no Nerd Font |

## Setup on a new Mac

```bash
# Tools
brew install neovim fzf fd ripgrep
# Language servers (see the LSP section of nvim/init.lua)
brew install typescript pyright ruff lua-language-server vscode-langservers-extracted yaml-language-server terraform-ls

# Config files
git clone https://github.com/advelex/dot_files.git ~/dot_files
mkdir -p ~/.config/zsh
ln -s ~/dot_files/nvim ~/.config/nvim
ln -s ~/dot_files/zsh/prompt.zsh ~/.config/zsh/prompt.zsh
cat ~/dot_files/zsh/zshrc >> ~/.zshrc

# Git opens Neovim for commit messages
git config --global core.editor nvim
```

Plugins install themselves the first time Neovim starts.

## Setup on Windows (PowerShell prompt)

```powershell
git clone https://github.com/advelex/dot_files.git $HOME\dot_files
New-Item -ItemType Directory -Force (Split-Path $PROFILE) | Out-Null
if (Test-Path $PROFILE) { Copy-Item $PROFILE "$PROFILE.bak" }   # keep the old profile
Copy-Item $HOME\dot_files\powershell\Microsoft.PowerShell_profile.ps1 $PROFILE
```

Open a new terminal to see it. If PowerShell says running scripts is
disabled, allow your own scripts once with
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

Unlike the zsh version, git status runs in the foreground (PowerShell has no
`zle -F`), but it gives up after 500 ms so the prompt never hangs. Keep the file
saved as UTF-8 with BOM: Windows PowerShell 5.1 misreads UTF-8 without one.

## Most-used keys

Leader is Space. Full list with explanations in `nvim/init.lua`.

| Key | Does |
|---|---|
| `Space p` | find file (fzf-lua) |
| `Space /` or `Space -` | search text in the project |
| `Space Space` | open buffers |
| `Space 1`…`Space 0` | jump to buffer 1–10 (number shown in the statusline) |
| `gd`, `grr`, `K` | definition, references, docs (LSP) |
| `äd` / `öd` | next / previous problem (ö ä stand in for `[ ]` on a Finnish keyboard) |
