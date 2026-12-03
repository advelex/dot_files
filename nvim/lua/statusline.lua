-- ~/.config/nvim/lua/statusline.lua — a small, dependency-free statusline
--
--    NORMAL  3 lua/statusline.lua ●         ◐  E:1 W:2  main  lua  42:7 63%
--
--   NORMAL ....... mode, coloured from the active colour scheme
--   3 ............ buffer number (what <Leader>1..0 jump to)
--   path ......... relative to the working directory; folder names are
--                  shortened (l/statusline.lua) when the window is narrow
--   ● / RO ....... unsaved changes / read-only
--   ◐ + text ..... Neovim is busy / LSP progress (e.g. indexing)
--   E:1 W:2 ...... diagnostics, only when there are some
--   main ......... git branch, read from .git/HEAD (no git process)
--   lua .......... filetype; encoding and line endings only when they are
--                  not utf-8 / unix (dos on Windows)
--   42:7 63% ..... line:column, position in the file
--
-- Windows that don't have focus get a dimmed line with just number and path.

local M = {}
local api, fn = vim.api, vim.fn

local modes = {
  n = { 'NORMAL', 'Normal' },
  v = { 'VISUAL', 'Visual' },  V = { 'V-LINE', 'Visual' },  ['\22'] = { 'V-BLOCK', 'Visual' },
  s = { 'SELECT', 'Visual' },  S = { 'S-LINE', 'Visual' },  ['\19'] = { 'S-BLOCK', 'Visual' },
  i = { 'INSERT', 'Insert' },
  R = { 'REPLACE', 'Replace' },
  c = { 'COMMAND', 'Command' }, r = { 'PROMPT', 'Command' }, ['!'] = { 'SHELL', 'Command' },
  t = { 'TERMINAL', 'Terminal' },
}

-- COLOURS ----------------------------------------------------------------------

local function attr(name, key)
  local hl = api.nvim_get_hl(0, { name = name, link = false })
  if hl.reverse then key = key == 'fg' and 'bg' or 'fg' end
  return hl[key]
end

-- First foreground colour found among the given groups
local function fg(...)
  for _, name in ipairs({ ... }) do
    local c = attr(name, 'fg')
    if c then return c end
  end
end

local function distance(a, b)
  local function rgb(c) return { bit.rshift(c, 16), bit.band(bit.rshift(c, 8), 255), bit.band(c, 255) } end
  local x, y = rgb(a), rgb(b)
  return math.sqrt((x[1] - y[1]) ^ 2 + (x[2] - y[2]) ^ 2 + (x[3] - y[3]) ^ 2)
end

-- Mode colours: for each mode, the first candidate group whose colour differs
-- clearly from the text and from the modes already picked, so modes get
-- different colours as far as the scheme's palette allows.
local mode_candidates = {
  { 'Normal',   { 'Function', 'Identifier', 'Directory' } },
  { 'Insert',   { 'String', 'DiagnosticOk', 'DiagnosticHint' } },
  { 'Visual',   { 'Keyword', 'Statement', 'Number' } },
  { 'Replace',  { 'DiagnosticError', 'Constant', 'Number' } },
  { 'Command',  { 'Type', 'DiagnosticWarn', 'Constant' } },
  { 'Terminal', { 'Special', 'Identifier', 'DiagnosticInfo' } },
}
local fallback = { 'DiagnosticWarn', 'DiagnosticInfo', 'DiagnosticHint', 'DiagnosticError',
                   'Title', 'Todo', 'PreProc', 'WarningMsg', 'MoreMsg', 'Removed', 'Changed', 'Added' }

-- Neovim's own fallback diagnostic colours (Red, Orange, LightBlue, LightGrey,
-- LightGreen), shown when a scheme ported from Vim doesn't style diagnostics.
-- They clash with most palettes, so they're never used for the mode block.
local unthemed = { [0xff0000] = true, [0xffa500] = true, [0xadd8e6] = true,
                   [0xd3d3d3] = true, [0x90ee90] = true }

-- Derive the statusline colours from the current colour scheme
function M.set_colors()
  local base = attr('StatusLine', 'bg') or attr('Normal', 'bg')
  local text = fg('StatusLine', 'Normal')
  local ink = attr('Normal', 'bg') or base   -- text colour on the mode block

  local used = { text }
  local function distinct(c)
    if not c or unthemed[c] then return false end
    for _, u in ipairs(used) do
      if u and distance(c, u) < 60 then return false end
    end
    return true
  end
  for _, entry in ipairs(mode_candidates) do
    local mode, groups = entry[1], entry[2]
    local color
    for _, list in ipairs({ groups, fallback }) do
      for _, name in ipairs(list) do
        local c = fg(name)
        if distinct(c) then color = c; break end
      end
      if color then break end
    end
    color = color or fg(groups[1]) or text
    used[#used + 1] = color
    api.nvim_set_hl(0, 'StlMode' .. mode, { fg = ink, bg = color, bold = true })
  end

  local function group(name, color, bold)
    api.nvim_set_hl(0, name, { fg = color, bg = base, bold = bold })
  end
  group('StlText', text, true)
  group('StlMuted', fg('Comment'))
  group('StlModified', fg('DiagnosticWarn', 'WarningMsg'), true)
  group('StlError', fg('DiagnosticError', 'ErrorMsg'))
  group('StlWarn', fg('DiagnosticWarn', 'WarningMsg'))
  group('StlInfo', fg('DiagnosticInfo', 'Directory'))
  group('StlHint', fg('DiagnosticHint', 'Comment'))
end

-- GIT BRANCH (cached per buffer, refreshed by autocommands) --------------------

local function read_line(path)
  local f = io.open(path, 'r')
  if not f then return nil end
  local line = f:read('*l')
  f:close()
  return line
end

function M.update_branch(buf)
  if not api.nvim_buf_is_valid(buf) then return end
  local branch = ''
  local root = vim.fs.root(buf, '.git')
  if root then
    local gitdir = root .. '/.git'
    if fn.isdirectory(gitdir) == 0 then        -- worktree/submodule: .git is a file
      gitdir = (read_line(gitdir) or ''):match('^gitdir: (.+)') or gitdir
      local absolute = gitdir:sub(1, 1) == '/' or gitdir:match('^%a:[/\\]')  -- C:/... on Windows
      if not absolute then gitdir = root .. '/' .. gitdir end
    end
    local head = read_line(gitdir .. '/HEAD') or ''
    branch = head:match('^ref: refs/heads/(.+)') or head:sub(1, 7)
  end
  vim.b[buf].stl_branch = branch
end

-- RENDERING --------------------------------------------------------------------

local function esc(s) return (s:gsub('%%', '%%%%')) end

-- Splits a path after its last separator; Windows paths use \ as well as /
local split_path = fn.has('win32') == 1 and '^(.*[/\\])([^/\\]*)$' or '^(.*/)([^/]*)$'

-- Line endings worth showing are the ones that aren't this system's usual kind
local default_fileformat = fn.has('win32') == 1 and 'dos' or 'unix'

-- Returns the folder part and the file part of the buffer's display name
local function name_parts(buf, win)
  local name = api.nvim_buf_get_name(buf)
  local bt = vim.bo[buf].buftype
  if bt == 'terminal' then return '', 'terminal' end
  if bt == 'help' then return 'help: ', fn.fnamemodify(name, ':t:r') end
  if bt == 'quickfix' then
    return '', fn.getwininfo(win)[1].loclist == 1 and 'location list' or 'quickfix'
  end
  if name == '' then return '', '[No Name]' end
  local path = fn.fnamemodify(name, ':~:.')
  if #path > api.nvim_win_get_width(win) * 0.4 then path = fn.pathshorten(path) end
  local dir, file = path:match(split_path)
  return esc(dir or ''), esc(file or path)
end

-- vim.diagnostic.severity ERROR..HINT are 1..4; numbers used so that the
-- diagnostic module isn't loaded at startup just for the statusline
local severities = {
  { 1, 'E', 'StlError' }, { 2, 'W', 'StlWarn' }, { 3, 'I', 'StlInfo' }, { 4, 'H', 'StlHint' },
}

function M.render()
  local win = vim.g.statusline_winid
  local buf = api.nvim_win_get_buf(win)
  local bo = vim.bo[buf]
  local dir, file = name_parts(buf, win)
  local modified = bo.modified and ' ●' or ''
  local readonly = (bo.readonly or not bo.modifiable) and bo.buftype == '' and ' RO' or ''

  if win ~= api.nvim_get_current_win() then
    return ('%%#StatusLineNC# %d %%<%s%s%s%s'):format(buf, dir, file, modified, readonly)
  end

  local mode = modes[api.nvim_get_mode().mode:sub(1, 1)] or modes.n
  local left = ('%%#StlMode%s# %s %%#StlMuted# %d %%<%s%%#StlText#%s%%#StlModified#%s%%#StlMuted#%s')
    :format(mode[2], mode[1], buf, dir, file, modified, readonly)

  -- narrow windows keep the essentials so the file name stays visible
  local wide = api.nvim_win_get_width(win) >= 70

  local right = {}
  if vim.o.busy > 0 then right[#right + 1] = '◐' end
  local progress = wide and package.loaded['vim.ui'] and vim.ui.progress_status() or ''
  if progress ~= '' then right[#right + 1] = esc(progress) end

  if package.loaded['vim.diagnostic'] then
    local counts, diag = vim.diagnostic.count(buf), {}
    for _, s in ipairs(severities) do
      if counts[s[1]] then diag[#diag + 1] = ('%%#%s#%s:%d'):format(s[3], s[2], counts[s[1]]) end
    end
    if #diag > 0 then right[#right + 1] = table.concat(diag, ' ') .. '%#StlMuted#' end
  end

  if wide then
    local branch = vim.b[buf].stl_branch or ''
    if branch ~= '' then right[#right + 1] = esc(branch) end
    if bo.filetype ~= '' then right[#right + 1] = bo.filetype end
    if bo.fileencoding ~= '' and bo.fileencoding ~= 'utf-8' then right[#right + 1] = bo.fileencoding end
    if bo.fileformat ~= default_fileformat then right[#right + 1] = bo.fileformat end
  end
  right[#right + 1] = '%#StlText#%l:%c %#StlMuted#%P'

  return left .. '%=' .. table.concat(right, '  ') .. ' '
end

-- SETUP ------------------------------------------------------------------------

function M.setup()
  vim.o.showmode = false                       -- the mode is in the statusline now
  M.set_colors()

  local group = api.nvim_create_augroup('statusline', { clear = true })
  api.nvim_create_autocmd('ColorScheme', { group = group, callback = M.set_colors })
  api.nvim_create_autocmd({ 'BufEnter', 'FocusGained', 'DirChanged', 'ShellCmdPost', 'TermLeave' }, {
    group = group,
    callback = function(ev) M.update_branch(ev.buf) end,
  })
  api.nvim_create_autocmd({ 'ModeChanged', 'DiagnosticChanged', 'LspProgress', 'Progress' }, {
    group = group,
    callback = function() vim.cmd.redrawstatus() end,
  })

  vim.o.statusline = "%!v:lua.require'statusline'.render()"
end

return M
