# =============================================================================
# Fuse IT Kiro Environment — Interactive Installer (Windows / PowerShell)
# =============================================================================
# One-command setup for the complete Fuse IT Kiro agentic development
# environment. Checks prerequisites, clones the private repository to
# ~/.kiro-src, and walks you through an interactive setup.
#
# Prerequisites: GitHub CLI (gh) installed and authenticated, OR any working
# git credentials for GitHub (SSH key, HTTPS token, etc.).
#
# Usage — pick whichever auth method you have:
#
#   Option A — GitHub CLI one-liner (recommended):
#     $tmp = "$env:TEMP\kiro-install.ps1"
#     gh api repos/Fuse-IT-South/kiro_base/contents/install.ps1 `
#       -H "Accept: application/vnd.github.raw" | Out-File $tmp -Encoding utf8
#     & $tmp
#
#   Option B — Clone with GitHub CLI, then run:
#     gh repo clone Fuse-IT-South/kiro_base "$HOME\.kiro-src"
#     & "$HOME\.kiro-src\install.ps1"
#
#   Option C — Clone with Git, then run:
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
$ErrorActionPreference = "Stop"

# ── Colours ───────────────────────────────────────────────────────────────────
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

# ── Banner ────────────────────────────────────────────────────────────────────
Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "    Fuse IT Kiro Agentic Environment -- Installer           " -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Config path:   $KiroHome"
Write-Host "  Repo cache:    $RepoSrc"
Write-Host ""

# ── Helper: check a command exists ───────────────────────────────────────────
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

# ── Helper: validate JSON file using PowerShell's built-in parser ─────────────
function Test-JsonFile {
    param([string]$Path)
    try {
        $null = Get-Content $Path -Raw | ConvertFrom-Json
        return $true
    } catch {
        return $false
    }
}

# ── Prerequisites ─────────────────────────────────────────────────────────────
Write-Section "Checking Prerequisites"

Test-Command "git" "Git" "See https://git-scm.com/downloads" | Out-Null

# ── Available MCP runtimes (informational — not required) ─────────────────────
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

# Docker — check binary and daemon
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

# Podman — check binary and daemon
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

# GitHub access — gh CLI preferred, then HTTPS credential helper, then SSH
$GhMethod = ""
if ((Get-Command "gh" -ErrorAction SilentlyContinue) -and
    (& gh auth status 2>&1 | Select-String "Logged in")) {
    $GhMethod = "gh"
    Write-Ok "GitHub CLI (gh) found and authenticated"
} elseif ((& git ls-remote "https://github.com/$RepoSlug.git" HEAD 2>&1) -notmatch "fatal|error") {
    $GhMethod = "https"
    Write-Ok "GitHub HTTPS access confirmed"
} elseif ((& ssh -T git@github.com 2>&1) -match "successfully authenticated") {
    $GhMethod = "ssh"
    Write-Ok "GitHub SSH key confirmed"
} else {
    Write-Err "No GitHub access found. You need one of:"
    Write-Host "         -> GitHub CLI:  https://cli.github.com  then run: gh auth login"
    Write-Host "         -> HTTPS token: https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens"
    Write-Host "         -> SSH key:     https://docs.github.com/en/authentication/connecting-to-github-with-ssh"
    $Errors++
}

if ($Errors -gt 0) {
    Write-Blank
    Write-Err "Fix the $Errors issue(s) above, then re-run this installer."
    exit 1
}

# ── Clone or Update Repository ────────────────────────────────────────────────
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
if ($env:KIRO_INSTALL_REEXEC -ne "1") {
    $env:KIRO_INSTALL_REEXEC = "1"
    Write-Info "Re-executing from latest version at $RepoSrc\install.ps1..."
    & powershell -ExecutionPolicy Bypass -File "$RepoSrc\install.ps1"
    exit $LASTEXITCODE
}

# ── Runtime check helpers ──────────────────────────────────────────────────────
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

# ── MCP Runtime Selection ─────────────────────────────────────────────────────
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

# ── Optional Components ───────────────────────────────────────────────────────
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
$EnableCouncil = $true  # Council agents are always installed

# ── API Keys ──────────────────────────────────────────────────────────────────
Write-Section "API Keys & Credentials"

function Set-EnvPersistent {
    param([string]$Key, [string]$Value)
    [System.Environment]::SetEnvironmentVariable($Key, $Value, "User")
    Set-Item "env:$Key" $Value
    Write-Ok "$Key saved to user environment variables"
}

Write-Blank
Write-Host "? Exa API Key (used by the research agent for web search)" -ForegroundColor Yellow
Write-Host "  Get a free key at https://exa.ai -- leave blank to configure later."
$exaKey = Read-Host "  EXA_API_KEY"
if ($exaKey) { Set-EnvPersistent "EXA_API_KEY" $exaKey }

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

# ── Install Environment ───────────────────────────────────────────────────────
Write-Section "Installing Fuse IT Kiro Environment"

foreach ($dir in @("$KiroHome\steering", "$KiroHome\settings", "$KiroHome\hooks", "$KiroHome\agents", "$KiroHome\audit")) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
}
Write-Ok "Config directories ready under $KiroHome\"

$InstallErrors = 0

# ── Steering Documents ────────────────────────────────────────────────────────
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

# ── MCP Configuration ─────────────────────────────────────────────────────────
Write-Blank
Write-Info "Generating MCP configuration..."
$McpDst = "$KiroHome\settings\mcp.json"

if (Test-Path $McpDst) {
    $backup = "$McpDst.backup.$(Get-Date -Format 'yyyyMMddHHmmss')"
    Copy-Item $McpDst $backup
    Write-Info "Backed up existing mcp.json to $backup"
}

function New-McpServer {
    # DockerImage is only used when Runner is docker or podman.
    # If DockerImage is empty and Runner is docker/podman, falls back to npx.
    param([string]$Runner, [string]$Package, [string[]]$ExtraArgs = @(), [string]$DockerImage = "")
    $effectiveRunner = $Runner
    if ($Runner -in "docker","podman" -and $DockerImage -eq "") {
        Write-Warn "$Package: no Docker image available, falling back to npx"
        $effectiveRunner = "npx"
    }
    switch ($effectiveRunner) {
        "npx" {
            return @{
                command     = "npx"
                args        = @("--yes", $Package) + $ExtraArgs
                env         = @{ FASTMCP_LOG_LEVEL = "ERROR" }
                disabled    = $false
                autoApprove = @()
            }
        }
        "uvx" {
            return @{
                command     = "uvx"
                args        = @($Package) + $ExtraArgs
                env         = @{ FASTMCP_LOG_LEVEL = "ERROR" }
                disabled    = $false
                autoApprove = @()
            }
        }
        { $_ -in "docker","podman" } {
            return @{
                command     = $effectiveRunner
                args        = @("run", "--rm", "-i", $DockerImage)
                env         = @{ FASTMCP_LOG_LEVEL = "ERROR" }
                disabled    = $false
                autoApprove = @()
            }
        }
    }
}

$mcpServers = [ordered]@{}
$mcpServers["context7"] = New-McpServer -Runner $NodeRunner -Package "@upstash/context7-mcp" -DockerImage "mcp/context7"
if ($EnableAws)   { $mcpServers["aws-docs"] = New-McpServer -Runner $NodeRunner   -Package "@aws/aws-documentation-mcp-server" -DockerImage "mcp/aws-documentation" }
if ($EnableAzure) { $mcpServers["azure"]    = New-McpServer -Runner $NodeRunner   -Package "@azure/mcp@latest" -ExtraArgs @("server", "start") -DockerImage "mcr.microsoft.com/azure-sdk/azure-mcp" }
if ($EnableFigma) { $mcpServers["figma"]    = New-McpServer -Runner $NodeRunner   -Package "figma-developer-mcp" -ExtraArgs @("--stdio") }

$mcpConfig = [ordered]@{ mcpServers = $mcpServers }
$mcpJson   = $mcpConfig | ConvertTo-Json -Depth 6
# Use WriteAllText with explicit no-BOM UTF-8 — Out-File -Encoding utf8 adds a BOM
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

# ── Agents ────────────────────────────────────────────────────────────────────
Write-Blank
Write-Info "Installing agent definitions..."
$AgentsSrc  = "$RepoSrc\agents"
$CoreAgents = @("product-designer", "spec-designer", "implementer", "research", "councillor-a", "councillor-b", "councillor-c", "council-master")

$AgentCount = 0
foreach ($agent in $CoreAgents) {
    $src = "$AgentsSrc\$agent.json"
    if (-not (Test-Path $src)) {
        Write-Err "Missing agent file: $src"
        $InstallErrors++
        continue
    }
    if (-not (Test-JsonFile $src)) {
        Write-Err "Invalid JSON in: $src"
        $InstallErrors++
        continue
    }
    Copy-Item $src "$KiroHome\agents\$agent.json" -Force
    Write-Ok $agent
    $AgentCount++
}

# ── Summary ───────────────────────────────────────────────────────────────────
Write-Section "Installation Summary"

Write-Host "  Agents installed:     $AgentCount"
Write-Host "  Steering documents:   $SteeringCount"
Write-Host "  MCP config written:   $McpDst"
Write-Host "  Node.js MCP runner:   $NodeRunner"
Write-Host "  Python MCP runner:    $PythonRunner"
Write-Host "  AWS tooling:          $EnableAws"
Write-Host "  Azure tooling:        $EnableAzure"
Write-Host "  Figma integration:    $EnableFigma"
Write-Blank

if ($InstallErrors -gt 0) {
    Write-Err "$InstallErrors error(s) occurred during installation. Review the output above."
    Write-Blank
    exit 1
} else {
    Write-Ok "Installation complete."
}

# ── Next Steps ────────────────────────────────────────────────────────────────
Write-Section "Next Steps"

Write-Host "  1. Restart your terminal so environment variables take effect."
Write-Blank
Write-Host "  2. Install Kiro (if you haven't already):"
Write-Host "     IDE:  Download from https://kiro.dev/downloads"
Write-Host "     CLI:  winget install Amazon.Kiro   (or see https://kiro.dev)"
Write-Blank
Write-Host "  3. Verify your agents are available:"
Write-Host "     kiro agent list"
Write-Host "     kiro agent run product-designer `"I want to build something`""
Write-Blank
Write-Host "  4. To add the hooks and steering to a project:"
Write-Host "     New-Item -ItemType Directory -Force `"`$projectRoot\.kiro`""
Write-Host "     Copy-Item -Recurse $RepoSrc\steering, $RepoSrc\hooks, $RepoSrc\settings `"`$projectRoot\.kiro\`""
Write-Blank
Write-Host "  For the full setup guide, see the Fuse IT Kiro Environment Specification."
Write-Blank
