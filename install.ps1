# =============================================================================
# Fuse IT Kiro Environment -- Interactive Installer (Windows / PowerShell)
# =============================================================================
# One-command setup for the complete Fuse IT Kiro agentic development
# environment. Checks prerequisites, clones the private repository to
# ~/.kiro-src, and walks you through an interactive setup.
#
# Prerequisites: GitHub CLI (gh) installed and authenticated, OR any working
# git credentials for GitHub (SSH key, HTTPS token, etc.).
#
# Usage -- pick whichever auth method you have:
#
#   Option A -- GitHub CLI one-liner (recommended):
#     $tmp = "$env:TEMP\kiro-install.ps1"
#     gh api repos/Fuse-IT-South/kiro_base/contents/install.ps1 `
#       -H "Accept: application/vnd.github.raw" | Out-File $tmp -Encoding utf8
#     & $tmp
#
#   Option B -- Clone with GitHub CLI, then run:
#     gh repo clone Fuse-IT-South/kiro_base "$HOME\.kiro-src"
#     & "$HOME\.kiro-src\install.ps1"
#
#   Option C -- Clone with Git, then run:
#     git clone https://github.com/Fuse-IT-South/kiro_base.git "$HOME\.kiro-src"
#     & "$HOME\.kiro-src\install.ps1"
#
#   To update / reconfigure after initial install:
#     & "$HOME\.kiro-src\install.ps1"
#
# Idempotent: safe to run again to update or reconfigure.
# Fuse IT Platform Engineering
# =============================================================================

#Requires -Version 5.1
$ErrorActionPreference = "Continue"

# -- Colours -------------------------------------------------------------------
function Write-Info    { Write-Host "[INFO]    $args" -ForegroundColor Cyan }
function Write-Ok      { Write-Host "[OK]      $args" -ForegroundColor Green }
function Write-Warn    { Write-Host "[WARN]    $args" -ForegroundColor Yellow }
function Write-Err     { Write-Host "[X]       $args" -ForegroundColor Red }
function Write-Section { Write-Host "`n=== $args ===`n" -ForegroundColor Cyan }
function Write-Blank   { Write-Host "" }

$KiroHome = "$HOME\.kiro"
$RepoSrc  = "$HOME\.kiro-src"
$RepoSlug = "Fuse-IT-South/kiro_base"
$RepoSsh  = "git@github.com:Fuse-IT-South/kiro_base.git"
$RepoHttps = "https://github.com/Fuse-IT-South/kiro_base.git"
$Errors = 0

# -- Banner --------------------------------------------------------------------
Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "    Fuse IT Kiro v3 Agentic Environment -- Installer        " -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Config path:   $KiroHome"
Write-Host "  Repo cache:    $RepoSrc"
Write-Host ""

# -- Helper: check a command exists -------------------------------------------
function Test-Command {
    param(
        [string]$Cmd,
        [string]$Label = $Cmd,
        [string]$Hint  = ""
    )
    if (Get-Command $Cmd -ErrorAction SilentlyContinue) {
        $path = (Get-Command $Cmd).Source
        Write-Ok "$Label found ($path)"
        return $true
    } else {
        Write-Err "$Label not found."
        if ($Hint) { Write-Host "         -> $Hint" }
        $script:Errors++
        return $false
    }
}

# -- Helper: validate JSON file using PowerShell's built-in parser -------------
function Test-JsonFile {
    param([string]$Path)
    try {
        $null = Get-Content $Path -Raw | ConvertFrom-Json
        return $true
    } catch {
        return $false
    }
}

# -- Prerequisites (minimal -- just enough to clone) ---------------------------
Write-Section "Checking Prerequisites"

Test-Command "git" "Git" "See https://git-scm.com/downloads" | Out-Null

# GitHub access -- ask the user which method to use
$GhMethod = ""
Write-Host "? How do you want to authenticate with GitHub?" -ForegroundColor Yellow
Write-Host "  1) GitHub CLI (gh) -- recommended"
Write-Host "  2) HTTPS -- credential helper or personal access token"
Write-Host "  3) SSH -- key-based authentication"
Write-Blank
$ghChoice = Read-Host "  Enter choice [1-3, default 1]"
if (-not $ghChoice) { $ghChoice = "1" }

switch ($ghChoice) {
    "1" {
        if ((Get-Command "gh" -ErrorAction SilentlyContinue) -and
            (& gh auth status 2>&1 | Select-String "Logged in")) {
            $GhMethod = "gh"
            Write-Ok "GitHub CLI (gh) found and authenticated"
        } else {
            Write-Err "GitHub CLI not found or not authenticated."
            Write-Host "         -> Install: https://cli.github.com"
            Write-Host "         -> Then run: gh auth login"
            $Errors++
        }
    }
    "2" {
        if ((& git ls-remote "https://github.com/$RepoSlug.git" HEAD 2>&1) -notmatch "fatal|error") {
            $GhMethod = "https"
            Write-Ok "GitHub HTTPS access confirmed"
        } else {
            Write-Err "HTTPS access to the repository failed. Check your credential helper or token."
            Write-Host "         -> https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens"
            $Errors++
        }
    }
    "3" {
        $sshOutput = & ssh -T git@github.com 2>&1 | Out-String
        if ($sshOutput -match "successfully authenticated") {
            $GhMethod = "ssh"
            Write-Ok "GitHub SSH key confirmed"
        } else {
            Write-Err "SSH authentication to GitHub failed. Check your SSH key."
            Write-Host "         -> https://docs.github.com/en/authentication/connecting-to-github-with-ssh"
            $Errors++
        }
    }
    default {
        Write-Err "Invalid choice -- please enter 1, 2, or 3."
        $Errors++
    }
}

if ($Errors -gt 0) {
    Write-Blank
    Write-Err "Fix the $Errors issue(s) above, then re-run this installer."
    exit 1
}

# -- Clone or Update Repository ------------------------------------------------
Write-Section "Kiro Base Repository"

if (Test-Path "$RepoSrc\.git") {
    Write-Info "Repository already cached at $RepoSrc -- pulling latest changes..."
    try {
        & git -C $RepoSrc pull --ff-only 2>&1 | Out-Null
        Write-Ok "Repository updated"
    } catch {
        Write-Warn "Fast-forward pull failed. Fetching and resetting to origin/main..."
        & git -C $RepoSrc fetch origin
        & git -C $RepoSrc reset --hard origin/main
        Write-Ok "Repository reset to origin/main"
    }
} else {
    Write-Info "Cloning repository to $RepoSrc..."
    $cloneOk = $false
    if ($GhMethod -eq "gh") {
        $result = & gh repo clone $RepoSlug $RepoSrc -- --depth=1 2>&1
        $cloneOk = $LASTEXITCODE -eq 0
        if (-not $cloneOk) { Write-Err "gh repo clone failed. Run 'gh auth status' to check credentials." }
    } elseif ($GhMethod -eq "https") {
        $result = & git clone $RepoHttps $RepoSrc 2>&1
        $cloneOk = $LASTEXITCODE -eq 0
        if (-not $cloneOk) { Write-Err "git clone (HTTPS) failed. Check your credentials." }
    } else {
        $result = & git clone $RepoSsh $RepoSrc 2>&1
        $cloneOk = $LASTEXITCODE -eq 0
        if (-not $cloneOk) { Write-Err "git clone (SSH) failed. Check your SSH key is added to GitHub." }
    }
    if (-not $cloneOk) { exit 1 }
    Write-Ok "Repository cloned"
}

# Re-exec from the freshly cloned/updated copy so we always run the latest
# version of this script. KIRO_INSTALL_REEXEC guards against infinite loops.
# The child process sets this to "1" so it won't re-exec again. We detect
# whether we ARE the re-exec'd child by checking the variable, then clear it
# so future runs in the same shell session still re-exec properly.
if ($env:KIRO_INSTALL_REEXEC -eq "1") {
    # We are the re-exec'd child — clear the flag and continue.
    Remove-Item Env:\KIRO_INSTALL_REEXEC -ErrorAction SilentlyContinue
} else {
    # We are the original invocation — re-exec from the freshly pulled copy.
    $env:KIRO_INSTALL_REEXEC = "1"
    Write-Info "Re-executing from latest version at $RepoSrc\install.ps1..."
    & powershell -ExecutionPolicy Bypass -File "$RepoSrc\install.ps1"
    exit $LASTEXITCODE
}

$InstallErrors = 0

# -- Additional Prerequisites (run from latest copy) ----------------------------
Write-Section "Checking Environment"

# jq is required to generate agent JSON configs from .md prompt files
if (Get-Command "jq" -ErrorAction SilentlyContinue) {
    Write-Ok "jq found ($((Get-Command jq).Source))"
} else {
    Write-Warn "jq not found -- required to generate agent configs."
    $installJq = Read-Host "Install jq now? [Y/n]"
    if ($installJq -eq "" -or $installJq -match "^[Yy]") {
        Write-Info "Installing jq via winget..."
        winget install jqlang.jq --silent --accept-package-agreements --accept-source-agreements
        if (Get-Command "jq" -ErrorAction SilentlyContinue) {
            Write-Ok "jq installed successfully"
        } else {
            Write-Err "jq installation failed. Install manually: https://jqlang.github.io/jq/download/"
            $InstallErrors++
        }
    } else {
        Write-Err "jq is required. Install manually: https://jqlang.github.io/jq/download/"
        $InstallErrors++
    }
}

# -- Available MCP runtimes (informational -- not required) ---------------------
Write-Blank
Write-Info "Scanning available MCP runtimes..."

function Scan-Runtime {
    param([string]$Cmd, [string]$Label)
    if (Get-Command $Cmd -ErrorAction SilentlyContinue) {
        Write-Ok "$Label available"
    } else {
        Write-Warn "$Label not found -- you can install it later or choose a different runtime"
    }
}

Scan-Runtime "npx" "npx (Node.js MCP servers)"
Scan-Runtime "uvx" "uvx (Python MCP servers)"

# Docker -- check binary and daemon
if (Get-Command "docker" -ErrorAction SilentlyContinue) {
    $dockerInfo = & docker info 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "Docker available (daemon running)"
    } else {
        Write-Warn "Docker installed but daemon is not running -- start Docker Desktop"
    }
} else {
    Write-Warn "Docker not found -- install from https://docs.docker.com/desktop/windows/"
}

# Podman -- check binary and daemon
if (Get-Command "podman" -ErrorAction SilentlyContinue) {
    $podmanInfo = & podman info 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "Podman available (daemon running)"
    } else {
        Write-Warn "Podman installed but daemon is not running -- run: podman machine start"
    }
} else {
    Write-Warn "Podman not found -- install from https://podman-desktop.io/"
}

# -- Runtime check helpers ------------------------------------------------------
function Test-ContainerRuntime {
    param([string]$Runtime)
    if (-not (Get-Command $Runtime -ErrorAction SilentlyContinue)) {
        Write-Err "$Runtime is not installed."
        switch ($Runtime) {
            "docker" { Write-Host "         -> Install Docker Desktop: https://docs.docker.com/desktop/windows/" }
            "podman" { Write-Host "         -> Install Podman Desktop: https://podman-desktop.io/" }
        }
        return $false
    }
    $info = & $Runtime info 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Err "$Runtime is installed but the daemon is not running."
        switch ($Runtime) {
            "docker" { Write-Host "         -> Start Docker Desktop from the system tray" }
            "podman" { Write-Host "         -> Run: podman machine start" }
        }
        return $false
    }
    Write-Ok "$Runtime found and daemon is running"
    return $true
}

function Test-Uvx {
    if (-not (Get-Command "uvx" -ErrorAction SilentlyContinue)) {
        Write-Err "uvx is not installed."
        Write-Host "         -> Install uv: winget install astral-sh.uv"
        Write-Host "         -> Or: powershell -c `"irm https://astral.sh/uv/install.ps1 | iex`""
        return $false
    }
    Write-Ok "uvx found"
    return $true
}

function Test-Npx {
    if (-not (Get-Command "npx" -ErrorAction SilentlyContinue)) {
        Write-Err "npx not found. It ships with Node.js -- reinstall Node.js 20+."
        Write-Host "         -> winget install OpenJS.NodeJS.LTS"
        return $false
    }
    Write-Ok "npx found"
    return $true
}

# -- MCP Runtime Selection -----------------------------------------------------
Write-Section "MCP Server Runtime Configuration"

Write-Host "MCP servers power Kiro's tool integrations. They can be run in different"
Write-Host "ways depending on what you have installed."
Write-Blank

# Node.js runtime
$NodeRunner = ""
while (-not $NodeRunner) {
    Write-Host "? How should Node.js-based MCP servers be launched?" -ForegroundColor Yellow
    Write-Host "  1) npx    -- run on demand, no global install required (recommended)"
    Write-Host "  2) npm    -- install globally with npm install -g"
    Write-Host "  3) Docker -- run each server in a container"
    Write-Host "  4) Podman -- run each server in a rootless container"
    Write-Blank
    $nodeChoice = Read-Host "  Enter choice [1-4, default 1]"
    if (-not $nodeChoice) { $nodeChoice = "1" }

    switch ($nodeChoice) {
        "1" { if (Test-Npx)                           { $NodeRunner = "npx"    } }
        "2" { if (Test-Npx)                           { $NodeRunner = "npm"    } }
        "3" { if (Test-ContainerRuntime "docker")     { $NodeRunner = "docker" } }
        "4" { if (Test-ContainerRuntime "podman")     { $NodeRunner = "podman" } }
        default { Write-Warn "Invalid choice -- please enter 1, 2, 3, or 4." }
    }

    if (-not $NodeRunner) {
        Write-Blank
        Write-Info "Please install the tool above and re-run, or choose a different option."
        Write-Blank
    }
}
Write-Ok "Node.js MCP servers will use: $NodeRunner"
Write-Blank

# Python runtime
$PythonRunner = ""
while (-not $PythonRunner) {
    Write-Host "? How should Python-based MCP servers be launched?" -ForegroundColor Yellow
    Write-Host "  1) uvx    -- run with uv, no virtual env required (recommended)"
    Write-Host "  2) Docker -- run each server in a container"
    Write-Host "  3) Podman -- run each server in a rootless container"
    Write-Blank
    $pythonChoice = Read-Host "  Enter choice [1-3, default 1]"
    if (-not $pythonChoice) { $pythonChoice = "1" }

    switch ($pythonChoice) {
        "1" { if (Test-Uvx)                           { $PythonRunner = "uvx"    } }
        "2" { if (Test-ContainerRuntime "docker")     { $PythonRunner = "docker" } }
        "3" { if (Test-ContainerRuntime "podman")     { $PythonRunner = "podman" } }
        default { Write-Warn "Invalid choice -- please enter 1, 2, or 3." }
    }

    if (-not $PythonRunner) {
        Write-Blank
        Write-Info "Please install the tool above and re-run, or choose a different option."
        Write-Blank
    }
}
Write-Ok "Python MCP servers will use: $PythonRunner"

# -- Optional Components -------------------------------------------------------
Write-Section "Optional Components"

Write-Host "Select which optional components to enable for this machine."
Write-Host "You can enable project-specific ones later per project."
Write-Blank

function Read-YesNo {
    param([string]$Question, [string]$Default = "n")
    $prompt = if ($Default -eq "y") { "[Y/n]" } else { "[y/N]" }
    $answer = Read-Host "  $Question $prompt"
    if (-not $answer) { $answer = $Default }
    return $answer.ToLower() -eq "y"
}

$EnableAws    = Read-YesNo "Enable AWS tooling? (aws-documentation MCP server)" "n"
$EnableAzure  = Read-YesNo "Enable Azure tooling? (azure-mcp)" "n"
$EnableFigma  = Read-YesNo "Enable Figma integration? (figma-developer-mcp)" "n"
$EnableDart   = Read-YesNo "Enable Dart/Flutter tooling? (dart MCP server + dart-developer agent)" "n"
$EnableZoho   = Read-YesNo "Enable Zoho Projects integration? (zoho MCP for the project-manager agent)" "n"


# -- API Keys ------------------------------------------------------------------
Write-Section "API Keys & Credentials"

function Set-EnvPersistent {
    param([string]$Key, [string]$Value)
    [System.Environment]::SetEnvironmentVariable($Key, $Value, "User")
    Set-Item "env:$Key" $Value
    Write-Ok "$Key saved to user environment variables"
}


if ($EnableFigma) {
    Write-Blank
    Write-Host "? Figma API Token" -ForegroundColor Yellow
    Write-Host "  Get from Figma -> Account -> Personal Access Tokens -- leave blank to configure later."
    $figmaKey = Read-Host "  FIGMA_API_TOKEN"
    if ($figmaKey) { Set-EnvPersistent "FIGMA_API_TOKEN" $figmaKey }
}



if ($EnableAws) {
    Write-Blank
    Write-Host "? AWS CLI" -ForegroundColor Yellow
    if (Get-Command "aws" -ErrorAction SilentlyContinue) {
        Write-Ok "AWS CLI found"
        Write-Info "SSO profiles are configured per project. Log in when needed with:"
        Write-Host "         aws sso login --profile <your-profile>"
    } else {
        Write-Warn "AWS CLI not installed. Install with: winget install Amazon.AWSCLI"
        Write-Info "Once installed, configure SSO profiles with: aws configure sso"
    }
}

# Zoho Projects MCP URL -- injected into the local zoho MCP server config only.
$ZohoMcpUrl = ""
if ($EnableZoho) {
    Write-Blank
    Write-Host "? Zoho Projects Integration" -ForegroundColor Yellow
    Write-Host "  The project-manager agent connects to the official remote Zoho MCP server."
    Write-Host "  Provide your full Zoho MCP URL (from your Zoho MCP setup)."
    Write-Host "  It is stored only in your local ~/.kiro/settings/mcp.json -- never committed."
    Write-Host "  Leave blank to configure later (a placeholder is written instead)."
    $ZohoMcpUrl = Read-Host "  ZOHO_MCP_URL"
    if (-not $ZohoMcpUrl) { $ZohoMcpUrl = "https://YOUR-ORG.zohomcp.com/mcp/YOUR-KEY/message" }
}

# -- Clean Existing Installation ------------------------------------------------
if (Test-Path $KiroHome) {
    Write-Section "Existing Installation Detected"
    Write-Info "Found existing Kiro configuration at $KiroHome\"
    Write-Blank
    if (Read-YesNo "Clear existing agents, MCP servers, skills, and steering files before installing?" "y") {
        foreach ($item in @("$KiroHome\agents", "$KiroHome\settings\mcp.json", "$KiroHome\skills", "$KiroHome\steering")) {
            if (Test-Path $item) { Remove-Item -Recurse -Force $item }
        }
        Write-Ok "Cleared existing configuration"
    } else {
        Write-Info "Keeping existing files -- new files will overwrite conflicts"
    }
}

# -- Install Environment -------------------------------------------------------
Write-Section "Installing Fuse IT Kiro Environment"

foreach ($dir in @("$KiroHome\steering", "$KiroHome\settings", "$KiroHome\hooks", "$KiroHome\agents", "$KiroHome\audit", "$KiroHome\skills")) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
}
Write-Ok "Config directories ready under $KiroHome\"

# -- Steering Documents --------------------------------------------------------
Write-Blank
Write-Info "Installing steering documents..."
$SteeringSrc = "$RepoSrc\steering"
$SteeringFiles = @(
    "aws-cli-best-practices.md",
    "cdk-best-practices.md",
    "development-standards.md",
    "docker-best-practices.md",
    "git-best-practices.md",
    "mcp-best-practices.md",
    "python-best-practices.md",
    "react-best-practices.md",
    "security-best-practices.md",
    "testing-best-practices.md",
    "typescript-best-practices.md"
)

$SteeringCount = 0
foreach ($doc in $SteeringFiles) {
    $src = "$SteeringSrc\$doc"
    if (Test-Path $src) {
        Copy-Item $src "$KiroHome\steering\$doc" -Force
        Write-Ok $doc
        $SteeringCount++
    } else {
        Write-Warn "Not found (skipping): $doc"
    }
}

# -- MCP Configuration ---------------------------------------------------------
Write-Blank
Write-Info "Generating MCP configuration..."
$McpDst = "$KiroHome\settings\mcp.json"

if (Test-Path $McpDst) {
    $backup = "$McpDst.backup.$(Get-Date -Format 'yyyyMMddHHmmss')"
    Copy-Item $McpDst $backup
    Write-Info "Backed up existing mcp.json to $backup"
}

function New-RemoteMcpServer {
    # Produces a remote (HTTP/SSE) MCP server entry.
    param([string]$Url, [string]$ApiKey = "", [string[]]$AutoApprove = @())
    if ($ApiKey) {
        return [ordered]@{
            type        = "remote"
            url         = $Url
            headers     = @{ "x-api-key" = $ApiKey }
            disabled    = $false
            autoApprove = $AutoApprove
        }
    } else {
        return [ordered]@{
            type        = "remote"
            url         = $Url
            disabled    = $false
            autoApprove = $AutoApprove
        }
    }
}

function New-McpServer {
    # DockerImage is only used when Runner is docker or podman.
    # If DockerImage is empty and Runner is docker/podman, falls back to npx.
    # AutoApprove is a list of tool names to auto-approve for this server.
    # ExtraEnv is a hashtable of additional environment variables to merge in.
    param([string]$Runner, [string]$Package, [string[]]$ExtraArgs = @(), [string]$DockerImage = "", [string[]]$AutoApprove = @(), [hashtable]$ExtraEnv = @{})
    $effectiveRunner = $Runner
    if ($Runner -in "docker","podman" -and $DockerImage -eq "") {
        Write-Warn "${Package}: no Docker image available, falling back to npx"
        $effectiveRunner = "npx"
    }
    # Build the env object: always FASTMCP_LOG_LEVEL, plus any extra vars
    $env = @{ FASTMCP_LOG_LEVEL = "ERROR" }
    foreach ($k in $ExtraEnv.Keys) { $env[$k] = $ExtraEnv[$k] }
    switch ($effectiveRunner) {
        "npx" {
            return @{
                command     = "npx"
                args        = @("--yes", $Package) + $ExtraArgs
                env         = $env
                disabled    = $false
                autoApprove = $AutoApprove
            }
        }
        "uvx" {
            return @{
                command     = "uvx"
                args        = @($Package) + $ExtraArgs
                env         = $env
                disabled    = $false
                autoApprove = $AutoApprove
            }
        }
        { $_ -in "docker","podman" } {
            return @{
                command     = $effectiveRunner
                args        = @("run", "--rm", "-i", "--init", $DockerImage)
                env         = $env
                disabled    = $false
                autoApprove = $AutoApprove
            }
        }
    }
}

function New-CommandMcpServer {
    # For MCP servers that run a locally-installed binary directly
    # (no npx/uvx/docker), e.g. the Dart SDK's `dart mcp-server`.
    param([string]$Command, [string[]]$CommandArgs = @(), [string[]]$AutoApprove = @())
    return @{
        command     = $Command
        args        = $CommandArgs
        disabled    = $false
        autoApprove = $AutoApprove
    }
}

$mcpServers = [ordered]@{}
# context7 is auto-approved for its read-only documentation lookup tools so
# agents (especially the developer) can fetch library docs without prompts.
$mcpServers["context7"] = New-McpServer -Runner $NodeRunner -Package "@upstash/context7-mcp" -DockerImage "mcp/context7" -AutoApprove @("resolve-library-id","get-library-docs")
# git: read-only repo inspection for the simplifier (and any agent that needs
# diffs). Only the read tools are auto-approved; write ops still prompt.
# GIT_CONFIG_GLOBAL=/dev/null isolates it from the user's git config.
$mcpServers["git"] = New-McpServer -Runner $PythonRunner -Package "mcp-server-git" -DockerImage "mcp/git" -AutoApprove @("git_status","git_diff","git_diff_staged","git_diff_unstaged","git_log","git_show") -ExtraEnv @{ GIT_CONFIG_GLOBAL = "/dev/null" }
# AWS MCP proxy (mcp-proxy-for-aws) -- ALWAYS emitted, but disabled by default.
# Uses the "default" AWS profile; enable it and/or override AWS_PROFILE per project
# in .kiro\settings\mcp.json. No tools auto-approved: AWS calls can be destructive.
$mcpServers["aws-mcp"] = [ordered]@{
    command     = "uvx"
    args        = @("mcp-proxy-for-aws@latest", "https://aws-mcp.us-east-1.api.aws/mcp", "--metadata", "INSTALL_SOURCE=aws-cli")
    env         = [ordered]@{
        AWS_PROFILE       = "default"
        AWS_REGION        = "us-east-1"
        FASTMCP_LOG_LEVEL = "ERROR"
    }
    timeout     = 100000
    transport   = "stdio"
    disabled    = $true
    autoApprove = @()
}
# AWS Documentation MCP server is a Python package on PyPI (awslabs.*),
# launched with uvx -- NOT an npm package.
if ($EnableAws)   { $mcpServers["aws-docs"] = New-McpServer -Runner $PythonRunner -Package "awslabs.aws-documentation-mcp-server@latest" -DockerImage "mcp/aws-documentation" }
if ($EnableAzure) { $mcpServers["azure"]    = New-McpServer -Runner $NodeRunner   -Package "@azure/mcp@latest" -ExtraArgs @("server", "start") -DockerImage "mcr.microsoft.com/azure-sdk/azure-mcp" }
if ($EnableFigma) { $mcpServers["figma"]    = New-McpServer -Runner $NodeRunner   -Package "figma-developer-mcp" -ExtraArgs @("--stdio") }
if ($EnableZoho)  {
    # Zoho Projects MCP server -- the official remote server, reached via mcp-remote.
    # The full URL contains an org-specific key, so it is injected into the generated
    # LOCAL config only; never the committed repo.
    # No tools auto-approved: writing time logs / changing task status must prompt.
    $mcpServers["zoho"] = New-CommandMcpServer -Command "npx" -CommandArgs @("mcp-remote", $ZohoMcpUrl, "--transport", "http-only")
}
if ($EnableDart)  {
    # Dart MCP server runs via the locally-installed `dart` SDK binary.
    # --force-roots-fallback lets it work with clients that don't push roots.
    $mcpServers["dart"] = New-CommandMcpServer -Command "dart" -CommandArgs @("mcp-server", "--force-roots-fallback") -AutoApprove @("add_roots","create_project","pub","analyze_files","read_package_uris","remove_roots","run_tests","resolve_workspace_symbol","list_devices","launch_app","connect_dart_tooling_daemon","list_running_apps","get_runtime_errors","hot_restart","stop_app","get_app_logs","pub_dev_search","hover")
}


$mcpServers["github-grep"] = New-RemoteMcpServer -Url "https://mcp.grep.app"
Write-Ok "github-grep remote MCP enabled"

$mcpConfig = [ordered]@{ mcpServers = $mcpServers }
$mcpJson   = $mcpConfig | ConvertTo-Json -Depth 6
# Use WriteAllText with explicit no-BOM UTF-8 -- Out-File -Encoding utf8 adds a BOM
# in PowerShell 5.1 which breaks JSON parsers ("expected value at line 1 column 1")
[System.IO.File]::WriteAllText($McpDst, $mcpJson, [System.Text.UTF8Encoding]::new($false))

# Validate by re-parsing
try {
    $null = $mcpJson | ConvertFrom-Json
    Write-Ok "mcp.json generated and validated"
} catch {
    Write-Err "Generated mcp.json is invalid -- check $McpDst"
    $InstallErrors++
}

# -- Model name variables (v3) -------------------------------------------------
# Parameterised so version bumps require a single-line change.
# v3 accepts 4.6 / 4.8 / 5 suffix variants; update here when promoting.
# NOTE: opus-5 and sonnet-5 are experimental preview models -- the "-5" tier is
# an early-access preview and may change before v3 GA.
# TODO(v3-GA): confirm exact model IDs once v3 exits Early Access.
$ModelOpus5   = "claude-opus-5"       # council x4 (experimental preview)
$ModelOpus    = "claude-opus-4.8"     # designer, reviewer, debugger
$ModelSonnet5 = "claude-sonnet-5"     # developer, dart-developer (experimental preview)
$ModelSonnet  = "claude-sonnet-4.6"   # supervisor, planner, tester, researcher, simplifier
$ModelHaiku   = "claude-haiku-4.5"    # documenter, project-manager

# -- Agents --------------------------------------------------------------------
Write-Blank
Write-Info "Installing agent definitions..."
$AgentsSrc = "$RepoSrc\agents"
$HooksSrc  = "$RepoSrc\hooks"

# Copy hook shell scripts so the paths referenced by standalone hook JSON files resolve.
if (Test-Path $HooksSrc) {
    Get-ChildItem "$HooksSrc\*.sh" -File -ErrorAction SilentlyContinue | ForEach-Object {
        Copy-Item $_.FullName "$KiroHome\hooks\$($_.Name)" -Force
    }
    Write-Ok "Hook scripts installed to $KiroHome\hooks\"
} else {
    Write-Warn "No hooks directory found at $HooksSrc -- skipping"
}

# Install v3 standalone hook JSON files into $KiroHome\hooks\.
# Each file registers a hook that Kiro v3 picks up globally (CLI 2.13+).
# Existing files are backed up before overwriting so a re-run is safe.
Write-Blank; Write-Info "Installing standalone hook definitions..."
$HookJsonCount = 0
if (Test-Path $HooksSrc) {
    Get-ChildItem "$HooksSrc\*.json" -File -ErrorAction SilentlyContinue | ForEach-Object {
        $dest = "$KiroHome\hooks\$($_.Name)"
        if (Test-Path $dest) {
            $backup = "$dest.backup.$(Get-Date -Format 'yyyyMMddHHmmss')"
            Copy-Item $dest $backup -Force
            Write-Info "Backed up existing $($_.Name)"
        }
        Copy-Item $_.FullName $dest -Force
        Write-Ok $_.Name
        $HookJsonCount++
    }
    if ($HookJsonCount -eq 0) {
        Write-Warn "No hook JSON files found in $HooksSrc"
    }
} else {
    Write-Warn "No hooks directory found at $HooksSrc -- skipping"
}

# Copy agent prompt files (.md) -- these are the source of truth (prompt body only)
Get-ChildItem "$AgentsSrc\*.md" | ForEach-Object {
    Copy-Item $_.FullName "$KiroHome\agents\$($_.Name)" -Force
}

# Generate agent config files in Kiro v3 format: Markdown + YAML frontmatter.
# The source agents/<name>.md (prompt body) stays UNCHANGED.
# Output: ~/.kiro/agents/<name>.md = YAML frontmatter block + prompt body.
#
# Parameters:
#   Name              : agent name (matches <name>.md source file)
#   Description       : agent description string
#   Model             : model ID or "" for default
#   Tools             : array of v3 tag strings
#   McpServers        : pre-formatted YAML string for inline mcpServers (or "" for {})
#   Resources         : array of resource URI strings
#   PermissionsBlock  : pre-formatted YAML string for permissions.rules (or "")
#   WelcomeMessage    : optional welcome message string
function New-AgentMarkdown {
    param(
        [string]   $Name,
        [string]   $Description,
        [string]   $Model,
        [string[]] $Tools,
        [string[]] $Resources,
        [string]   $McpServers = "",
        [string]   $PermissionsBlock = "",
        [string]   $WelcomeMessage = ""
    )
    $srcPrompt = "$RepoSrc\agents\$Name.md"
    $outFile   = "$KiroHome\agents\$Name.md"

    if (-not (Test-Path $srcPrompt)) {
        Write-Err "Missing source prompt file: $srcPrompt"
        $script:InstallErrors++
        return $false
    }

    # Build tools YAML list (quote @-prefixed tags to avoid invalid YAML bare scalars)
    $toolsYaml = ($Tools | ForEach-Object { if ($_ -like '@*') { "  - `"$_`"" } else { "  - $_" } }) -join "`n"

    # Model line
    $modelLine = if ($Model) { "model: $Model" } else { "model:" }

    # welcomeMessage line (optional)
    $welcomeLine = ""
    if ($WelcomeMessage) {
        $escaped = $WelcomeMessage -replace "'", "''"
        $welcomeLine = "welcomeMessage: '$escaped'"
    }

    # Resources YAML list
    $resourcesYaml = ($Resources | ForEach-Object { "  - $_" }) -join "`n"

    # mcpServers block (inline, self-contained per agent — v3 option B)
    $mcpYaml = if ($McpServers) { "mcpServers:`n$McpServers" } else { "mcpServers: {}" }

    # Permissions block (optional)
    $permsYaml = ""
    if ($PermissionsBlock) {
        $permsYaml = "permissions:`n  rules:`n$PermissionsBlock"
    }

    # Read prompt body from source
    $promptBody = Get-Content $srcPrompt -Raw -Encoding UTF8

    # Assemble the combined file
    $parts = @("---", "name: $Name", "description: $Description", $modelLine, "tools:", $toolsYaml, $mcpYaml, "resources:", $resourcesYaml)
    if ($permsYaml) { $parts += $permsYaml }
    if ($welcomeLine) { $parts += $welcomeLine }
    $parts += "---"
    $parts += ""

    $frontmatter = $parts -join "`n"
    $combined = $frontmatter + $promptBody

    [System.IO.File]::WriteAllText($outFile, $combined, [System.Text.UTF8Encoding]::new($false))
    Write-Ok $Name
    return $true
}

$AgentCount = 0

# -- Design pipeline -----------------------------------------------------------

# effort: Low-Medium — routing/classification
if (New-AgentMarkdown -Name "supervisor" `
    -Description "Single entry point for all work. Handles discovery conversation, classifies requests, and orchestrates all other agents. The only agent you need to call directly." `
    -Model $ModelSonnet `
    -Tools @("read", "subagent") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","file://.workbench/**/*.md","file://.kiro/specs/*/requirements.md","file://.kiro/specs/*/design.md","file://.kiro/specs/*/tasks.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -WelcomeMessage "What would you like to build or fix? Describe what you need and I will take it from here."
) { $AgentCount++ }

# effort: High — architecture + spec judgment
if (New-AgentMarkdown -Name "designer" `
    -Description "Software architect and spec writer. Called by supervisor when a new feature needs a design. Asks clarifying questions, makes architectural decisions, and produces specs in .workbench/." `
    -Model $ModelOpus `
    -Tools @("read", "write", "web", "subagent") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -WelcomeMessage "Describe what you want to build and I will produce a clear spec for it."
) { $AgentCount++ }

# -- Council -------------------------------------------------------------------

# effort: Very high (xhigh) — synthesises 3 perspectives
if (New-AgentMarkdown -Name "council-master" `
    -Description "Multi-perspective decision engine for high-stakes architectural and technical choices. Reasons through three independent lenses (architecture/security, pragmatism/ecosystem, devil's advocate) then synthesises a single recommendation." `
    -Model $ModelOpus5 `
    -Tools @("read", "write", "subagent") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -WelcomeMessage "Describe the architectural or technical decision you need evaluated. Include the specific question, relevant context, and any constraints."
) { $AgentCount++ }

# effort: Very high (xhigh) — architecture/security reasoning
if (New-AgentMarkdown -Name "councillor-a" `
    -Description "Architecture and security perspective on the council. Evaluates structural soundness, scalability, and security implications of technical decisions." `
    -Model $ModelOpus5 `
    -Tools @("read") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md") `
    -WelcomeMessage "Provide the decision question and context. I will assess it from an architecture and security perspective."
) { $AgentCount++ }

# effort: Very high (xhigh) — pragmatism/ecosystem reasoning
if (New-AgentMarkdown -Name "councillor-b" `
    -Description "Pragmatism and ecosystem perspective on the council. Focuses on developer experience, ecosystem health, cost, and incremental delivery." `
    -Model $ModelOpus5 `
    -Tools @("read") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md") `
    -WelcomeMessage "Provide the decision question and context. I will assess it from a pragmatism and delivery perspective."
) { $AgentCount++ }

# effort: Very high (xhigh) — devil's-advocate risk reasoning
if (New-AgentMarkdown -Name "councillor-c" `
    -Description "Devil's advocate on the council. Probes failure modes, threat models, and unvalidated assumptions in technical decisions." `
    -Model $ModelOpus5 `
    -Tools @("read") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md") `
    -WelcomeMessage "Provide the decision question and context. I will stress-test it for failure modes and hidden risks."
) { $AgentCount++ }

# -- Implementation pipeline ---------------------------------------------------

# effort: Medium — codebase mapping + wave planning
if (New-AgentMarkdown -Name "planner" `
    -Description "Codebase investigator and execution planner in one. Maps the project structure and conventions, then produces a wave-based execution plan. Called by supervisor before any implementation begins." `
    -Model $ModelSonnet `
    -Tools @("read", "write", "shell", "web") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -WelcomeMessage "Provide the task name and request. I will map the codebase and produce an execution plan."
) { $AgentCount++ }

# Developer permissions: allow shell for common dev commands; deny sensitive paths.
$DevPerms = @"
    - capability: fs_write
      effect: allow
      match:
        - "src/**"
        - "tests/**"
        - ".workbench/**"
        - "hooks/**"
        - "agents/**"
        - "steering/**"
        - "skills/**"
        - "settings/**"
        - "*.md"
        - "*.sh"
        - "*.ps1"
        - "*.json"
        - "*.yaml"
        - "*.yml"
    - capability: fs_write
      effect: deny
      match:
        - ".env"
        - ".env.*"
        - "secrets/**"
        - "~/.kiro/settings/**"
"@

# NOTE: v3 resolves "@<server-name>" tags against the AGENT'S OWN inline
# mcpServers block, which is always empty ({}) on every agent we generate. All
# our MCP servers live in the global ~/.kiro/settings/mcp.json instead, so
# specific server tags like @context7/@aws-mcp/@dart/@git/@zoho never resolve
# and silently drop the agent from discovery. "@mcp" is the documented tag
# meaning "all servers from the global mcp.json" and resolves regardless of
# NOTE: v3 resolves "@<server-name>" tags against the AGENT'S OWN inline
# mcpServers block. Each agent below is now self-contained (v3 option B): it
# declares inline only the specific servers it actually needs, rather than
# relying on the global ~/.kiro/settings/mcp.json. "@mcp" tags on tools still
# mean "all servers from this agent's own inline mcpServers block" — so the
# inline block below IS what @mcp resolves against for that agent.
# "@builtin" is unaffected: it is a special v3 built-in-tools tag, not an MCP
# server name, so it is kept as-is on every agent that had it.
$DevTools = @("read", "write", "shell", "web", "subagent", "@mcp", "@builtin")
# TODO(v3-GA): confirm @builtin tag for the 'code' tool (was code/fs_read/fs_write navigator)

# Inline mcpServers blocks -- one constant per server, reused across agents.
$McpContext7 = @"
  context7:
    command: uvx
    args:
      - "context7-mcp-server@latest"
    env:
      FASTMCP_LOG_LEVEL: "ERROR"
"@

$McpGit = @"
  git:
    command: uvx
    args:
      - "mcp-server-git"
    env:
      FASTMCP_LOG_LEVEL: "ERROR"
      GIT_CONFIG_GLOBAL: "/dev/null"
    autoApprove:
      - "git_status"
      - "git_diff"
      - "git_diff_staged"
      - "git_diff_unstaged"
      - "git_log"
      - "git_show"
"@

$McpContext7Git = "$McpContext7`n$McpGit"

# aws-mcp block -- only built when $EnableAws is true.
$McpAws = ""
if ($EnableAws) {
    $McpAws = @"
  aws-mcp:
    command: uvx
    args:
      - "mcp-proxy-for-aws@latest"
      - "https://aws-mcp.us-east-1.api.aws/mcp"
      - "--metadata"
      - "INSTALL_SOURCE=aws-cli"
    env:
      AWS_PROFILE: "default"
      AWS_REGION: "us-east-1"
      FASTMCP_LOG_LEVEL: "ERROR"
    timeout: 100000
    transport: stdio
    disabled: true
"@
}

# dart block -- only built when $EnableDart is true.
$McpDart = ""
if ($EnableDart) {
    $McpDart = @"
  dart:
    command: dart
    args:
      - "mcp-server"
      - "--force-roots-fallback"
"@
}

# zoho block -- only built when $EnableZoho is true; uses $ZohoMcpUrl captured
# earlier in the credential-prompt section.
$McpZoho = ""
if ($EnableZoho) {
    $McpZoho = @"
  zoho:
    command: npx
    args:
      - "mcp-remote"
      - "$ZohoMcpUrl"
      - "--transport"
      - "http-only"
"@
}

# developer / dart-developer: context7 + git, plus aws-mcp when enabled
$McpDeveloper = $McpContext7Git
if ($McpAws) { $McpDeveloper = "$McpDeveloper`n$McpAws" }

$McpDartDeveloper = $McpContext7Git
if ($McpDart) { $McpDartDeveloper = "$McpDartDeveloper`n$McpDart" }
if ($McpAws)  { $McpDartDeveloper = "$McpDartDeveloper`n$McpAws" }

# effort: Medium — executes scoped coding tasks
if (New-AgentMarkdown -Name "developer" `
    -Description "Senior software engineer. Works solo on simple well-scoped tasks or executes bounded sub-tasks from a planner-produced plan. Reads existing code before writing, runs builds and tests, writes dev-notes.md. Always consults Context7 for current library documentation before using third-party APIs." `
    -Model $ModelSonnet5 `
    -Tools $DevTools `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","file://.kiro/specs/*/requirements.md","file://.kiro/specs/*/design.md","file://.kiro/specs/*/tasks.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -McpServers $McpDeveloper `
    -PermissionsBlock $DevPerms `
    -WelcomeMessage "Provide the task name and your specific sub-task. I will read the plan and implement it."
) { $AgentCount++ }

# Dart/Flutter specialist -- only installed when Dart tooling is enabled
if ($EnableDart) {
    $DartDevTools = @("read", "write", "shell", "web", "@mcp", "@builtin")
    # TODO(v3-GA): confirm @builtin tag for the 'code' tool (was code/fs_read/fs_write navigator)
    # effort: Medium — Dart/Flutter execution
    if (New-AgentMarkdown -Name "dart-developer" `
        -Description "Senior Dart and Flutter engineer. Use this agent for ANY task involving Dart code -- Flutter apps, Dart packages, pubspec/pub work, analyzer issues, or Dart/Flutter tests. Drives the Dart MCP server for analysis, testing, and app tooling, and consults Context7 for library docs." `
        -Model $ModelSonnet5 `
        -Tools $DartDevTools `
        -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","file://.kiro/specs/*/requirements.md","file://.kiro/specs/*/design.md","file://.kiro/specs/*/tasks.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
        -McpServers $McpDartDeveloper `
        -PermissionsBlock $DevPerms `
        -WelcomeMessage "Provide the Dart or Flutter task and the package/project. I will analyse, implement, and test it."
    ) { $AgentCount++ }
}

# Reviewer permissions: git read-only shell; deny sensitive write paths.
$ReviewerPerms = @"
    - capability: fs_write
      effect: deny
      match:
        - ".env"
        - ".env.*"
        - "secrets/**"
        - "~/.kiro/settings/**"
"@

# effort: High — correctness/security/arch review
if (New-AgentMarkdown -Name "reviewer" `
    -Description "Staff engineer who simplifies then reviews code for correctness, security, architecture, and performance. Produces review.md." `
    -Model $ModelOpus `
    -Tools @("read", "write", "shell") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","file://.kiro/specs/*/requirements.md","file://.kiro/specs/*/design.md","file://.kiro/specs/*/tasks.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -McpServers $McpContext7Git `
    -PermissionsBlock $ReviewerPerms `
    -WelcomeMessage "Provide the task name. I will refine and review the implemented code."
) { $AgentCount++ }

# Simplifier permissions: needs write for refactored files; uses git MCP for diffs.
$SimplifierPerms = @"
    - capability: fs_write
      effect: allow
      match:
        - "src/**"
        - "tests/**"
        - ".workbench/**"
        - "*.md"
        - "*.ts"
        - "*.js"
        - "*.py"
    - capability: fs_write
      effect: deny
      match:
        - ".env"
        - ".env.*"
        - "secrets/**"
        - "~/.kiro/settings/**"
"@

# effort: Low-Medium — behaviour-preserving refactor
if (New-AgentMarkdown -Name "simplifier" `
    -Description "Code Simplifier Agent that refines recently changed code for clarity, consistency, and maintainability while preserving functionality. Uses the git MCP server to find what changed, then simplifies only those files. Writes simplifier-notes.md." `
    -Model $ModelSonnet `
    -Tools @("read", "write", "shell", "@mcp", "@builtin") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","file://.kiro/specs/*/requirements.md","file://.kiro/specs/*/design.md","file://.kiro/specs/*/tasks.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -McpServers $McpContext7Git `
    -PermissionsBlock $SimplifierPerms `
    -WelcomeMessage "Provide the task name. I will simplify the recently changed code without altering its behaviour."
) { $AgentCount++ }
# TODO(v3-GA): confirm @builtin tag for the 'code' tool (was code/fs_read/fs_write navigator)

# Assessment-only agents: no fs_write allow beyond universal deny for sensitive paths.
$ReadonlyPerms = @"
    - capability: fs_write
      effect: deny
      match:
        - ".env"
        - ".env.*"
        - "secrets/**"
        - "~/.kiro/settings/**"
"@

$TesterPerms = @"
    - capability: fs_write
      effect: allow
      match:
        - "tests/**"
        - "test/**"
        - "__tests__/**"
        - ".workbench/**"
        - "*.test.ts"
        - "*.test.js"
        - "*.spec.ts"
        - "*.spec.js"
        - "*.test.py"
    - capability: fs_write
      effect: deny
      match:
        - ".env"
        - ".env.*"
        - "secrets/**"
        - "~/.kiro/settings/**"
"@

# effort: Medium — writes tests to pattern
if (New-AgentMarkdown -Name "tester" `
    -Description "QA engineer. Designs and writes tests for implemented code, analyses coverage gaps, and verifies behaviour. Follows existing testing framework and patterns. Produces test-notes.md." `
    -Model $ModelSonnet `
    -Tools @("read", "write", "shell") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","file://.kiro/specs/*/requirements.md","file://.kiro/specs/*/design.md","file://.kiro/specs/*/tasks.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -PermissionsBlock $TesterPerms `
    -WelcomeMessage "Provide the task name. I will write tests for the implemented code."
) { $AgentCount++ }

# effort: High — root-cause reasoning
if (New-AgentMarkdown -Name "debugger" `
    -Description "Bug investigation specialist. Traces code, reproduces issues, and confirms root causes with certainty. Produces feedback-investigation.md with file paths and line numbers. Never modifies source code." `
    -Model $ModelOpus `
    -Tools @("read", "shell") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -McpServers $McpContext7Git `
    -PermissionsBlock $ReadonlyPerms `
    -WelcomeMessage "Provide the task name and a description of the issue. I will investigate and confirm the root cause."
) { $AgentCount++ }

# effort: Medium — research + synthesis
if (New-AgentMarkdown -Name "researcher" `
    -Description "Research specialist covering API documentation, web and technical research, and academic deep dives. Uses Context7 for official docs, web search for broader coverage, and the Feynman technique for complex concepts." `
    -Model $ModelSonnet `
    -Tools @("read", "write", "web") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -McpServers $McpContext7 `
    -PermissionsBlock $ReadonlyPerms `
    -WelcomeMessage "What do you need to research? Library docs, a technical concept, or a specific paper -- I will find it and explain it clearly."
) { $AgentCount++ }

# effort: Low — mechanical doc generation
if (New-AgentMarkdown -Name "documenter" `
    -Description "Documentation specialist. Generates and maintains incremental project documentation after implementation work is completed. Reads implementation files and produces clear domain docs in docs/." `
    -Model $ModelHaiku `
    -Tools @("read", "write") `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","file://.kiro/specs/*/requirements.md","file://.kiro/specs/*/design.md","file://.kiro/specs/*/tasks.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -PermissionsBlock $ReadonlyPerms `
    -WelcomeMessage "Provide the task name and developer report. I will document what was built."
) { $AgentCount++ }

$PmTools = @("read", "write", "web", "@mcp")

# effort: Low — reconciles commits↔Zoho
if (New-AgentMarkdown -Name "project-manager" `
    -Description "Zoho Projects specialist. Reconciles git commits with Zoho task tracking and time logs. Called by supervisor after a feature branch push, or directly when time needs to be logged against tasks." `
    -Model $ModelHaiku `
    -Tools $PmTools `
    -Resources @("file://~/.kiro/steering/**/*.md","file://.kiro/steering/**/*.md","file://.workbench/**/*.md","skill://~/.kiro/skills/*/SKILL.md","skill://.kiro/skills/*/SKILL.md") `
    -McpServers $McpZoho `
    -PermissionsBlock $ReadonlyPerms `
    -WelcomeMessage "I can log your git commits as time entries in Zoho Projects and keep task statuses up to date. Give me a branch name or commit range and I will take it from there."
) { $AgentCount++ }

# -- Permissions ---------------------------------------------------------------
# Install a permissions.yaml template to $KiroHome\settings\.
# v3 uses declarative permissions instead of --trust-all-tools / supervised mode.
# Default: standard developer config (deny-by-default, explicit allow-list).
# CI/headless: capability:all -- for automated pipelines only.
Write-Blank; Write-Info "Installing permissions template..."
$PermsSrc    = "$RepoSrc\settings"
$PermsDst    = "$KiroHome\settings\permissions.yaml"
$PermsCiSrc  = "$PermsSrc\permissions-ci.yaml"
$PermsStdSrc = "$PermsSrc\permissions.yaml"

$InstallCiPerms = Read-YesNo "Install CI/headless permissions (capability:all)? [Default: standard deny-by-default config]" "n"

if ($InstallCiPerms) {
    $PermsFileSrc = $PermsCiSrc
    Write-Info "Using CI/headless permissions (capability: all)"
} else {
    $PermsFileSrc = $PermsStdSrc
    Write-Info "Using standard developer permissions (deny-by-default)"
}

if (Test-Path $PermsFileSrc) {
    if (Test-Path $PermsDst) {
        $backup = "$PermsDst.backup.$(Get-Date -Format 'yyyyMMddHHmmss')"
        Copy-Item $PermsDst $backup -Force
        Write-Info "Backed up existing permissions.yaml to $backup"
    }
    Copy-Item $PermsFileSrc $PermsDst -Force
    Write-Ok "permissions.yaml installed to $PermsDst"
} else {
    Write-Warn "Permissions template not found at $PermsFileSrc -- skipping"
}

# -- CLI settings: per-model effort defaults (chat.modelDefaults) --------------
# v3 has no per-agent effort field -- effort is applied per-model via
# ~/.kiro/settings/cli.json "chat.modelDefaults". Merge our block in WITHOUT
# clobbering any existing keys (e.g. chat.defaultAgent).
Write-Blank; Write-Info "Installing per-model effort defaults (cli.json)..."
$CliTemplateSrc = "$RepoSrc\settings\cli.json"
$CliDst         = "$KiroHome\settings\cli.json"

if (Test-Path $CliTemplateSrc) {
    $CliTemplate = Get-Content $CliTemplateSrc -Raw | ConvertFrom-Json
    if (Test-Path $CliDst) {
        $backup = "$CliDst.backup.$(Get-Date -Format 'yyyyMMddHHmmss')"
        Copy-Item $CliDst $backup -Force
        Write-Info "Backed up existing cli.json to $backup"
        try {
            $CliExisting = Get-Content $CliDst -Raw | ConvertFrom-Json
        } catch {
            $CliExisting = [PSCustomObject]@{}
        }
        # Set/replace chat.modelDefaults, preserving all other keys.
        $CliExisting | Add-Member -NotePropertyName "chat.modelDefaults" `
            -NotePropertyValue $CliTemplate."chat.modelDefaults" -Force
        $CliExisting | ConvertTo-Json -Depth 10 | Set-Content $CliDst -Encoding UTF8
        Write-Ok "Merged chat.modelDefaults into $CliDst (existing keys preserved)"
    } else {
        Copy-Item $CliTemplateSrc $CliDst -Force
        Write-Ok "Installed per-model effort defaults to $CliDst"
    }
} else {
    Write-Warn "cli.json template not found at $CliTemplateSrc -- skipping"
}

# -- Skills --------------------------------------------------------------------
Write-Blank; Write-Info "Installing skills..."
$SkillsSrc = "$RepoSrc\skills"
$SkillCount = 0

if (Test-Path $SkillsSrc) {
    foreach ($skillDir in Get-ChildItem -Path $SkillsSrc -Directory) {
        $dest = "$KiroHome\skills\$($skillDir.Name)"
        New-Item -ItemType Directory -Force -Path $dest | Out-Null
        Copy-Item -Path "$($skillDir.FullName)\*" -Destination $dest -Recurse -Force
        Write-Ok "Skill installed: $($skillDir.Name)"
        $SkillCount++
    }
} else {
    Write-Warn "No skills directory found at $SkillsSrc -- skipping"
}

# -- Summary -------------------------------------------------------------------
Write-Section "Installation Summary"

Write-Host "  Agents installed:     $AgentCount"
Write-Host "  Hooks installed:      $HookJsonCount"
Write-Host "  Skills installed:     $SkillCount"
Write-Host "  Steering documents:   $SteeringCount"
Write-Host "  MCP config written:   $McpDst"
Write-Host "  Permissions config:   $PermsDst"
Write-Host "  Effort defaults:      $CliDst"
Write-Host "  Node.js MCP runner:   $NodeRunner"
Write-Host "  Python MCP runner:    $PythonRunner"
Write-Host "  AWS tooling:          $EnableAws"
Write-Host "  Azure tooling:        $EnableAzure"
Write-Host "  Figma integration:    $EnableFigma"
Write-Host "  Dart/Flutter tooling: $EnableDart"
Write-Blank

if ($InstallErrors -gt 0) {
    Write-Err "$InstallErrors error(s) occurred during installation. Review the output above."
    Write-Blank
    exit 1
} else {
    Write-Ok "Installation complete."
}

# -- Next Steps ----------------------------------------------------------------
Write-Section "Next Steps"

Write-Host "  1. Restart your terminal so environment variables take effect."
Write-Blank
Write-Host "  2. Install Kiro (if you haven't already):"
Write-Host "     IDE:  Download from https://kiro.dev/downloads"
Write-Host "     CLI:  winget install Amazon.Kiro   (or see https://kiro.dev)"
Write-Blank
Write-Host "  3. Verify your agents are available:"
Write-Host "     kiro agent list"
Write-Blank
Write-Host "  4. Start working -- supervisor is the only agent you need to call directly:"
Write-Host "     kiro agent run supervisor `"Build a user notification preference centre`""
Write-Host "     kiro agent run supervisor `"Fix the bug where login fails for SSO users`""
Write-Host "     kiro agent run supervisor `"Should we use event sourcing for our audit log?`""
Write-Blank
Write-Host "  5. To add steering to a specific project:"
Write-Host "     New-Item -ItemType Directory -Force `"`$projectRoot\.kiro`""
Write-Host "     Copy-Item -Recurse $RepoSrc\steering `"`$projectRoot\.kiro\`""
Write-Blank
Write-Host "  6. For AWS projects, copy the mcp.json to your project root:"
Write-Host "     Copy-Item $KiroHome\settings\mcp.json `"`$projectRoot\.kiro\settings\mcp.json`""
Write-Blank
Write-Host "  For the full setup guide, see the Fuse IT Kiro Environment Specification."
Write-Blank
