# =============================================================================
#  PowerShell profile: a minimal, fast prompt
#
#  Modelled on the zsh prompt in github.com/advelex/dot_files (zsh/prompt.zsh).
#  No oh-my-posh and no Nerd Font: plain Unicode symbols only.
#
#    ~\code\project main* ⇡1⇣2 rebase (venv) ✦1 12s ✘1
#    >
#
#    path        bold blue; deep paths are shortened to ~\…\a\b\c
#    user@host   only over SSH or in an elevated (admin) shell, admin in red
#    main*       git branch: green = clean, yellow + * = uncommitted changes,
#                grey = git took too long to answer (huge repo)
#    ⇡1⇣2        commits ahead of / behind the upstream branch
#    rebase      rebase / merge / cherry-pick / revert / bisect in progress
#    (venv)      active Python virtualenv
#    ✦1          running background jobs (Start-Job)
#    12s         how long the last command took, if at least $PromptMinDuration
#    ✘1          the last command failed (number = exit code of a program)
#    >           orange, red after a failure
#
#  The code writes the symbols as [char] codes, so it still works if an editor
#  saves this file without its UTF-8 BOM (Windows PowerShell 5.1 needs the BOM).
# =============================================================================

# ---- Settings ---------------------------------------------------------------
$PromptMinDuration  = 3     # seconds: show a command's duration when it took at least this long
$PromptGitTimeoutMs = 500   # stop waiting for `git status` after this many ms (branch shows grey)

# ---- Prompt internals -------------------------------------------------------
$env:VIRTUAL_ENV_DISABLE_PROMPT = 1   # the prompt shows the venv itself

$global:_p = @{
    first  = $true
    lastId = -1
    jobs   = $false                 # start checking for background jobs (see prompt)
    up     = [string][char]0x21E1   # upwards dashed arrow
    down   = [string][char]0x21E3   # downwards dashed arrow
    star   = [string][char]0x2726   # four-pointed star
    cross  = [string][char]0x2718   # heavy ballot x
    dots   = [string][char]0x2026   # ellipsis
    # 256-colour palette, same numbers as the zsh version
    color  = @{ path = 12; clean = 2; dirty = 3; ahead = 6; action = 5; venv = 242
                jobs = 141; time = 242; host = 242; ok = 208; err = 196 }
    userHost = ''
}

# user@host only over SSH or when elevated
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin -or $env:SSH_CONNECTION) {
    $n = if ($isAdmin) { $global:_p.color.err } else { $global:_p.color.host }
    $global:_p.userHost = "$([char]27)[38;5;${n}m$($env:USERNAME.ToLower())@$($env:COMPUTERNAME.ToLower())$([char]27)[0m "
}
Remove-Variable isAdmin, n -ErrorAction SilentlyContinue

function _p_fg([int]$n) { "$([char]27)[38;5;${n}m" }

# Current directory with ~ for home; paths 6+ levels deep become ~\…\a\b\c
function _p_path {
    $loc = $ExecutionContext.SessionState.Path.CurrentLocation
    if ($loc.Provider.Name -ne 'FileSystem') { return $loc.Path }
    $p = $loc.ProviderPath
    if ($p.Length -gt 3) { $p = $p.TrimEnd('\') }
    if ($p -eq $HOME) { return '~' }
    if ($p.StartsWith("$HOME\", [StringComparison]::OrdinalIgnoreCase)) { $p = '~' + $p.Substring($HOME.Length) }
    $parts = $p.Split('\')
    if ($parts.Count -ge 6) { $p = (@($parts[0], $global:_p.dots) + $parts[-3..-1]) -join '\' }
    $p
}

# Git info. Branch and in-progress action come straight from the .git folder
# (no process, instant). Dirty / ahead / behind need `git status`, which gets
# at most $PromptGitTimeoutMs so a huge repo never makes the prompt hang.
function _p_git {
    $loc = $ExecutionContext.SessionState.Path.CurrentLocation
    if ($loc.Provider.Name -ne 'FileSystem') { return $null }
    $work = $loc.ProviderPath

    # find .git (a folder, or a file pointing elsewhere for worktrees/submodules)
    $gitDir = $null
    $d = [IO.DirectoryInfo]$work
    while ($d) {
        $g = [IO.Path]::Combine($d.FullName, '.git')
        if ([IO.Directory]::Exists($g)) { $gitDir = $g; break }
        if ([IO.File]::Exists($g)) {
            $line = [IO.File]::ReadAllText($g).Trim()
            if ($line -match '^gitdir:\s*(.+)$') {
                $gitDir = $Matches[1]
                if (-not [IO.Path]::IsPathRooted($gitDir)) { $gitDir = [IO.Path]::Combine($d.FullName, $gitDir) }
            }
            break
        }
        $d = $d.Parent
    }
    if (-not $gitDir) { return $null }

    $info = @{ branch = ''; action = ''; dirty = $false; ahead = 0; behind = 0; known = $false }

    try { $head = [IO.File]::ReadAllText([IO.Path]::Combine($gitDir, 'HEAD')).Trim() } catch { return $null }
    if ($head.StartsWith('ref: ')) { $info.branch = $head.Substring(5) -replace '^refs/heads/', '' }
    else { $info.branch = $head.Substring(0, [Math]::Min(7, $head.Length)) }   # detached: short SHA

    foreach ($r in 'rebase-merge', 'rebase-apply') {
        $rd = [IO.Path]::Combine($gitDir, $r)
        if ([IO.Directory]::Exists($rd)) {
            $info.action = 'rebase'
            $hn = [IO.Path]::Combine($rd, 'head-name')
            if ([IO.File]::Exists($hn)) { $info.branch = [IO.File]::ReadAllText($hn).Trim() -replace '^refs/heads/', '' }
            break
        }
    }
    if (-not $info.action) {
        foreach ($pair in @(@('MERGE_HEAD', 'merge'), @('CHERRY_PICK_HEAD', 'cherry-pick'),
                            @('REVERT_HEAD', 'revert'), @('BISECT_LOG', 'bisect'))) {
            if ([IO.File]::Exists([IO.Path]::Combine($gitDir, $pair[0]))) { $info.action = $pair[1]; break }
        }
    }

    # dirty / ahead / behind
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'git'
    $psi.Arguments = '--no-optional-locks status --porcelain=v2 --branch --ignore-submodules=dirty'
    $psi.WorkingDirectory = $work
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $proc = $null
    try {
        $proc = [Diagnostics.Process]::Start($psi)
        $stdout = $proc.StandardOutput.ReadToEndAsync()
        $null = $proc.StandardError.ReadToEndAsync()
        if ($proc.WaitForExit($global:PromptGitTimeoutMs) -and $proc.ExitCode -eq 0 -and $stdout.Wait(200)) {
            $info.known = $true
            foreach ($l in $stdout.Result.Split("`n")) {
                if ($l.StartsWith('# branch.ab ')) {
                    if ($l -match '\+(\d+) -(\d+)') { $info.ahead = [int]$Matches[1]; $info.behind = [int]$Matches[2] }
                }
                elseif ($l.Length -gt 0 -and $l[0] -ne '#') { $info.dirty = $true; break }
            }
        }
        elseif (-not $proc.HasExited) { try { $proc.Kill() } catch { } }
    }
    catch { }   # git not installed, or not runnable here
    finally { if ($proc) { $proc.Dispose() } }

    $info
}

function prompt {
    $ok   = $?                    # must be the first line: did the last command succeed?
    $code = $global:LASTEXITCODE
    $e = [char]27; $r = "$e[0m"; $c = $global:_p.color

    # did a new command run since the last prompt? (an empty Enter doesn't count)
    $ran = $false; $secs = 0
    $h = Get-History -Count 1
    if ($h -and $h.Id -ne $global:_p.lastId) {
        $ran = $true
        $global:_p.lastId = $h.Id
        $secs = ($h.EndExecutionTime - $h.StartExecutionTime).TotalSeconds
    }
    $failed = $ran -and -not $ok

    $out = ''
    # blank line between commands, but not before the first prompt or right after `cls`
    if (-not $global:_p.first) {
        $y = 1; try { $y = $Host.UI.RawUI.CursorPosition.Y } catch { }
        if ($y -gt 0) { $out += "`n" }
    }
    $global:_p.first = $false

    # line 1
    $out += $global:_p.userHost
    $out += "$e[1m$(_p_fg $c.path)$(_p_path)$r"

    $g = _p_git
    if ($g) {
        $col = if (-not $g.known) { $c.time } elseif ($g.dirty) { $c.dirty } else { $c.clean }
        $out += " $(_p_fg $col)$($g.branch)$(if ($g.dirty) { '*' })$r"
        if ($g.ahead -or $g.behind) {
            $ab = ''
            if ($g.ahead)  { $ab += "$($global:_p.up)$($g.ahead)" }
            if ($g.behind) { $ab += "$($global:_p.down)$($g.behind)" }
            $out += " $(_p_fg $c.ahead)$ab$r"
        }
        if ($g.action) { $out += " $(_p_fg $c.action)$($g.action)$r" }
    }

    if ($env:VIRTUAL_ENV) {
        $v = Split-Path $env:VIRTUAL_ENV -Leaf
        if ($v -eq '.venv' -or $v -eq 'venv') { $v = Split-Path (Split-Path $env:VIRTUAL_ENV -Parent) -Leaf }
        $out += " $(_p_fg $c.venv)($v)$r"
    }

    # The first Get-Job in a session costs ~350 ms in PowerShell 5.1, so only start
    # asking once a command mentioning "job" has run (Start-Job, -AsJob, ...).
    if ($ran -and -not $global:_p.jobs -and $h.CommandLine -match 'job') { $global:_p.jobs = $true }
    if ($global:_p.jobs) {
        $jobs = @(Get-Job -State Running -ErrorAction SilentlyContinue).Count
        if ($jobs) { $out += " $(_p_fg $c.jobs)$($global:_p.star)$jobs$r" }
    }

    if ($ran -and $secs -ge $global:PromptMinDuration) {
        $s = [int][Math]::Floor($secs)
        $t = if ($s -ge 3600) { '{0}h {1}m' -f [int][Math]::Floor($s / 3600), [int][Math]::Floor(($s % 3600) / 60) }
             elseif ($s -ge 60) { '{0}m {1}s' -f [int][Math]::Floor($s / 60), ($s % 60) }
             else { "${s}s" }
        $out += " $(_p_fg $c.time)$t$r"
    }

    if ($failed) {
        $n = if ($code) { "$code" } else { '' }   # number only for programs (exe) that failed
        $out += " $(_p_fg $c.err)$($global:_p.cross)$n$r"
    }

    # line 2
    $sym = if ($failed) { $c.err } else { $c.ok }
    $out += "`n$(_p_fg $sym)>$r "
    $out
}

# Continuation prompt for multi-line input, in grey like the zsh PROMPT2
if (Get-Module PSReadLine) {
    try { Set-PSReadLineOption -Colors @{ ContinuationPrompt = "$([char]27)[38;5;242m" } } catch { }
}

# ---- Chocolatey: `refreshenv` and `choco` tab completion, loaded on first use --
# Importing chocolateyProfile.psm1 at startup added about a second to every new terminal.
$ChocolateyProfile = "$env:ChocolateyInstall\helpers\chocolateyProfile.psm1"
if ($env:ChocolateyInstall -and [IO.File]::Exists($ChocolateyProfile)) {
    function _p_choco_load {
        if (-not (Get-Module chocolateyProfile)) { Import-Module $global:ChocolateyProfile -Global }
    }
    function refreshenv { _p_choco_load; Update-SessionEnvironment }
    Register-ArgumentCompleter -Native -CommandName choco, choco.exe -ScriptBlock {
        param($wordToComplete, $commandAst, $cursorPosition)
        _p_choco_load   # replaces this completer with Chocolatey's own, then asks it
        $col  = $cursorPosition - $commandAst.Extent.StartOffset
        $text = $commandAst.Extent.Text.PadRight($col)
        (TabExpansion2 -inputScript $text -cursorColumn $col).CompletionMatches
    }
}

# ---- Neovim everywhere: vi/vim open nvim, and programs that open an editor use it
# (git reads EDITOR too, so commit messages open in Neovim from this shell)
$env:EDITOR = 'nvim'
$env:VISUAL = 'nvim'
Set-Alias vi nvim
Set-Alias vim nvim
function vimdiff { nvim -d @args }

# ---- Your own functions -----------------------------------------------------
function lsd {
    param([string]$Path = ".")
    Get-ChildItem -Path $Path -Directory | Sort-Object LastWriteTime -Descending
}
