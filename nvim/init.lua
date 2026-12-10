-- ~/.config/nvim/init.lua
-- Adapted from the old ~/.vimrc (github.com/advelex/dot_files).
-- Settings that Neovim already has on by default were dropped (see :h nvim-defaults).

-- Space as leader: <Leader>p below means "press Space, then p".
-- Must be set before any <Leader> mapping is defined.
vim.g.mapleader = ' '
vim.g.maplocalleader = ' '                  -- same key for filetype-specific maps

-- PLUGINS ---------------------------------------------------------------------
-- Neovim's built-in plugin manager. Missing plugins are downloaded on start
-- (confirm = false: without asking). Update all: :lua vim.pack.update()
-- Remove one: delete its line, then :lua vim.pack.del({ 'name' })

vim.pack.add({
  'https://github.com/tpope/vim-surround',         -- cs"' ds( ysiw] (not built in)
  'https://github.com/tpope/vim-repeat',           -- lets . repeat surround edits
  'https://github.com/cryptomilk/nightcity.nvim',  -- true-colour scheme inspired by inkpot
  'https://github.com/neovim/nvim-lspconfig',      -- ready-made language server settings
  'https://github.com/ibhagwan/fzf-lua',           -- fuzzy finder (needs fzf fd ripgrep, see README)
  'https://github.com/MeanderingProgrammer/render-markdown.nvim',  -- pretty markdown in the buffer
}, { confirm = false })

-- Colour scheme: change the name here to switch, or try one live with
-- :colorscheme <Tab>. Bundled true-colour schemes include default, catppuccin,
-- habamax, retrobox, sorbet, unokai, wildcharm and zaibatsu.
local colorscheme = 'catppuccin'

-- nightcity styles: 'afterlife' (dark navy, closest to inkpot) or 'kabuki' (warm grey)
local has_nightcity, nightcity = pcall(require, 'nightcity')
if has_nightcity then nightcity.setup({ style = 'afterlife' }) end

-- Load it; a typo in the name shows a warning instead of stopping this file
local ok, err = pcall(vim.cmd.colorscheme, colorscheme)
if not ok then vim.notify(err, vim.log.levels.WARN) end

-- OPTIONS ---------------------------------------------------------------------

local opt = vim.opt

opt.number = true                           -- line numbers...
opt.relativenumber = true                   -- ...counted from the cursor (handy for 5j, d3k)
opt.ignorecase = true                       -- case-insensitive search...
opt.smartcase = true                        -- ...unless there are capitals
opt.clipboard = 'unnamedplus'               -- yank/paste use the system clipboard
opt.path:append('**')                       -- :find searches subfolders
opt.listchars = { tab = '▸ ', eol = '¬' }   -- shown with <Leader>i
require('statusline').setup()               -- see lua/statusline.lua
opt.splitright = true                       -- :vsplit opens the new window on the right...
opt.splitbelow = true                       -- ...and :split below
opt.expandtab = true                        -- Tab inserts spaces...
opt.tabstop = 4                             -- ...4 of them
opt.shiftwidth = 4                          -- >> and << indent by 4 too
opt.undofile = true                         -- new: undo history survives closing a file

-- KEYMAPS ---------------------------------------------------------------------

-- map(mode, keys, action): mode 'n' normal, 'i' insert, 'x' visual, 'o' after
-- an operator like d or c. List your mappings any time with :map
local map = vim.keymap.set

-- Your <C-l> below replaces Neovim's "clear search highlight" key, so use <Esc>
map('n', '<Esc>', '<Cmd>nohlsearch<CR>')

-- Ctrl-Backspace deletes the previous word (Ctrl-W does the same everywhere)
map('i', '<C-BS>', '<C-w>')

-- Finnish keyboard: ö ä sit where [ ] are on a US layout, and [ ] { } need
-- Option here. So öd/äd = [d/]d (problems), öq/äq = quickfix, Ö/Ä = { } (paragraphs).
-- Only in normal/visual/operator mode (dÄ works): typing ö ä in text, or after
-- f t r, is unchanged. remap = true lets öd reach Neovim's own [d mapping.
map({ 'n', 'x', 'o' }, 'ö', '[', { remap = true })
map({ 'n', 'x', 'o' }, 'ä', ']', { remap = true })
map({ 'n', 'x', 'o' }, 'Ö', '{')
map({ 'n', 'x', 'o' }, 'Ä', '}')

-- Move between windows
map('n', '<C-h>', '<C-w>h')
map('n', '<C-j>', '<C-w>j')
map('n', '<C-k>', '<C-w>k')
map('n', '<C-l>', '<C-w>l')

-- Buffers (open files). The number in the statusline is what <Leader>1..0 use.
map('n', '<Leader>l', '<Cmd>ls<CR>')        -- list them
map('n', '<Leader>b', '<Cmd>bprevious<CR>') -- previous
map('n', '<Leader>f', '<Cmd>bnext<CR>')     -- next
map('n', '<Leader>g', '<Cmd>edit #<CR>')    -- back to the last one used
for i = 1, 10 do                            -- <Leader>1 = buffer 1 ... <Leader>0 = buffer 10
  map('n', '<Leader>' .. (i % 10), '<Cmd>' .. i .. 'buffer<CR>')
end

-- Toggles
map('n', '<Leader>i', '<Cmd>set list!<CR>')            -- show tabs and line ends
map('n', '<Leader>r', '<Cmd>set relativenumber!<CR>')  -- relative numbers on/off
map('n', '<Leader>c', function()            -- colour column at 80
  vim.opt_local.colorcolumn = vim.wo.colorcolumn == '' and '80' or ''
end)
map('n', '<Leader>t', function()            -- hard wrap at 79
  vim.bo.textwidth = vim.bo.textwidth == 0 and 79 or 0
end)

-- Edit this file
map('n', '<Leader>v', '<Cmd>edit $MYVIMRC<CR>')

-- FUZZY FINDER (fzf-lua) -------------------------------------------------------
-- Type a few letters from anywhere in a name and pick from the list. Inside a
-- picker: <C-j>/<C-k> move, Enter opens, <C-v>/<C-s>/<C-t> open in a vertical
-- split / split / tab, <Tab> marks several, <C-q> sends all results to the
-- quickfix list, <C-o> includes git-ignored files (node_modules), <Esc> closes.
-- :FzfLua <Tab> lists every picker (git, keymaps, marks, quickfix, ...).

-- fzf-lua is only loaded (and set up) the first time a picker opens, so it
-- adds nothing to startup time. fzf() returns it, loading it if needed.
local fzf_ready = false
local function fzf()
  local f = require('fzf-lua')
  if not fzf_ready then
    f.setup({
      fzf_colors = true,                    -- picker colours follow the colour scheme
      -- Ctrl versions of fzf-lua's Alt keys (on a Finnish layout Option types
      -- brackets, so Alt shortcuts are awkward). The leading `true` keeps all
      -- of fzf-lua's default keys and adds these on top.
      keymap = { fzf = { true,
        ['ctrl-q'] = 'select-all+accept',   -- Ctrl-q: every result to the quickfix list
      } },
      actions = { files = { true,           -- (also used by the text search)
        ['ctrl-o'] = { fn = f.actions.toggle_ignore, reuse = true, header = false },  -- Ctrl-o: show git-ignored files
      } },
    })
    fzf_ready = true
  end
  return f
end
-- pick('files') gives a function that opens the files picker; used by the maps below
local function pick(name) return function() fzf()[name]() end end

-- LSP code actions (gra) and other "choose one" lists use the picker too.
-- The first time such a list appears, fzf-lua replaces this function with its own.
-- (The next line tells lua_ls that replacing a built-in function is intended.)
---@diagnostic disable-next-line: duplicate-set-field
vim.ui.select = function(...)
  fzf().register_ui_select()
  return vim.ui.select(...)
end

map('n', '<Leader>p', pick('files'), { desc = 'Find file' })
map('n', '<Leader>/', pick('live_grep'), { desc = 'Search text in project' })
map('n', '<Leader>-', pick('live_grep'), { desc = 'Search text (- is US / spot)' })
map('n', '<Leader>*', pick('grep_cword'), { desc = 'Search word under cursor' })
map('x', '<Leader>*', pick('grep_visual'), { desc = 'Search selection' })
map('n', '<Leader><Space>', pick('buffers'), { desc = 'Open buffers' })
map('n', '<Leader>o', pick('oldfiles'), { desc = 'Recent files' })
map('n', '<Leader>s', pick('lsp_document_symbols'), { desc = 'Symbols in file' })
map('n', '<Leader>S', pick('lsp_live_workspace_symbols'), { desc = 'Symbols in project' })
map('n', '<Leader>h', pick('helptags'), { desc = 'Search help' })
map('n', "<Leader>'", pick('resume'), { desc = 'Reopen last picker' })

-- MARKDOWN (render-markdown.nvim) ---------------------------------------------
-- Shows headings, lists, checkboxes, tables and code blocks formatted right in
-- the buffer. The line under the cursor turns back into raw text for editing,
-- and insert mode shows everything raw. Uses the markdown parsers bundled
-- with Neovim, so nothing else is needed.
-- <Leader>m turns it on/off; :RenderMarkdown <Tab> lists more commands.
--
-- The plugin's default icons need a Nerd Font, which isn't installed, so
-- plain Unicode is used below. After `brew install --cask font-jetbrains-mono-nerd-font`
-- (and choosing it in the terminal), delete the heading/checkbox/code/sign
-- lines to get the fancier defaults.
require('render-markdown').setup({
  heading = { icons = { '# ', '## ', '### ', '#### ', '##### ', '###### ' } },
  checkbox = {
    unchecked = { icon = '☐ ' },
    checked = { icon = '☑ ' },
  },
  code = { language_icon = false },         -- the language name is still shown
  sign = { enabled = false },               -- no heading/code icons in the sign column
  latex = { enabled = false },              -- would need: pip install pylatexenc
  html = { enabled = false },               -- (comments/tags) would need the html parser
  yaml = { enabled = false },               -- (front matter) would need the yaml parser
})
map('n', '<Leader>m', '<Cmd>RenderMarkdown toggle<CR>', { desc = 'Markdown rendering on/off' })

-- AUTOCOMMANDS ----------------------------------------------------------------

-- Autocommands run code on events (opening a file, saving, ...). They all go
-- into one group that is cleared first, so re-running this file (:source %)
-- doesn't add duplicates. autocmd(event, opts) below is shorthand for that.
local group = vim.api.nvim_create_augroup('config', { clear = true })
local function autocmd(event, opts)
  opts.group = group
  vim.api.nvim_create_autocmd(event, opts)
end

-- Relative numbers only in the focused window and outside insert mode
autocmd({ 'BufEnter', 'FocusGained', 'InsertLeave' }, {
  callback = function()
    if vim.wo.number then vim.wo.relativenumber = true end
  end,
})
autocmd({ 'BufLeave', 'FocusLost', 'InsertEnter' }, {
  callback = function() vim.wo.relativenumber = false end,
})

-- Undo files are named after the file's full path; skip them when that name
-- would be too long for macOS (paths over ~250 characters)
autocmd('BufWritePre', {
  callback = function(ev)
    local undo = vim.fn.undofile(vim.api.nvim_buf_get_name(ev.buf))
    if #vim.fn.fnamemodify(undo, ':t') > 255 then vim.bo[ev.buf].undofile = false end
  end,
})

-- 2-space indent for web files
vim.g.html_indent_inctags = 'html,body,head,tbody'  -- also indent inside these tags
autocmd('FileType', {
  pattern = { 'html', 'htmldjango', 'javascript' },
  callback = function()
    vim.opt_local.tabstop = 2
    vim.opt_local.shiftwidth = 2
  end,
})

-- *.asm files are NASM
vim.filetype.add({ extension = { asm = 'nasm' } })

-- LSP (language servers) -------------------------------------------------------
-- Servers are installed with Homebrew (on Windows: winget and npm, see README);
-- nvim-lspconfig supplies their settings.
-- To add one: install it, then add its name to the list below.
-- All names: https://github.com/neovim/nvim-lspconfig/blob/master/doc/configs.md
--
-- Keys (Neovim defaults, active when a server is running):
--   K hover docs   gd definition   grr references   grn rename   gra code action
--   gri implementation   gO symbols   ]d [d (äd öd) next/prev problem   <C-w>d show problem
--   <C-s> (insert) signature help   gq format   <C-Space> (insert) complete

-- pyright: use the project's .venv (uv, poetry) when there is one
vim.lsp.config('pyright', {
  on_init = function(client)
    -- a Windows venv keeps python.exe in Scripts\ instead of bin/
    local venv_python = vim.fn.has('win32') == 1 and '/.venv/Scripts/python.exe' or '/.venv/bin/python'
    local python = client.root_dir and client.root_dir .. venv_python
    if python and vim.uv.fs_stat(python) then
      client.settings.python = vim.tbl_extend('force', client.settings.python or {}, { pythonPath = python })
      client:notify('workspace/didChangeConfiguration', { settings = client.settings })
    end
  end,
})

-- yamlls: lspconfig also lists filetypes Neovim never sets (yaml.gitlab, ...),
-- which :checkhealth warns about; compose/CI files are plain 'yaml' anyway
vim.lsp.config('yamlls', { filetypes = { 'yaml' } })

-- Servers to start; each starts by itself when you open a file it handles
vim.lsp.enable({
  'tsc',           -- TypeScript / JavaScript    brew: typescript (7+, native)
  'pyright',       -- Python types                brew: pyright
  'ruff',          -- Python lint + format        brew: ruff
  'lua_ls',        -- Lua, incl. this config      brew: lua-language-server
  'jsonls',        -- JSON                        brew: vscode-langservers-extracted
  'yamlls',        -- YAML                        brew: yaml-language-server
  'terraformls',   -- Terraform                   brew: terraform-ls
})

-- Runs each time a server connects to a file
autocmd('LspAttach', {
  callback = function(ev)
    local client = assert(vim.lsp.get_client_by_id(ev.data.client_id))
    if client.name == 'ruff' then
      client.server_capabilities.hoverProvider = false  -- leave hover to pyright
    end
    if client:supports_method('textDocument/completion') then
      -- pops up after "." and similar; <C-Space> opens it anywhere
      vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
    end
    map('n', 'gd', vim.lsp.buf.definition, { buffer = ev.buf, desc = 'Go to definition' })
  end,
})

-- Completion menu: <C-Space> opens it, <C-n>/<C-p> move, <C-y> accepts (also adds imports)
map('i', '<C-Space>', function() vim.lsp.completion.get() end)
opt.completeopt = { 'menuone', 'noselect', 'popup', 'fuzzy' }  -- docs beside the menu, fuzzy matching

-- How problems (diagnostics) are shown

vim.diagnostic.config({
  virtual_text = { current_line = true },  -- message at the end of the cursor's line
  severity_sort = true,                    -- errors before warnings
  float = { source = true },               -- <C-w>d also says which server reported it
})
opt.signcolumn = 'yes'                     -- room for problem markers; text doesn't shift
opt.winborder = 'rounded'                  -- borders on hover and problem popups

-- COMMANDS --------------------------------------------------------------------

-- Build a 'tags' file for the project (needs: brew install universal-ctags,
-- on Windows: winget install UniversalCtags.Ctags)
vim.api.nvim_create_user_command('MakeTags', '!ctags -R .', {})
