# worktree-add
# Create or reuse a sibling git worktree for one branch across named projects.
# Prints KEY=VALUE blocks. Exit 0 when every project is exists/attached/created.
# Invoked only by the worktree-add skill. Do not prompt.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string] $Branch,

    [Parameter(Mandatory = $true)]
    [string[]] $Project,

    [string] $Root = "E:\work"
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Continue"
$env:GIT_TERMINAL_PROMPT = "0"
$env:GCM_INTERACTIVE = "Never"
$env:GIT_MERGE_AUTOEDIT = "no"

$script:AnyFailed = $false

function Strip-Quotes {
    param([string] $Value)
    if ([string]::IsNullOrWhiteSpace($Value)) {
        return ""
    }
    $text = $Value.Trim()
    if ($text.Length -ge 2) {
        $quote = $text[0]
        if (($quote -eq '"' -or $quote -eq "'") -and $text[$text.Length - 1] -eq $quote) {
            return $text.Substring(1, $text.Length - 2).Trim()
        }
    }
    return $text
}

function Normalize-FullPath {
    param([string] $Path)
    $full = [System.IO.Path]::GetFullPath($Path)
    return $full.TrimEnd('\', '/')
}

function Join-OneLine {
    param([string] $Text)
    if ([string]::IsNullOrWhiteSpace($Text)) {
        return ""
    }
    $flat = $Text -replace "`r", " " -replace "`n", " "
    $flat = $flat -replace "\s+", " "
    return $flat.Trim()
}

function Write-Block {
    param([hashtable] $Fields)
    $keys = @(
        "RESULT", "PROJECT", "REPO", "BRANCH", "PATH",
        "HEAD", "BASE", "BASE_HEAD", "MASTER_UPDATE", "DETAIL"
    )
    foreach ($key in $keys) {
        $value = ""
        if ($Fields.ContainsKey($key) -and $null -ne $Fields[$key]) {
            $value = Join-OneLine ([string]$Fields[$key])
        }
        Write-Output ("{0}={1}" -f $key, $value)
    }
    Write-Output ""
}

function Write-Failed {
    param(
        [string] $ProjectName,
        [string] $Detail,
        [string] $Repo = "",
        [string] $BranchName = ""
    )
    $script:AnyFailed = $true
    Write-Block @{
        RESULT        = "failed"
        PROJECT       = $ProjectName
        REPO          = $Repo
        BRANCH        = $BranchName
        PATH          = ""
        HEAD          = ""
        BASE          = ""
        BASE_HEAD     = ""
        MASTER_UPDATE = "n/a"
        DETAIL        = $Detail
    }
}

function Invoke-Git {
    param(
        [string] $Repo,
        [string[]] $GitArgs
    )
    $raw = @(& git -C $Repo @GitArgs 2>&1)
    $code = $LASTEXITCODE
    $parts = New-Object System.Collections.Generic.List[string]
    foreach ($item in $raw) {
        if ($null -eq $item) {
            continue
        }
        $piece = $item.ToString()
        if (-not [string]::IsNullOrWhiteSpace($piece)) {
            $parts.Add($piece)
        }
    }
    $text = ""
    if ($parts.Count -gt 0) {
        $text = ($parts -join "`n").Trim()
    }
    return [pscustomobject]@{
        Code = $code
        Text = $text
    }
}

function Expand-ProjectNames {
    param([string[]] $Names)
    $list = New-Object System.Collections.Generic.List[string]
    foreach ($name in $Names) {
        if ([string]::IsNullOrWhiteSpace($name)) {
            continue
        }
        $chunks = $name -split '[，,、]+'
        foreach ($chunk in $chunks) {
            $bits = $chunk -split '\s+'
            foreach ($bit in $bits) {
                $clean = Strip-Quotes $bit
                if (-not [string]::IsNullOrWhiteSpace($clean)) {
                    $list.Add($clean)
                }
            }
        }
    }
    $unique = New-Object System.Collections.Generic.List[string]
    $seen = @{}
    foreach ($item in $list) {
        $key = $item.ToLowerInvariant()
        if (-not $seen.ContainsKey($key)) {
            $seen[$key] = $true
            $unique.Add($item)
        }
    }
    return ,$unique
}

function Get-Worktrees {
    param([string] $Repo)
    $listed = Invoke-Git $Repo @("worktree", "list", "--porcelain")
    if ($listed.Code -ne 0) {
        throw ("git worktree list failed: " + (Join-OneLine $listed.Text))
    }
    $items = New-Object System.Collections.Generic.List[object]
    $current = $null
    $rawLines = @()
    if (-not [string]::IsNullOrWhiteSpace($listed.Text)) {
        $rawLines = $listed.Text -split "`n"
    }
    foreach ($raw in $rawLines) {
        $line = $raw.TrimEnd("`r")
        if ($line -like "worktree *") {
            if ($null -ne $current) {
                $items.Add($current)
            }
            $worktreePath = $line.Substring(9).Trim()
            if ($worktreePath.StartsWith('"') -and $worktreePath.EndsWith('"') -and $worktreePath.Length -ge 2) {
                $worktreePath = $worktreePath.Substring(1, $worktreePath.Length - 2)
            }
            $current = [pscustomobject]@{
                Path   = $worktreePath
                Branch = ""
                Head   = ""
            }
        }
        elseif ($null -ne $current -and $line -like "HEAD *") {
            $current.Head = $line.Substring(5).Trim()
        }
        elseif ($null -ne $current -and $line -like "branch *") {
            $current.Branch = $line.Substring(7).Trim()
        }
        elseif ($null -ne $current -and $line -eq "detached") {
            $current.Branch = ""
        }
    }
    if ($null -ne $current) {
        $items.Add($current)
    }
    return $items
}

function Get-CommonGitDir {
    param([string] $Repo)
    $top = Invoke-Git $Repo @("rev-parse", "--show-toplevel")
    if ($top.Code -ne 0 -or [string]::IsNullOrWhiteSpace($top.Text)) {
        return ""
    }
    $common = Invoke-Git $Repo @("rev-parse", "--git-common-dir")
    if ($common.Code -ne 0 -or [string]::IsNullOrWhiteSpace($common.Text)) {
        return ""
    }
    $commonPath = $common.Text.Trim()
    if (-not [System.IO.Path]::IsPathRooted($commonPath)) {
        $commonPath = Join-Path (Normalize-FullPath $top.Text) $commonPath
    }
    return (Normalize-FullPath $commonPath)
}

function Resolve-Repo {
    param(
        [string] $RootPath,
        [string] $Name
    )
    $looked = @(
        (Join-Path $RootPath $Name),
        (Join-Path (Join-Path $RootPath "end") $Name)
    )
    $found = New-Object System.Collections.Generic.List[string]
    foreach ($candidate in $looked) {
        if (-not (Test-Path -LiteralPath $candidate -PathType Container)) {
            continue
        }
        $inside = Invoke-Git $candidate @("rev-parse", "--is-inside-work-tree")
        if ($inside.Code -eq 0 -and $inside.Text.Trim() -eq "true") {
            $found.Add((Normalize-FullPath $candidate))
        }
    }
    if ($found.Count -eq 0) {
        return [pscustomobject]@{
            Error = ("not a git repo. looked at " + ($looked -join " | "))
            Path  = ""
        }
    }

    $byCommon = @{}
    foreach ($path in $found) {
        $common = Get-CommonGitDir $path
        if ([string]::IsNullOrWhiteSpace($common)) {
            return [pscustomobject]@{
                Error = ("cannot resolve git dir: " + $path)
                Path  = ""
            }
        }
        if (-not $byCommon.ContainsKey($common)) {
            $byCommon[$common] = $path
        }
    }
    if ($byCommon.Count -gt 1) {
        $choices = @($byCommon.Values)
        return [pscustomobject]@{
            Error = ("more than one repo matches. " + ($choices -join " | "))
            Path  = ""
        }
    }
    return [pscustomobject]@{
        Error = ""
        Path  = @($byCommon.Values)[0]
    }
}

function Get-ShortHead {
    param([string] $Repo)
    $short = Invoke-Git $Repo @("rev-parse", "--short", "HEAD")
    if ($short.Code -eq 0) {
        return $short.Text.Trim()
    }
    return ""
}

function Test-LocalBranch {
    param(
        [string] $Repo,
        [string] $BranchName
    )
    $ref = "refs/heads/$BranchName"
    $check = Invoke-Git $Repo @("show-ref", "--verify", "--quiet", $ref)
    return ($check.Code -eq 0)
}

function Get-DestPath {
    param(
        [string] $Main,
        [string] $BranchName
    )
    $mainFull = Normalize-FullPath $Main
    $repoName = Split-Path -Path $mainFull -Leaf
    $parent = Split-Path -Path $mainFull -Parent
    if ([string]::IsNullOrWhiteSpace($parent) -or -not (Test-Path -LiteralPath $parent -PathType Container)) {
        return ""
    }
    $slug = $BranchName -replace '[\\/]', '-'
    $stamp = Get-Date -Format "MMdd-HHmm"
    $dest = Join-Path $parent ("{0}-{1}-{2}" -f $repoName, $slug, $stamp)
    if (Test-Path -LiteralPath $dest) {
        $dest = "{0}-{1}" -f $dest, (Get-Date -Format "ss")
    }
    if (Test-Path -LiteralPath $dest) {
        return ""
    }
    $destFull = Normalize-FullPath $dest
    $prefix = $mainFull + [System.IO.Path]::DirectorySeparatorChar
    if ($destFull.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        return ""
    }
    return $destFull
}

function Update-LocalMaster {
    param([string] $Repo)
    $head = Invoke-Git $Repo @("rev-parse", "--abbrev-ref", "HEAD")
    if ($head.Code -ne 0) {
        return "unknown"
    }
    if ($head.Text.Trim() -ne "master") {
        return "not-on-master"
    }
    $status = Invoke-Git $Repo @("status", "--porcelain")
    if ($status.Code -ne 0) {
        return "status-failed"
    }
    if (-not [string]::IsNullOrWhiteSpace($status.Text)) {
        return "skipped-dirty"
    }
    $before = Invoke-Git $Repo @("rev-parse", "HEAD")
    if ($before.Code -ne 0) {
        return "unknown"
    }
    $merged = Invoke-Git $Repo @("merge", "--ff-only", "origin/master")
    if ($merged.Code -ne 0) {
        return "ff-failed"
    }
    $after = Invoke-Git $Repo @("rev-parse", "HEAD")
    if ($after.Code -ne 0) {
        return "unknown"
    }
    if ($before.Text.Trim() -eq $after.Text.Trim()) {
        return "up-to-date"
    }
    return "updated"
}

function Add-Worktree {
    param(
        [string] $Main,
        [string[]] $GitArgs
    )
    $commandArgs = @("worktree", "add") + $GitArgs
    return Invoke-Git $Main $commandArgs
}

$Branch = Strip-Quotes $Branch
$Root = Strip-Quotes $Root
if ([string]::IsNullOrWhiteSpace($Root)) {
    $Root = "E:\work"
}

$gitCmd = Get-Command git -ErrorAction SilentlyContinue
if ($null -eq $gitCmd) {
    Write-Failed -ProjectName "" -BranchName $Branch -Detail "git not found on PATH"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($Branch) -or $Branch -notmatch '^[A-Za-z0-9._/-]+$' -or
    $Branch -match '(^\.)|(\.$)|(^/)|(/$)|(//)|(\.\.)' -or
    $Branch -eq "master" -or $Branch -eq "main" -or $Branch -eq "HEAD") {
    Write-Failed -ProjectName "" -BranchName $Branch -Detail "invalid branch name. use letters, numbers, dot, underscore, hyphen, slash. not master/main/HEAD"
    exit 1
}

if (-not (Test-Path -LiteralPath $Root -PathType Container)) {
    Write-Failed -ProjectName "" -BranchName $Branch -Detail ("root path is not a directory: " + $Root)
    exit 1
}
$Root = Normalize-FullPath $Root

$projects = Expand-ProjectNames $Project
if ($projects.Count -eq 0) {
    Write-Failed -ProjectName "" -BranchName $Branch -Detail "no project name"
    exit 1
}

$wantRef = "refs/heads/$Branch"

foreach ($projectName in $projects) {
    if ($projectName -notmatch '^[A-Za-z0-9._-]+$') {
        Write-Failed -ProjectName $projectName -BranchName $Branch -Detail "invalid project name. use the main repo folder name, without branch suffix"
        continue
    }

    try {
        $resolved = Resolve-Repo -RootPath $Root -Name $projectName
        if (-not [string]::IsNullOrWhiteSpace($resolved.Error)) {
            Write-Failed -ProjectName $projectName -BranchName $Branch -Detail $resolved.Error
            continue
        }

        $worktrees = @(Get-Worktrees -Repo $resolved.Path)
        if ($worktrees.Count -eq 0) {
            Write-Failed -ProjectName $projectName -BranchName $Branch -Repo $resolved.Path -Detail "git worktree list returned nothing"
            continue
        }
        $main = Normalize-FullPath $worktrees[0].Path

        $hits = @($worktrees | Where-Object { $_.Branch -eq $wantRef })
        if ($hits.Count -gt 0) {
            $hitPath = Normalize-FullPath $hits[0].Path
            $hitHead = Get-ShortHead $hitPath
            if ([string]::IsNullOrWhiteSpace($hitHead)) {
                $hitHead = $hits[0].Head
            }
            $hitDetail = "worktree already checks out this branch; left unchanged"
            if ($hits.Count -gt 1) {
                $extra = @($hits | ForEach-Object { $_.Path }) -join " | "
                $hitDetail = "multiple worktrees check out this branch; left unchanged. " + $extra
            }
            Write-Block @{
                RESULT        = "exists"
                PROJECT       = $projectName
                REPO          = $main
                BRANCH        = $Branch
                PATH          = $hitPath
                HEAD          = $hitHead
                BASE          = ""
                BASE_HEAD     = ""
                MASTER_UPDATE = "n/a"
                DETAIL        = $hitDetail
            }
            continue
        }

        $fetched = Invoke-Git $main @("fetch", "origin", "master")
        if ($fetched.Code -ne 0) {
            $fetchDetail = Join-OneLine $fetched.Text
            if ($fetchDetail -match "couldn't find remote ref|could not find remote ref|无法找到远程引用") {
                $fetchDetail = "origin/master does not exist. do not use main. " + $fetchDetail
            }
            else {
                $fetchDetail = "git fetch origin master failed: " + $fetchDetail
            }
            Write-Failed -ProjectName $projectName -BranchName $Branch -Repo $main -Detail $fetchDetail
            continue
        }
        $originMaster = Invoke-Git $main @("rev-parse", "--verify", "--quiet", "origin/master")
        if ($originMaster.Code -ne 0) {
            Write-Failed -ProjectName $projectName -BranchName $Branch -Repo $main -Detail "origin/master does not exist. do not use main"
            continue
        }

        $dest = Get-DestPath -Main $main -BranchName $Branch
        if ([string]::IsNullOrWhiteSpace($dest)) {
            Write-Failed -ProjectName $projectName -BranchName $Branch -Repo $main -Detail "cannot choose a free sibling directory for the worktree"
            continue
        }

        $localExists = Test-LocalBranch -Repo $main -BranchName $Branch
        if ($localExists) {
            $added = Add-Worktree -Main $main -GitArgs @($dest, $Branch)
            if ($added.Code -ne 0) {
                Write-Failed -ProjectName $projectName -BranchName $Branch -Repo $main -Detail ("git worktree add existing branch failed: " + (Join-OneLine $added.Text))
                continue
            }
            $head = Get-ShortHead $dest
            Write-Block @{
                RESULT        = "attached"
                PROJECT       = $projectName
                REPO          = $main
                BRANCH        = $Branch
                PATH          = $dest
                HEAD          = $head
                BASE          = "refs/heads/$Branch"
                BASE_HEAD     = $head
                MASTER_UPDATE = "n/a"
                DETAIL        = "branch already existed; added a worktree at that tip and did not reset it to master"
            }
            continue
        }

        $remote = Invoke-Git $main @("ls-remote", "--exit-code", "--heads", "origin", $Branch)
        if ($remote.Code -eq 0) {
            $spec = "refs/heads/{0}:refs/remotes/origin/{0}" -f $Branch
            $fetchBranch = Invoke-Git $main @("fetch", "origin", $spec)
            if ($fetchBranch.Code -ne 0) {
                Write-Failed -ProjectName $projectName -BranchName $Branch -Repo $main -Detail ("git fetch origin branch failed: " + (Join-OneLine $fetchBranch.Text))
                continue
            }
            $addedRemote = Add-Worktree -Main $main -GitArgs @("-b", $Branch, $dest, "origin/$Branch")
            if ($addedRemote.Code -ne 0) {
                Write-Failed -ProjectName $projectName -BranchName $Branch -Repo $main -Detail ("git worktree add origin branch failed: " + (Join-OneLine $addedRemote.Text))
                continue
            }
            $head = Get-ShortHead $dest
            $baseHead = Get-ShortHead $dest
            Write-Block @{
                RESULT        = "attached"
                PROJECT       = $projectName
                REPO          = $main
                BRANCH        = $Branch
                PATH          = $dest
                HEAD          = $head
                BASE          = "origin/$Branch"
                BASE_HEAD     = $baseHead
                MASTER_UPDATE = "n/a"
                DETAIL        = "origin already has this branch; added a worktree at origin tip and did not recreate it from master"
            }
            continue
        }
        if ($remote.Code -ne 2) {
            Write-Failed -ProjectName $projectName -BranchName $Branch -Repo $main -Detail ("git ls-remote failed: " + (Join-OneLine $remote.Text))
            continue
        }

        $masterUpdate = Update-LocalMaster -Repo $main
        $created = Add-Worktree -Main $main -GitArgs @("-b", $Branch, $dest, "origin/master")
        if ($created.Code -ne 0) {
            Write-Failed -ProjectName $projectName -BranchName $Branch -Repo $main -Detail ("git worktree add from origin/master failed: " + (Join-OneLine $created.Text))
            continue
        }
        $head = Get-ShortHead $dest
        $baseHead = Invoke-Git $main @("rev-parse", "--short", "origin/master")
        $baseText = ""
        if ($baseHead.Code -eq 0) {
            $baseText = $baseHead.Text.Trim()
        }
        Write-Block @{
            RESULT        = "created"
            PROJECT       = $projectName
            REPO          = $main
            BRANCH        = $Branch
            PATH          = $dest
            HEAD          = $head
            BASE          = "origin/master"
            BASE_HEAD     = $baseText
            MASTER_UPDATE = $masterUpdate
            DETAIL        = "fetched origin/master, created the branch, and added a sibling worktree"
        }
    }
    catch {
        Write-Failed -ProjectName $projectName -BranchName $Branch -Detail (Join-OneLine $_.Exception.Message)
    }
}

if ($script:AnyFailed) {
    exit 1
}
exit 0
