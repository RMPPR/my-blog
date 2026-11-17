param(
    [ValidateSet('preview', 'stop-preview', 'build', 'pull', 'publish', 'edit', 'install', 'status')]
    [string]$Action = 'preview',
    [string]$Message = ('Update blog ' + (Get-Date -Format 'yyyy-MM-dd HH:mm'))
)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
if ($Action -eq 'edit') {
    $notePath = Join-Path $PWD 'content/index.md'
    if (-not (Test-Path -LiteralPath $notePath)) { throw "Blog homepage not found: $notePath" }
    $uri = 'obsidian://open?path=' + [uri]::EscapeDataString($notePath)
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs/Obsidian/Obsidian.exe'),
        (Join-Path $env:ProgramFiles 'Obsidian/Obsidian.exe')
    )
    $obsidian = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($obsidian) {
        Start-Process -FilePath $obsidian -ArgumentList $uri -WindowStyle Normal
    } else {
        Start-Process $uri
    }
    Write-Host "Opening blog in Obsidian: $notePath"
    exit 0
}
$nodeMarker = Join-Path $PWD '.local/node-directory.txt'
if (Test-Path $nodeMarker) {
    $nodeDir = Join-Path $PWD ('.local/' + (Get-Content $nodeMarker).Trim())
} else {
    $nodeDir = Split-Path (Get-Command node.exe -ErrorAction Stop).Source
}
$gitDir = Split-Path (Get-Command git.exe -ErrorAction Stop).Source
$env:PATH = $nodeDir + ';' + $gitDir + ';' + ($env:PATH -replace '"', '')
$proxy = & git config --local --get http.proxy
if ($proxy) {
    $env:npm_config_proxy = $proxy
    $env:npm_config_https_proxy = $proxy
    $count = 0
    if ($env:GIT_CONFIG_COUNT) { $count = [int]$env:GIT_CONFIG_COUNT }
    [Environment]::SetEnvironmentVariable("GIT_CONFIG_KEY_$count", 'http.proxy', 'Process')
    [Environment]::SetEnvironmentVariable("GIT_CONFIG_VALUE_$count", $proxy, 'Process')
    $env:GIT_CONFIG_COUNT = [string]($count + 1)
}
function Invoke-Git {
    & git @args
    if ($LASTEXITCODE -ne 0) { throw 'Git command failed. Resolve the reported problem before continuing.' }
}
function Build-Blog {
    & node quartz/bootstrap-cli.mjs build
    if ($LASTEXITCODE -ne 0) { throw 'Blog build failed; nothing was pushed.' }
}
switch ($Action) {
    'stop-preview' {
        $pidFile = Join-Path $PWD '.local/preview.pid'
        if (Test-Path $pidFile) {
            $previewPid = [int](Get-Content $pidFile)
            $process = Get-CimInstance Win32_Process -Filter "ProcessId = $previewPid"
            if ($process -and $process.CommandLine -match 'scripts[/\\]blog\.ps1.*preview') {
                & taskkill.exe /PID $previewPid /T /F
                if ($LASTEXITCODE -ne 0) { throw 'Unable to stop background preview.' }
            } else { Write-Host 'Background preview is not running.' }
        } else { Write-Host 'No background preview was registered.' }
    }
    'preview' {
        & node quartz/bootstrap-cli.mjs build --serve
        if ($LASTEXITCODE -ne 0) { throw 'Preview failed.' }
    }
    'build' { Build-Blog }
    'install' {
        & npm.cmd ci --no-audit --no-fund
        if ($LASTEXITCODE -ne 0) { throw 'Dependency installation failed.' }
        $pluginNames = @(& node scripts/plugin-names.mjs)
        if ($LASTEXITCODE -ne 0 -or $pluginNames.Count -eq 0) { throw 'Unable to read enabled plugins.' }
        & node quartz/bootstrap-cli.mjs plugin install @pluginNames --concurrency 4
        if ($LASTEXITCODE -ne 0) { throw 'Plugin installation failed.' }
        Build-Blog
    }
    'status' { Invoke-Git status --short --branch }
    'pull' {
        if (& git status --porcelain) { throw 'There are local changes. Publish or commit them before pulling.' }
        Invoke-Git pull --ff-only origin v5
    }
    'publish' {
        $stagedOutsideContent = @(& git diff --cached --name-only -- . ':!content')
        if ($stagedOutsideContent.Count -gt 0) { throw 'Non-content files are staged. Commit or unstage them before publishing.' }
        $branch = & git branch --show-current
        if ($branch -ne 'v5') { throw 'Publishing requires the v5 branch.' }
        Invoke-Git fetch origin v5
        & git merge-base --is-ancestor origin/v5 HEAD
        if ($LASTEXITCODE -ne 0) { throw 'Remote has new commits. Commit local work, then merge origin/v5 and resolve conflicts first.' }
        Build-Blog
        Invoke-Git add -- content
        & git diff --cached --quiet
        if ($LASTEXITCODE -eq 1) { Invoke-Git commit -m $Message }
        elseif ($LASTEXITCODE -ne 0) { throw 'Unable to inspect staged changes.' }
        Invoke-Git push origin v5
        Write-Host 'Pushed. Check deployment: https://github.com/RMPPR/my-blog/actions'
    }
}
