# dot_files

My Neovim and zsh setup for macOS, plus the same Neovim config and prompt for
PowerShell on Windows. Every setting is commented in the files themselves, so
start there.

The old Vim / bash / fish configs live in the [`old`](https://github.com/advelex/dot_files/tree/old) branch.

## What's here

| Path | Goes to | What it is |
|---|---|---|
| `nvim/` | `~/.config/nvim/` (Windows: `%LOCALAPPDATA%\nvim`) | Neovim 0.12 config: built-in plugin manager (`vim.pack`), LSP, fzf-lua, render-markdown, custom statusline |
| `nvim/lua/statusline.lua` | | Small dependency-free statusline (mode, buffer number, path, git branch, diagnostics) |
| `nvim/nvim-pack-lock.json` | | Exact plugin versions, written by `vim.pack` |
| `zsh/prompt.zsh` | `~/.config/zsh/` | Two-line prompt with async git status, no plugins |
| `zsh/zshrc` | sourced from `~/.zshrc` | Editor aliases (`vi`/`vim` → `nvim`), prompt, `ls` colours, fzf keys (Ctrl+T files, Ctrl+R history, Alt+C cd), 50k shared history, grey suggestions as you type |
| `powershell/Microsoft.PowerShell_profile.ps1` | `$PROFILE` | The same two-line prompt for Windows PowerShell 5.1 and PowerShell 7 (no oh-my-posh, no Nerd Font), and the same `vi`/`vim` → `nvim` aliases |

## Setup on a new Mac

```bash
# Tools
brew install neovim fzf fd ripgrep zsh-autosuggestions
# Language servers (see the LSP section of nvim/init.lua)
brew install typescript pyright ruff lua-language-server vscode-langservers-extracted yaml-language-server terraform-ls

# Config files
git clone https://github.com/advelex/dot_files.git ~/dot_files
mkdir -p ~/.config/zsh
ln -s ~/dot_files/nvim ~/.config/nvim
ln -s ~/dot_files/zsh/prompt.zsh ~/.config/zsh/prompt.zsh
echo 'source ~/dot_files/zsh/zshrc' >> ~/.zshrc

# Git opens Neovim for commit messages
git config --global core.editor nvim
```

Plugins install themselves the first time Neovim starts.

Everything is linked or sourced from the repo, so editing a file in
`~/dot_files` changes the live setup (open a new terminal for zsh changes).
`~/.zshrc` itself stays a normal file for machine-specific lines, such as the
ones installers add, so those don't end up in the repo.

## Setup on Windows (Neovim)

The same `nvim/` folder works on Windows 11; the few Windows differences are
handled in the files.

```powershell
# Tools (Neovim's installer asks for admin rights once; the rest don't)
winget install Neovim.Neovim junegunn.fzf sharkdp.fd BurntSushi.ripgrep.MSVC
# Language servers (see the LSP section of nvim/init.lua; npm comes with Node.js)
winget install astral-sh.ruff LuaLS.lua-language-server Hashicorp.TerraformLanguageServer
npm install -g typescript pyright vscode-langservers-extracted yaml-language-server

# Config: %LOCALAPPDATA%\nvim points to the repo (a junction needs no admin rights)
git clone https://github.com/advelex/dot_files.git $HOME\dot_files
New-Item -ItemType Junction -Path $env:LOCALAPPDATA\nvim -Target $HOME\dot_files\nvim
```

Open a new terminal so the updated PATH is picked up. Plugins install themselves
the first time Neovim starts. The clipboard works out of the box: Neovim's
installer includes `win32yank`. The PowerShell profile below adds the `vi`/`vim`
aliases and makes git open Neovim for commit messages.

Run these from your own terminal (Windows Terminal or PowerShell), not from a
terminal inside a Microsoft Store app: Windows silently redirects what such apps
create under `AppData` to a private copy that other programs can't see.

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

### Neovim

Leader is Space. Full list with explanations in `nvim/init.lua`.

| Key | Does |
|---|---|
| `Space p` | find file (fzf-lua) |
| `Space /` or `Space -` | search text in the project |
| `Space Space` | open buffers |
| `Space 1`…`Space 0` | jump to buffer 1–10 (number shown in the statusline) |
| `gd`, `grr`, `K` | definition, references, docs (LSP) |
| `Space m` | markdown rendering on/off |
| `äd` / `öd` | next / previous problem (ö ä stand in for `[ ]` on a Finnish keyboard) |

### zsh

Explained in `zsh/zshrc`.

| Key | Does |
|---|---|
| `Ctrl+T` | fuzzy-find files and insert the path at the cursor (Tab picks several) |
| `Ctrl+R` | fuzzy-search command history |
| `Alt+C` | fuzzy-find a subdirectory and `cd` into it |
| `→`, `End` or `Ctrl+E` | accept the grey suggestion |
| `Alt+→` | accept one word of the suggestion |

Alt+C needs Option to act as Meta. On a Finnish layout Option also types `@`,
`|`, `[ ]` and `{ }`, so in iTerm2 set only the Option key you don't type those
with to "Esc+" (Settings → Profiles → Keys). Terminal.app's "Use Option as Meta
key" changes both Option keys and would cost you those characters; there, skip
Alt+C. Alt+→ works either way.
