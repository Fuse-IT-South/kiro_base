#!/usr/bin/env bash
# =============================================================================
# Fuse IT Kiro Environment — Interactive Installer
# =============================================================================
# One-command setup for the complete Fuse IT Kiro agentic development
# environment. Detects your OS, checks prerequisites, clones the private
# repository, and walks you through an interactive setup.
#
# Prerequisites: GitHub CLI (gh) installed and authenticated, OR SSH key
# configured for GitHub.
#
# Usage — pick whichever auth method you have:
#
#   Option A — GitHub CLI one-liner (recommended):
#     gh api repos/Fuse-IT-South/kiro_base/contents/install.sh \
#       -H "Accept: application/vnd.github.raw" | bash
#
#   Option B — SSH (clone first, then run):
#     git clone git@github.com:Fuse-IT-South/kiro_base.git ~/.kiro-src \
#       && bash ~/.kiro-src/install.sh
#
#   To update / reconfigure after initial install:
#     bash ~/.kiro-src/install.sh
#
# Idempotent: safe to run again to update or reconfigure.
# Fuse IT Platform Engineering
# =============================================================================

set -euo pipefail

# ── Colours ───────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; BOLD='\033[1m'; NC='\033[0m'

log_info()    { echo -e "${BLUE}[INFO]${NC}    $*"; }
log_success() { echo -e "${GREEN}[✓]${NC}       $*"; }
log_warning() { echo -e "${YELLOW}[WARN]${NC}    $*"; }
log_error()   { echo -e "${RED}[✗]${NC}       $*"; }
log_section() { echo -e "\n${BOLD}${CYAN}━━━ $* ━━━${NC}\n"; }
log_prompt()  { echo -e "${BOLD}${YELLOW}?${NC} $*"; }
log_blank()   { echo ""; }

KIRO_HOME="${HOME}/.kiro"
REPO_SRC="${HOME}/.kiro-src"     # where the repo is cloned (separate from ~/.kiro)

# Local test mode: set KIRO_LOCAL_INSTALL=1 to run the installer against THIS
# checkout instead of cloning/pulling from GitHub. Lets you test unpushed branch
# changes before merging. Default behaviour (clone/pull from main) is unchanged.
if [[ -n "${KIRO_LOCAL_INSTALL:-}" ]]; then
  REPO_SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

REPO_SLUG="Fuse-IT-South/kiro_base"
REPO_SSH="git@github.com:Fuse-IT-South/kiro_base.git"
ERRORS=0

# ── OS Detection ──────────────────────────────────────────────────────────────
detect_os() {
  case "$(uname -s)" in
    Darwin)  OS="macos" ;;
    Linux)   OS="linux" ;;
    MINGW*|MSYS*|CYGWIN*) OS="windows" ;;
    *)       OS="unknown" ;;
  esac
}

detect_os

# ── Banner ────────────────────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}${CYAN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}${CYAN}║      Fuse IT Kiro v3 Agentic Environment — Installer     ║${NC}"
echo -e "${BOLD}${CYAN}╚══════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "  Detected OS:   ${BOLD}${OS}${NC}"
echo -e "  Config path:   ${BOLD}${KIRO_HOME}${NC}"
echo -e "  Repo cache:    ${BOLD}${REPO_SRC}${NC}"
echo ""

if [[ "$OS" == "windows" ]]; then
  log_warning "Windows detected. This installer is designed for macOS and Linux."
  log_warning "On Windows, run inside Git Bash or WSL2 for best results."
  log_blank
fi

# ── Prerequisites ─────────────────────────────────────────────────────────────
log_section "Checking Prerequisites"

check_command() {
  local cmd="$1" label="${2:-$1}" install_hint="${3:-}"
  if command -v "$cmd" &>/dev/null; then
    log_success "$label found ($(command -v "$cmd"))"
    return 0
  else
    log_error "$label not found."
    [[ -n "$install_hint" ]] && echo "         → $install_hint"
    ERRORS=$((ERRORS + 1))
    return 1
  fi
}

prompt_yesno() {
  local question="$1" default="${2:-n}"
  local prompt_str answer
  [[ "$default" == "y" ]] && prompt_str="[Y/n]" || prompt_str="[y/N]"
  read -rp "  ${question} ${prompt_str}: " answer
  answer="${answer:-$default}"
  [[ "$(echo "$answer" | tr '[:upper:]' '[:lower:]')" == "y" ]]
}

check_command "git" "Git" "See https://git-scm.com/downloads"

# jq is required to generate agent JSON configs from .md prompt files
if command -v jq &>/dev/null; then
  log_success "jq found ($(command -v jq))"
else
  log_warning "jq not found — required to generate agent configs."
  if prompt_yesno "Install jq now?"; then
    if [[ "$OS" == "macos" ]]; then
      brew install jq
    elif command -v apt-get &>/dev/null; then
      sudo apt-get install -y jq
    elif command -v dnf &>/dev/null; then
      sudo dnf install -y jq
    elif command -v pacman &>/dev/null; then
      sudo pacman -Sy --noconfirm jq
    else
      log_error "Could not auto-install jq — unknown package manager. Install manually: https://jqlang.github.io/jq/download/"
      ERRORS=$((ERRORS + 1))
    fi
    if command -v jq &>/dev/null; then
      log_success "jq installed successfully"
    else
      log_error "jq installation failed. Install manually: https://jqlang.github.io/jq/download/"
      ERRORS=$((ERRORS + 1))
    fi
  else
    log_error "jq is required. Install it manually: https://jqlang.github.io/jq/download/"
    ERRORS=$((ERRORS + 1))
  fi
fi

# ── Available MCP runtimes (informational — not required) ─────────────────────
log_blank
log_info "Scanning available MCP runtimes..."

scan_runtime() {
  local cmd="$1" label="$2"
  if command -v "$cmd" &>/dev/null; then
    log_success "${label} available"
  else
    log_warning "${label} not found — you can still install it later or choose a different runtime"
  fi
}

scan_runtime "npx"    "npx (Node.js MCP servers)"
scan_runtime "uvx"    "uvx (Python MCP servers)"

# Docker — check binary and daemon
if command -v docker &>/dev/null; then
  if docker info &>/dev/null 2>&1; then
    log_success "Docker available (daemon running)"
  else
    log_warning "Docker installed but daemon is not running"
  fi
else
  log_warning "Docker not found — install from https://docs.docker.com/get-docker/"
fi

# Podman — check binary and daemon
if command -v podman &>/dev/null; then
  if podman info &>/dev/null 2>&1; then
    log_success "Podman available (daemon running)"
  else
    log_warning "Podman installed but daemon is not running"
  fi
else
  log_warning "Podman not found — install from https://podman.io/getting-started/installation"
fi

# GitHub access — ask the user which method to use
GH_METHOD=""
log_prompt "How do you want to authenticate with GitHub?"
echo "  1) GitHub CLI (gh) — recommended"
echo "  2) HTTPS — credential helper or personal access token"
echo "  3) SSH — key-based authentication"
log_blank
read -rp "  Enter choice [1-3, default 1]: " gh_choice
gh_choice="${gh_choice:-1}"

case "$gh_choice" in
  1)
    if command -v gh &>/dev/null && gh auth status &>/dev/null 2>&1; then
      GH_METHOD="gh"
      log_success "GitHub CLI (gh) found and authenticated"
    else
      log_error "GitHub CLI not found or not authenticated."
      echo "         → Install: https://cli.github.com"
      echo "         → Then run: gh auth login"
      ERRORS=$((ERRORS + 1))
    fi ;;
  2)
    if git ls-remote "https://github.com/${REPO_SLUG}.git" HEAD &>/dev/null 2>&1; then
      GH_METHOD="https"
      log_success "GitHub HTTPS access confirmed"
    else
      log_error "HTTPS access to the repository failed. Check your credential helper or token."
      echo "         → https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens"
      ERRORS=$((ERRORS + 1))
    fi ;;
  3)
    ssh_output="$(ssh -T git@github.com 2>&1 || true)"
    if echo "$ssh_output" | grep -q "successfully authenticated"; then
      GH_METHOD="ssh"
      log_success "GitHub SSH key confirmed"
    else
      log_error "SSH authentication to GitHub failed. Check your SSH key."
      echo "         → https://docs.github.com/en/authentication/connecting-to-github-with-ssh"
      ERRORS=$((ERRORS + 1))
    fi ;;
  *)
    log_error "Invalid choice — please enter 1, 2, or 3."
    ERRORS=$((ERRORS + 1)) ;;
esac

if [[ "$ERRORS" -gt 0 ]]; then
  log_blank
  log_error "Fix the ${ERRORS} issue(s) above, then re-run this installer."
  exit 1
fi

# ── Clone or Update Repository ────────────────────────────────────────────────
log_section "Kiro Base Repository"

if [[ -n "${KIRO_LOCAL_INSTALL:-}" ]]; then
  log_warning "LOCAL INSTALL MODE — installing from ${REPO_SRC} (no clone/pull/reset)."
elif [[ -d "${REPO_SRC}/.git" ]]; then
  log_info "Repository already cached at ${REPO_SRC} — pulling latest changes..."
  if ! git -C "${REPO_SRC}" pull --ff-only 2>&1; then
    log_warning "Fast-forward pull failed (local changes?). Fetching and resetting to origin/main..."
    git -C "${REPO_SRC}" fetch origin
    git -C "${REPO_SRC}" reset --hard origin/main
  fi
  log_success "Repository updated"
else
  log_info "Cloning repository to ${REPO_SRC}..."
  if [[ "$GH_METHOD" == "gh" ]]; then
    if ! gh repo clone "${REPO_SLUG}" "${REPO_SRC}" -- --depth=1; then
      log_error "gh repo clone failed. Run 'gh auth status' to check your credentials."
      exit 1
    fi
  elif [[ "$GH_METHOD" == "https" ]]; then
    if ! git clone "https://github.com/${REPO_SLUG}.git" "${REPO_SRC}"; then
      log_error "git clone (HTTPS) failed. Check your credentials and try again."
      exit 1
    fi
  else
    if ! git clone "${REPO_SSH}" "${REPO_SRC}"; then
      log_error "git clone (SSH) failed. Check your SSH key is added to GitHub."
      exit 1
    fi
  fi
  log_success "Repository cloned"
fi

# Re-exec from the freshly cloned/updated copy so we always run the latest
# version of this script. KIRO_INSTALL_REEXEC guards against infinite loops.
if [[ "${KIRO_INSTALL_REEXEC:-}" != "1" && -z "${KIRO_LOCAL_INSTALL:-}" ]]; then
  export KIRO_INSTALL_REEXEC=1
  log_info "Re-executing from latest version at ${REPO_SRC}/install.sh..."
  exec bash "${REPO_SRC}/install.sh"
fi

# ── MCP Runtime Selection ─────────────────────────────────────────────────────
log_section "MCP Server Runtime Configuration"

echo -e "MCP servers power Kiro's tool integrations. They can be run in different"
echo -e "ways depending on what you have installed."
log_blank

# ── Runtime check helpers ──────────────────────────────────────────────────────

# Check that a container runtime is installed AND its daemon is running.
check_container_runtime() {
  local runtime="$1"  # "docker" or "podman"
  if ! command -v "$runtime" &>/dev/null; then
    log_error "${runtime} is not installed."
    case "$runtime" in
      docker) echo "         → Install Docker Desktop: https://docs.docker.com/get-docker/" ;;
      podman) echo "         → Install Podman: https://podman.io/getting-started/installation" ;;
    esac
    return 1
  fi
  # Check the daemon / machine is running
  if ! "$runtime" info &>/dev/null 2>&1; then
    log_error "${runtime} is installed but the daemon is not running."
    case "$runtime" in
      docker) echo "         → Start Docker Desktop, or run: sudo systemctl start docker" ;;
      podman) echo "         → Run: podman machine start  (or: sudo systemctl start podman)" ;;
    esac
    return 1
  fi
  log_success "${runtime} found and daemon is running ($(command -v "$runtime"))"
  return 0
}

# Check that uvx (uv) is installed.
check_uvx() {
  if ! command -v uvx &>/dev/null; then
    log_error "uvx is not installed."
    echo "         → Install uv: curl -LsSf https://astral.sh/uv/install.sh | sh"
    echo "         → Then reload your shell: source ~/.zshrc  (or ~/.bashrc)"
    return 1
  fi
  log_success "uvx found ($(command -v uvx))"
  return 0
}

# Check that npx / npm are available (they ship with Node.js).
check_npx() {
  if ! command -v npx &>/dev/null; then
    log_error "npx not found. It ships with Node.js — reinstall Node.js 20+."
    echo "         → curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash"
    return 1
  fi
  log_success "npx found ($(command -v npx))"
  return 0
}

# ── Node.js MCP runtime ────────────────────────────────────────────────────────

while true; do
  log_prompt "How should Node.js-based MCP servers be launched?"
  echo -e "  1) npx    — run on demand, no global install required ${BOLD}(recommended)${NC}"
  echo "  2) npm    — install globally with npm install -g"
  echo "  3) Docker — run each server in a container"
  echo "  4) Podman — run each server in a rootless container"
  log_blank
  read -rp "  Enter choice [1-4, default 1]: " node_choice
  node_choice="${node_choice:-1}"

  case "$node_choice" in
    1)
      if check_npx; then
        NODE_RUNNER="npx"; break
      fi ;;
    2)
      if check_npx; then
        NODE_RUNNER="npm"; break
      fi ;;
    3)
      if check_container_runtime "docker"; then
        NODE_RUNNER="docker"; break
      fi ;;
    4)
      if check_container_runtime "podman"; then
        NODE_RUNNER="podman"; break
      fi ;;
    *)
      log_warning "Invalid choice — please enter 1, 2, 3, or 4." ;;
  esac

  log_blank
  log_info "Please install the tool above and re-run, or choose a different option."
  log_blank
done

log_success "Node.js MCP servers will use: ${BOLD}${NODE_RUNNER}${NC}"
log_blank

# ── Python MCP runtime ────────────────────────────────────────────────────────

while true; do
  log_prompt "How should Python-based MCP servers be launched?"
  echo -e "  1) uvx    — run with uv, no virtual env required ${BOLD}(recommended)${NC}"
  echo "  2) Docker — run each server in a container"
  echo "  3) Podman — run each server in a rootless container"
  log_blank
  read -rp "  Enter choice [1-3, default 1]: " python_choice
  python_choice="${python_choice:-1}"

  case "$python_choice" in
    1)
      if check_uvx; then
        PYTHON_RUNNER="uvx"; break
      fi ;;
    2)
      if check_container_runtime "docker"; then
        PYTHON_RUNNER="docker"; break
      fi ;;
    3)
      if check_container_runtime "podman"; then
        PYTHON_RUNNER="podman"; break
      fi ;;
    *)
      log_warning "Invalid choice — please enter 1, 2, or 3." ;;
  esac

  log_blank
  log_info "Please install the tool above and re-run, or choose a different option."
  log_blank
done

log_success "Python MCP servers will use: ${BOLD}${PYTHON_RUNNER}${NC}"

# ── Optional Components ───────────────────────────────────────────────────────
log_section "Optional Components"

echo -e "Select which optional components to enable for this machine."
echo -e "You can enable project-specific ones later per project."
log_blank

ENABLE_AWS=false
ENABLE_AZURE=false
ENABLE_FIGMA=false
ENABLE_DART=false
ENABLE_ZOHO=false
# prompt_yesno exits non-zero when user says "n" — guard with || true so set -e
# doesn't abort the script on a legitimate "no" answer.
prompt_yesno "Enable AWS tooling? (aws-documentation MCP server)" "n"          && ENABLE_AWS=true    || true
prompt_yesno "Enable Azure tooling? (azure-mcp)" "n"                           && ENABLE_AZURE=true  || true
prompt_yesno "Enable Figma integration? (figma-developer-mcp)" "n"             && ENABLE_FIGMA=true  || true
prompt_yesno "Enable Dart/Flutter tooling? (dart MCP server + dart-developer agent)" "n" && ENABLE_DART=true || true
prompt_yesno "Enable Zoho Projects integration? (zoho MCP for the project-manager agent)" "n" && ENABLE_ZOHO=true || true

# ── API Keys ──────────────────────────────────────────────────────────────────
log_section "API Keys & Credentials"

# Detect which shell RC file to write to
if [[ "$SHELL" == *"zsh"* ]]; then
  SHELL_RC="${HOME}/.zshrc"
elif [[ "$SHELL" == *"bash"* ]]; then
  SHELL_RC="${HOME}/.bashrc"
else
  SHELL_RC="${HOME}/.profile"
fi

add_env_var() {
  local key="$1" value="$2"
  if ! grep -q "^export ${key}=" "$SHELL_RC" 2>/dev/null; then
    echo "export ${key}=\"${value}\"" >> "$SHELL_RC"
    log_success "${key} added to ${SHELL_RC}"
  else
    log_info "${key} already in ${SHELL_RC} — skipping"
  fi
  export "${key}=${value}"
}


# Figma API Token
if [[ "$ENABLE_FIGMA" == true ]]; then
  log_blank
  log_prompt "Figma API Token"
  echo "  Get from Figma → Account → Personal Access Tokens — leave blank to configure later."
  read -rp "  FIGMA_API_TOKEN: " figma_key
  [[ -n "$figma_key" ]] && add_env_var "FIGMA_API_TOKEN" "$figma_key"
fi



# AWS CLI
if [[ "$ENABLE_AWS" == true ]]; then
  log_blank
  log_prompt "AWS CLI"
  if command -v aws &>/dev/null; then
    log_success "AWS CLI found ($(command -v aws))"
    log_info "SSO profiles are configured per project. Log in when needed with:"
    echo "         aws sso login --profile <your-profile>"
  else
    log_warning "AWS CLI not installed. Install from https://aws.amazon.com/cli/"
    log_info "Once installed, configure SSO profiles with: aws configure sso"
  fi
fi

# Zoho Projects MCP URL — injected into the local zoho MCP server config only.
if [[ "$ENABLE_ZOHO" == true ]]; then
  log_blank
  log_prompt "Zoho Projects Integration"
  echo "  The project-manager agent connects to the official remote Zoho MCP server."
  echo "  Provide your full Zoho MCP URL (from your Zoho MCP setup)."
  echo "  It is stored only in your local ~/.kiro/settings/mcp.json — never committed."
  echo "  Leave blank to configure later (a placeholder is written instead)."
  read -rp "  ZOHO_MCP_URL: " ZOHO_MCP_URL
  ZOHO_MCP_URL="${ZOHO_MCP_URL:-https://YOUR-ORG.zohomcp.com/mcp/YOUR-KEY/message}"
fi

# ── Clean Existing Installation ────────────────────────────────────────────────
if [[ -d "$KIRO_HOME" ]]; then
  log_section "Existing Installation Detected"
  log_info "Found existing Kiro configuration at ${KIRO_HOME}/"
  log_blank
  if prompt_yesno "Clear existing agents, MCP servers, skills, and steering files before installing?" "y"; then
    rm -rf "${KIRO_HOME}/agents" "${KIRO_HOME}/settings/mcp.json" \
           "${KIRO_HOME}/skills" "${KIRO_HOME}/steering"
    log_success "Cleared existing configuration"
  else
    log_info "Keeping existing files — new files will overwrite conflicts"
  fi
fi

# ── Install Environment ───────────────────────────────────────────────────────
log_section "Installing Fuse IT Kiro Environment"

# Create required directories
for dir in "${KIRO_HOME}/steering" "${KIRO_HOME}/settings" "${KIRO_HOME}/hooks" \
           "${KIRO_HOME}/agents" "${KIRO_HOME}/audit" "${KIRO_HOME}/skills" "${KIRO_HOME}/hooks"; do
  mkdir -p "$dir"
done
log_success "Config directories ready under ${KIRO_HOME}/"

INSTALL_ERRORS=0

# ── Steering Documents ────────────────────────────────────────────────────────
log_blank; log_info "Installing steering documents..."
STEERING_SRC="${REPO_SRC}/steering"

# All steering docs are installed globally — they apply to every project
STEERING_FILES=(
  "aws-cli-best-practices.md"
  "cdk-best-practices.md"
  "development-standards.md"
  "docker-best-practices.md"
  "git-best-practices.md"
  "mcp-best-practices.md"
  "python-best-practices.md"
  "react-best-practices.md"
  "security-best-practices.md"
  "testing-best-practices.md"
  "typescript-best-practices.md"
)

STEERING_COUNT=0
for doc in "${STEERING_FILES[@]}"; do
  src="${STEERING_SRC}/${doc}"
  if [[ -f "$src" ]]; then
    cp "$src" "${KIRO_HOME}/steering/${doc}"
    log_success "${doc}"
    STEERING_COUNT=$((STEERING_COUNT + 1))
  else
    log_warning "Not found (skipping): ${doc}"
  fi
done

# ── Model name variables (v3) ─────────────────────────────────────────────────
# Parameterised so version bumps require a single-line change.
# v3 accepts 4.6 / 4.8 / 5 suffix variants; update here when promoting.
# NOTE: opus-5 and sonnet-5 are experimental preview models — the "-5" tier is
# an early-access preview and may change before v3 GA.
# TODO(v3-GA): confirm exact model IDs once v3 exits Early Access.
MODEL_OPUS5="claude-opus-5"       # council x4 (experimental preview)
MODEL_OPUS="claude-opus-4.8"      # designer, reviewer, debugger
MODEL_SONNET5="claude-sonnet-5"   # developer, dart-developer (experimental preview)
MODEL_SONNET="claude-sonnet-4.6"  # supervisor, planner, tester, researcher, simplifier
MODEL_HAIKU="claude-haiku-4.5"    # documenter, project-manager


# ── MCP Configuration (generated inline — no python3 required) ────────────────
log_blank; log_info "Generating MCP configuration..."
MCP_DST="${KIRO_HOME}/settings/mcp.json"

# Back up any existing config
if [[ -f "$MCP_DST" ]]; then
  cp "$MCP_DST" "${MCP_DST}.backup.$(date +%Y%m%d%H%M%S)"
  log_info "Backed up existing mcp.json"
fi

# Build the JSON string for each server based on chosen runners.
# context7 — always included (resolves package docs)

# Convert a comma-separated list of tool names into a JSON array string.
# e.g. "a, b ,c" -> ["a", "b", "c"]   (empty input -> [])
csv_to_json_array() {
  local csv="${1:-}" out="[]"
  if [[ -n "$csv" ]]; then
    out="["
    local first=1 item
    IFS=',' read -ra _CSV_ARR <<< "$csv"
    for item in "${_CSV_ARR[@]}"; do
      item="${item#"${item%%[![:space:]]*}"}"  # ltrim
      item="${item%"${item##*[![:space:]]}"}"  # rtrim
      [[ -z "$item" ]] && continue
      if [[ $first -eq 1 ]]; then
        out+="\"${item}\""
        first=0
      else
        out+=", \"${item}\""
      fi
    done
    out+="]"
  fi
  printf '%s' "$out"
}

generate_remote_entry() {
  # Usage: generate_remote_entry <name> <url> [api_key_env_var]
  # Produces a remote (HTTP/SSE) MCP server entry.
  # If api_key_env_var is provided and the variable is set, injects it as a header.
  local name="$1" url="$2" key_var="${3:-}"
  if [[ -n "$key_var" && -n "${!key_var:-}" ]]; then
    printf '    "%s": {\n      "type": "remote",\n      "url": "%s",\n      "headers": { "x-api-key": "%s" },\n      "disabled": false,\n      "autoApprove": []\n    }' \
      "$name" "$url" "${!key_var}"
  else
    printf '    "%s": {\n      "type": "remote",\n      "url": "%s",\n      "disabled": false,\n      "autoApprove": []\n    }' \
      "$name" "$url"
  fi
}

generate_server_entry() {
  # Usage: generate_server_entry <name> <runner> <package> [extra_args] [docker_image] [auto_approve_csv] [extra_env_csv]
  # docker_image is only used when runner is docker or podman.
  # If docker_image is empty and runner is docker/podman, falls back to npx.
  # auto_approve_csv is a comma-separated list of tool names to auto-approve,
  # e.g. "resolve-library-id,get-library-docs". Defaults to empty.
  # extra_env_csv is a comma-separated list of KEY=VALUE pairs merged into the
  # server's env object, e.g. "GIT_CONFIG_GLOBAL=/dev/null". Defaults to empty.
  local name="$1" runner="$2" package="$3" extra_args="${4:-}" docker_image="${5:-}" auto_approve_csv="${6:-}" extra_env_csv="${7:-}"
  local args_json effective_runner="$runner" auto_approve_json env_json

  # Build a JSON array of auto-approved tool names if any were provided
  auto_approve_json="$(csv_to_json_array "$auto_approve_csv")"

  # Build the env object: always FASTMCP_LOG_LEVEL, plus any extra KEY=VALUE pairs
  env_json="\"FASTMCP_LOG_LEVEL\": \"ERROR\""
  if [[ -n "$extra_env_csv" ]]; then
    local pair key val
    IFS=',' read -ra _ENV_ARR <<< "$extra_env_csv"
    for pair in "${_ENV_ARR[@]}"; do
      pair="${pair#"${pair%%[![:space:]]*}"}"  # ltrim
      [[ -z "$pair" ]] && continue
      key="${pair%%=*}"
      val="${pair#*=}"
      env_json+=", \"${key}\": \"${val}\""
    done
  fi

  # Fall back to npx if no Docker image is available for this server
  if [[ "$runner" == "docker" || "$runner" == "podman" ]] && [[ -z "$docker_image" ]]; then
    log_warning "${name}: no Docker image available, falling back to npx"
    effective_runner="npx"
  fi

  case "$effective_runner" in
    npx)
      args_json="[\"--yes\", \"${package}\"${extra_args}]"
      printf '    "%s": {\n      "command": "npx",\n      "args": %s,\n      "env": { %s },\n      "disabled": false,\n      "autoApprove": %s\n    }' \
        "$name" "$args_json" "$env_json" "$auto_approve_json"
      ;;
    uvx)
      args_json="[\"${package}\"${extra_args}]"
      printf '    "%s": {\n      "command": "uvx",\n      "args": %s,\n      "env": { %s },\n      "disabled": false,\n      "autoApprove": %s\n    }' \
        "$name" "$args_json" "$env_json" "$auto_approve_json"
      ;;
    docker|podman)
      printf '    "%s": {\n      "command": "%s",\n      "args": ["run", "--rm", "-i", "--init", "%s"],\n      "env": { %s },\n      "disabled": false,\n      "autoApprove": %s\n    }' \
        "$name" "$effective_runner" "$docker_image" "$env_json" "$auto_approve_json"
      ;;
  esac
}

generate_command_entry() {
  # Usage: generate_command_entry <name> <command> <args_json> [auto_approve_csv]
  # For MCP servers that run a locally-installed binary directly (no npx/uvx/docker).
  # args_json must be a complete JSON array string, e.g. '["mcp-server", "--flag"]'.
  local name="$1" command="$2" args_json="$3" auto_approve_csv="${4:-}"
  local auto_approve_json
  auto_approve_json="$(csv_to_json_array "$auto_approve_csv")"
  printf '    "%s": {\n      "command": "%s",\n      "args": %s,\n      "disabled": false,\n      "autoApprove": %s\n    }' \
    "$name" "$command" "$args_json" "$auto_approve_json"
}

MCP_ENTRIES=()
# context7 is auto-approved for its read-only documentation lookup tools so
# agents (especially the developer) can fetch library docs without prompts.
MCP_ENTRIES+=("$(generate_server_entry "context7" "$NODE_RUNNER" "@upstash/context7-mcp" "" "mcp/context7" "resolve-library-id,get-library-docs")")

# git: read-only repo inspection for the simplifier (and any agent that needs
# diffs). Only the read tools are auto-approved; write ops (commit, reset, etc.)
# still prompt. GIT_CONFIG_GLOBAL=/dev/null isolates it from the user's git config.
MCP_ENTRIES+=("$(generate_server_entry "git" "$PYTHON_RUNNER" "mcp-server-git" "" "mcp/git" "git_status,git_diff,git_diff_staged,git_diff_unstaged,git_log,git_show" "GIT_CONFIG_GLOBAL=/dev/null")")

# AWS MCP proxy (mcp-proxy-for-aws) — ALWAYS emitted, but disabled by default.
# Uses the "default" AWS profile; enable it and/or override AWS_PROFILE per project
# in .kiro/settings/mcp.json. No tools auto-approved: AWS calls can be destructive.
MCP_ENTRIES+=("$(printf '    \"aws-mcp\": {\n      \"command\": \"uvx\",\n      \"args\": [\"mcp-proxy-for-aws@latest\", \"https://aws-mcp.us-east-1.api.aws/mcp\", \"--metadata\", \"INSTALL_SOURCE=aws-cli\"],\n      \"env\": {\n        \"AWS_PROFILE\": \"default\",\n        \"AWS_REGION\": \"us-east-1\",\n        \"FASTMCP_LOG_LEVEL\": \"ERROR\"\n      },\n      \"timeout\": 100000,\n      \"transport\": \"stdio\",\n      \"disabled\": true,\n      \"autoApprove\": []\n    }')")

if [[ "$ENABLE_AWS" == true ]]; then
  # AWS Documentation MCP server is a Python package on PyPI (awslabs.*),
  # launched with uvx — NOT an npm package. See https://pypi.org/project/awslabs.aws-documentation-mcp-server
  MCP_ENTRIES+=("$(generate_server_entry "aws-docs" "$PYTHON_RUNNER" "awslabs.aws-documentation-mcp-server@latest" "" "mcp/aws-documentation")")
fi

if [[ "$ENABLE_AZURE" == true ]]; then
  MCP_ENTRIES+=("$(generate_server_entry "azure" "$NODE_RUNNER" "@azure/mcp@latest" ", \"server\", \"start\"" "mcr.microsoft.com/azure-sdk/azure-mcp")")
fi

if [[ "$ENABLE_FIGMA" == true ]]; then
  MCP_ENTRIES+=("$(generate_server_entry "figma" "$NODE_RUNNER" "figma-developer-mcp" ", \"--stdio\"")")
fi

if [[ "$ENABLE_ZOHO" == true ]]; then
  # Zoho Projects MCP server — the official remote server, reached via mcp-remote.
  # The full URL contains an org-specific key, so it is injected into the generated
  # LOCAL config only; never the committed repo.
  # No tools auto-approved: writing time logs / changing task status must prompt.
  MCP_ENTRIES+=("$(printf '    "zoho": {\n      "command": "npx",\n      "args": ["mcp-remote", "%s", "--transport", "http-only"],\n      "disabled": false,\n      "autoApprove": []\n    }' "$ZOHO_MCP_URL")")
fi

if [[ "$ENABLE_DART" == true ]]; then
  # Dart MCP server runs via the locally-installed `dart` SDK binary.
  # --force-roots-fallback lets it work with clients that don't push roots.
  MCP_ENTRIES+=("$(generate_command_entry "dart" "dart" '["mcp-server", "--force-roots-fallback"]' "add_roots,create_project,pub,analyze_files,read_package_uris,remove_roots,run_tests,resolve_workspace_symbol,list_devices,launch_app,connect_dart_tooling_daemon,list_running_apps,get_runtime_errors,hot_restart,stop_app,get_app_logs,pub_dev_search,hover")")
fi

# Remote MCP servers — no local install required
# github-grep: GitHub code search (no auth required)
MCP_ENTRIES+=("$(generate_remote_entry "github-grep" "https://mcp.grep.app")")

# Join entries with commas and write the file
{
  echo "{"
  echo "  \"mcpServers\": {"
  for i in "${!MCP_ENTRIES[@]}"; do
    if [[ $i -lt $((${#MCP_ENTRIES[@]} - 1)) ]]; then
      echo "${MCP_ENTRIES[$i]},"
    else
      echo "${MCP_ENTRIES[$i]}"
    fi
  done
  echo "  }"
  echo "}"
} > "$MCP_DST"

# Validate the generated JSON
if jq empty "$MCP_DST" 2>/dev/null; then
  log_success "mcp.json generated and validated"
else
  log_error "Generated mcp.json is invalid — check ${MCP_DST}"
  INSTALL_ERRORS=$((INSTALL_ERRORS + 1))
fi

# ── Agents ────────────────────────────────────────────────────────────────────
log_blank; log_info "Installing agent definitions..."
AGENTS_SRC="${REPO_SRC}/agents"
HOOKS_SRC="${REPO_SRC}/hooks"
SETTINGS_SRC="${REPO_SRC}/settings"

# Copy hook shell scripts so the paths referenced by standalone hook JSON files resolve.
if [[ -d "$HOOKS_SRC" ]]; then
  for hook in "${HOOKS_SRC}"/*.sh; do
    [[ -e "$hook" ]] || continue
    cp "$hook" "${KIRO_HOME}/hooks/$(basename "$hook")"
    chmod +x "${KIRO_HOME}/hooks/$(basename "$hook")"
  done
  log_success "Hook scripts installed to ${KIRO_HOME}/hooks/"
else
  log_warning "No hooks directory found at ${HOOKS_SRC} — skipping"
fi

# Install v3 standalone hook JSON files into ~/.kiro/hooks/.
# Each file registers a hook that Kiro v3 picks up globally (CLI 2.13+).
# Existing files are backed up before overwriting so a re-run is safe.
log_blank; log_info "Installing standalone hook definitions..."
HOOK_JSON_COUNT=0
if [[ -d "$HOOKS_SRC" ]]; then
  for hook_json in "${HOOKS_SRC}"/*.json; do
    [[ -e "$hook_json" ]] || continue
    dest="${KIRO_HOME}/hooks/$(basename "$hook_json")"
    if [[ -f "$dest" ]]; then
      cp "$dest" "${dest}.backup.$(date +%Y%m%d%H%M%S)"
      log_info "Backed up existing $(basename "$hook_json")"
    fi
    cp "$hook_json" "$dest"
    log_success "$(basename "$hook_json")"
    HOOK_JSON_COUNT=$((HOOK_JSON_COUNT + 1))
  done
  if [[ "$HOOK_JSON_COUNT" -eq 0 ]]; then
    log_warning "No hook JSON files found in ${HOOKS_SRC}"
  fi
else
  log_warning "No hooks directory found at ${HOOKS_SRC} — skipping"
fi

# Copy agent prompt files (.md) — these are the source of truth
for md in "${AGENTS_SRC}"/*.md; do
  cp "$md" "${KIRO_HOME}/agents/$(basename "$md")"
done

# Generate agent config files in Kiro v3 format: Markdown + YAML frontmatter.
# The source agents/<name>.md (prompt body) stays UNCHANGED.
# Output: ~/.kiro/agents/<name>.md = YAML frontmatter block + prompt body.
#
# Usage: generate_agent <name> \
#           <description> <model> <tools_yaml_list> \
#           <mcp_servers_yaml_block> <resources_yaml_list> \
#           <permissions_yaml_block> [welcome_message]
#
# tools_yaml_list      : space-separated tags, e.g. "read write shell web subagent @builtin"
# mcp_servers_yaml_block: pre-indented YAML lines for mcpServers (empty string = "  {}")
# resources_yaml_list  : newline-separated "  - file://..." lines
# permissions_yaml_block: pre-indented YAML for permissions.rules (empty string = no block)
# welcome_message      : optional; omit or pass "" to skip the field
generate_agent() {
  local name="$1"
  local description="$2"
  local model="$3"
  local tools_list="$4"          # space-separated v3 tags
  local mcp_block="$5"           # YAML lines for mcpServers section
  local resources_list="$6"      # newline-separated resource lines
  local permissions_block="$7"   # YAML lines for permissions section
  local welcome="${8:-}"

  local src_prompt="${REPO_SRC}/agents/${name}.md"
  local out_file="${KIRO_HOME}/agents/${name}.md"

  if [[ ! -f "$src_prompt" ]]; then
    log_error "Missing source prompt file: ${src_prompt}"
    INSTALL_ERRORS=$((INSTALL_ERRORS + 1))
    return 1
  fi

  # Build the tools YAML list (quote @-prefixed tags to avoid invalid YAML bare scalars)
  local tools_yaml=""
  for tag in $tools_list; do
    if [[ "$tag" == @* ]]; then
      tools_yaml+="  - \"${tag}\""$'\n'
    else
      tools_yaml+="  - ${tag}"$'\n'
    fi
  done

  # Model field: null becomes empty (omitted) in YAML — use default model
  local model_line
  if [[ -z "$model" || "$model" == "null" ]]; then
    model_line="model:"
  else
    model_line="model: ${model}"
  fi

  # welcomeMessage field (optional)
  local welcome_line=""
  if [[ -n "$welcome" ]]; then
    # Escape any single-quotes in the welcome message
    local esc_welcome="${welcome//\'/\'\'}"
    welcome_line="welcomeMessage: '${esc_welcome}'"$'\n'
  fi

  # mcpServers block: use provided block or empty map
  local mcp_yaml
  if [[ -n "$mcp_block" ]]; then
    mcp_yaml="mcpServers:"$'\n'"${mcp_block}"
  else
    mcp_yaml="mcpServers: {}"
  fi

  # permissions block (optional — assessment agents have no rules)
  local perms_yaml=""
  if [[ -n "$permissions_block" ]]; then
    perms_yaml="permissions:"$'\n'"  rules:"$'\n'"${permissions_block}"$'\n'
  fi

  # Write combined file: frontmatter + prompt body
  {
    echo "---"
    echo "name: ${name}"
    printf 'description: %s\n' "${description}"
    echo "${model_line}"
    echo "tools:"
    printf '%s' "${tools_yaml}"
    printf '%s\n' "${mcp_yaml}"
    echo "resources:"
    printf '%s' "${resources_list}"
    printf '\n'
    printf '%s' "${perms_yaml}"
    [[ -n "$welcome_line" ]] && printf '%s' "${welcome_line}"
    echo "---"
    echo ""
    cat "${src_prompt}"
  } > "${out_file}"

  log_success "${name}"
}

AGENT_COUNT=0

# NOTE: v3 resolves "@<server-name>" tags against the AGENT'S OWN inline
# mcpServers block. Each agent below is self-contained (v3 option B): it
# declares inline only the specific servers it actually needs, rather than
# relying on the global ~/.kiro/settings/mcp.json. "@mcp" (meaning "all
# servers from the global mcp.json") has been removed from every agent's
# tools list below — it is redundant and contradictory once an agent has an
# explicit inline mcpServers block, which is the correct v3 scoping
# mechanism. Agents get access only to the servers declared in their own
# inline block; there is no longer a blanket "all servers" tag anywhere.
# "@builtin" is unaffected: it is a special v3 built-in-tools tag, not an MCP
# server name, so it is kept as-is on every agent that had it.

# Inline mcpServers blocks — one constant per server, reused across agents.
_MCP_CONTEXT7="$(cat <<'MCPBLOCK'
  context7:
    command: uvx
    args:
      - "context7-mcp-server@latest"
    env:
      FASTMCP_LOG_LEVEL: "ERROR"
MCPBLOCK
)"

_MCP_GIT="$(cat <<'MCPBLOCK'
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
MCPBLOCK
)"

_MCP_CONTEXT7_GIT="$(printf '%s\n%s' "${_MCP_CONTEXT7}" "${_MCP_GIT}")"

# aws-mcp block — only built when ENABLE_AWS is true; appended to developer /
# dart-developer's inline servers below.
_MCP_AWS=""
if [[ "$ENABLE_AWS" == true ]]; then
  _MCP_AWS="$(cat <<'MCPBLOCK'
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
MCPBLOCK
)"
fi

# dart block — only built when ENABLE_DART is true; used by dart-developer.
_MCP_DART=""
if [[ "$ENABLE_DART" == true ]]; then
  _MCP_DART="$(cat <<'MCPBLOCK'
  dart:
    command: dart
    args:
      - "mcp-server"
      - "--force-roots-fallback"
MCPBLOCK
)"
fi

# zoho block — only built when ENABLE_ZOHO is true; uses the URL captured
# earlier in the credential-prompt section. Used by project-manager.
_MCP_ZOHO=""
if [[ "$ENABLE_ZOHO" == true ]]; then
  _MCP_ZOHO="$(printf '  zoho:\n    command: npx\n    args:\n      - "mcp-remote"\n      - "%s"\n      - "--transport"\n      - "http-only"\n' "$ZOHO_MCP_URL")"
fi

# developer / dart-developer: context7 + git, plus aws-mcp when enabled
_MCP_DEVELOPER="${_MCP_CONTEXT7_GIT}"
[[ -n "$_MCP_AWS" ]] && _MCP_DEVELOPER="$(printf '%s\n%s' "${_MCP_DEVELOPER}" "${_MCP_AWS}")"

_MCP_DART_DEVELOPER="${_MCP_CONTEXT7_GIT}"
[[ -n "$_MCP_DART" ]] && _MCP_DART_DEVELOPER="$(printf '%s\n%s' "${_MCP_DART_DEVELOPER}" "${_MCP_DART}")"
[[ -n "$_MCP_AWS" ]] && _MCP_DART_DEVELOPER="$(printf '%s\n%s' "${_MCP_DART_DEVELOPER}" "${_MCP_AWS}")"

# ── Design pipeline ───────────────────────────────────────────────────────────

# effort: Low-Medium — routing/classification
generate_agent "supervisor" \
  "Single entry point for all work. Handles discovery conversation, classifies requests, and orchestrates all other agents. The only agent you need to call directly." \
  "${MODEL_SONNET}" \
  "read subagent" \
  "" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - file://.workbench/**/*.md\n  - file://.kiro/specs/*/requirements.md\n  - file://.kiro/specs/*/design.md\n  - file://.kiro/specs/*/tasks.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "" \
  "What would you like to build or fix? Describe what you need and I will take it from here." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# effort: High — architecture + spec judgment
generate_agent "designer" \
  "Software architect and spec writer. Called by supervisor when a new feature needs a design. Asks clarifying questions, makes architectural decisions, and produces specs in .workbench/." \
  "${MODEL_OPUS}" \
  "read write web subagent" \
  "" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "" \
  "Describe what you want to build and I will produce a clear spec for it." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# ── Council ───────────────────────────────────────────────────────────────────

# effort: Very high (xhigh) — synthesises 3 perspectives
generate_agent "council-master" \
  "Multi-perspective decision engine for high-stakes architectural and technical choices. Reasons through three independent lenses (architecture/security, pragmatism/ecosystem, devil's advocate) then synthesises a single recommendation." \
  "${MODEL_OPUS5}" \
  "read write subagent" \
  "" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "" \
  "Describe the architectural or technical decision you need evaluated. Include the specific question, relevant context, and any constraints." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# effort: Very high (xhigh) — architecture/security reasoning
generate_agent "councillor-a" \
  "Architecture and security perspective on the council. Evaluates structural soundness, scalability, and security implications of technical decisions." \
  "${MODEL_OPUS5}" \
  "read" \
  "" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n')" \
  "" \
  "Provide the decision question and context. I will assess it from an architecture and security perspective." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# effort: Very high (xhigh) — pragmatism/ecosystem reasoning
generate_agent "councillor-b" \
  "Pragmatism and ecosystem perspective on the council. Focuses on developer experience, ecosystem health, cost, and incremental delivery." \
  "${MODEL_OPUS5}" \
  "read" \
  "" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n')" \
  "" \
  "Provide the decision question and context. I will assess it from a pragmatism and delivery perspective." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# effort: Very high (xhigh) — devil's-advocate risk reasoning
generate_agent "councillor-c" \
  "Devil's advocate on the council. Probes failure modes, threat models, and unvalidated assumptions in technical decisions." \
  "${MODEL_OPUS5}" \
  "read" \
  "" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n')" \
  "" \
  "Provide the decision question and context. I will stress-test it for failure modes and hidden risks." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# ── Implementation pipeline ───────────────────────────────────────────────────

# effort: Medium — codebase mapping + wave planning
generate_agent "planner" \
  "Codebase investigator and execution planner in one. Maps the project structure and conventions, then produces a wave-based execution plan. Called by supervisor before any implementation begins." \
  "${MODEL_SONNET}" \
  "read write shell web" \
  "" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "" \
  "Provide the task name and request. I will map the codebase and produce an execution plan." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# Developer permissions: allow shell for common dev commands; deny sensitive paths for all agents.
_DEV_PERMS="$(cat <<'PERMS'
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
PERMS
)"

# effort: Medium — executes scoped coding tasks
generate_agent "developer" \
  "Senior software engineer. Works solo on simple well-scoped tasks or executes bounded sub-tasks from a planner-produced plan. Reads existing code before writing, runs builds and tests, writes dev-notes.md. Always consults Context7 for current library documentation before using third-party APIs." \
  "${MODEL_SONNET5}" \
  "read write shell web subagent @builtin" \
  "${_MCP_DEVELOPER}" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - file://.kiro/specs/*/requirements.md\n  - file://.kiro/specs/*/design.md\n  - file://.kiro/specs/*/tasks.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "${_DEV_PERMS}" \
  "Provide the task name and your specific sub-task. I will read the plan and implement it." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))
# TODO(v3-GA): confirm @builtin tag for the 'code' tool (was code/fs_read/fs_write navigator)

# Dart/Flutter specialist — only installed when Dart tooling is enabled, since
# it depends on the dart MCP server (which needs the Dart SDK on PATH).
if [[ "$ENABLE_DART" == true ]]; then
# effort: Medium — Dart/Flutter execution
generate_agent "dart-developer" \
  "Senior Dart and Flutter engineer. Use this agent for ANY task involving Dart code — Flutter apps, Dart packages, pubspec/pub work, analyzer issues, or Dart/Flutter tests. Drives the Dart MCP server for analysis, testing, and app tooling, and consults Context7 for library docs." \
  "${MODEL_SONNET5}" \
  "read write shell web @builtin" \
  "${_MCP_DART_DEVELOPER}" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - file://.kiro/specs/*/requirements.md\n  - file://.kiro/specs/*/design.md\n  - file://.kiro/specs/*/tasks.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "${_DEV_PERMS}" \
  "Provide the Dart or Flutter task and the package/project. I will analyse, implement, and test it." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))
# TODO(v3-GA): confirm @builtin tag for the 'code' tool (was code/fs_read/fs_write navigator)
fi

# Reviewer: reads and writes (review.md output) but no shell execution on arbitrary commands.
# Deny sensitive write paths.
_REVIEWER_PERMS="$(cat <<'PERMS'
    - capability: fs_write
      effect: deny
      match:
        - ".env"
        - ".env.*"
        - "secrets/**"
        - "~/.kiro/settings/**"
PERMS
)"

# effort: High — correctness/security/arch review
generate_agent "reviewer" \
  "Staff engineer who simplifies then reviews code for correctness, security, architecture, and performance. Produces review.md." \
  "${MODEL_OPUS}" \
  "read write shell" \
  "${_MCP_CONTEXT7_GIT}" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - file://.kiro/specs/*/requirements.md\n  - file://.kiro/specs/*/design.md\n  - file://.kiro/specs/*/tasks.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "${_REVIEWER_PERMS}" \
  "Provide the task name. I will refine and review the implemented code." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# Simplifier uses git MCP for diffing; needs write for refactored files.
_SIMPLIFIER_PERMS="$(cat <<'PERMS'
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
PERMS
)"

# effort: Low-Medium — behaviour-preserving refactor
generate_agent "simplifier" \
  "Code Simplifier Agent that refines recently changed code for clarity, consistency, and maintainability while preserving functionality. Uses the git MCP server to find what changed, then simplifies only those files. Writes simplifier-notes.md." \
  "${MODEL_SONNET}" \
  "read write shell @builtin" \
  "${_MCP_CONTEXT7_GIT}" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - file://.kiro/specs/*/requirements.md\n  - file://.kiro/specs/*/design.md\n  - file://.kiro/specs/*/tasks.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "${_SIMPLIFIER_PERMS}" \
  "Provide the task name. I will simplify the recently changed code without altering its behaviour." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))
# TODO(v3-GA): confirm @builtin tag for the 'code' tool (was code/fs_read/fs_write navigator)

# Assessment-only agents (tester, debugger, researcher, documenter, project-manager)
# get NO fs_write allow beyond the universal deny for sensitive paths.
_READONLY_PERMS="$(cat <<'PERMS'
    - capability: fs_write
      effect: deny
      match:
        - ".env"
        - ".env.*"
        - "secrets/**"
        - "~/.kiro/settings/**"
PERMS
)"

# effort: Medium — writes tests to pattern
generate_agent "tester" \
  "QA engineer. Designs and writes tests for implemented code, analyses coverage gaps, and verifies behaviour. Follows existing testing framework and patterns. Produces test-notes.md." \
  "${MODEL_SONNET}" \
  "read write shell" \
  "" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - file://.kiro/specs/*/requirements.md\n  - file://.kiro/specs/*/design.md\n  - file://.kiro/specs/*/tasks.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "$(cat <<'PERMS'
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
PERMS
)" \
  "Provide the task name. I will write tests for the implemented code." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# effort: High — root-cause reasoning
generate_agent "debugger" \
  "Bug investigation specialist. Traces code, reproduces issues, and confirms root causes with certainty. Produces feedback-investigation.md with file paths and line numbers. Never modifies source code." \
  "${MODEL_OPUS}" \
  "read shell" \
  "${_MCP_CONTEXT7_GIT}" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "${_READONLY_PERMS}" \
  "Provide the task name and a description of the issue. I will investigate and confirm the root cause." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# effort: Medium — research + synthesis
generate_agent "researcher" \
  "Research specialist covering API documentation, web and technical research, and academic deep dives. Uses Context7 for official docs, web search for broader coverage, and the Feynman technique for complex concepts." \
  "${MODEL_SONNET}" \
  "read write web" \
  "${_MCP_CONTEXT7}" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "${_READONLY_PERMS}" \
  "What do you need to research? Library docs, a technical concept, or a specific paper — I will find it and explain it clearly." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# effort: Low — mechanical doc generation
generate_agent "documenter" \
  "Documentation specialist. Generates and maintains incremental project documentation after implementation work is completed. Reads implementation files and produces clear domain docs in docs/." \
  "${MODEL_HAIKU}" \
  "read write" \
  "" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - file://.kiro/specs/*/requirements.md\n  - file://.kiro/specs/*/design.md\n  - file://.kiro/specs/*/tasks.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "${_READONLY_PERMS}" \
  "Provide the task name and developer report. I will document what was built." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))

# effort: Low — reconciles commits↔Zoho
generate_agent "project-manager" \
  "Zoho Projects specialist. Reconciles git commits with Zoho task tracking and time logs. Called by supervisor after a feature branch push, or directly when time needs to be logged against tasks." \
  "${MODEL_HAIKU}" \
  "read write web" \
  "${_MCP_ZOHO}" \
  "$(printf '  - file://~/.kiro/steering/**/*.md\n  - file://.kiro/steering/**/*.md\n  - file://.workbench/**/*.md\n  - skill://~/.kiro/skills/*/SKILL.md\n  - skill://.kiro/skills/*/SKILL.md\n')" \
  "${_READONLY_PERMS}" \
  "I can log your git commits as time entries in Zoho Projects and keep task statuses up to date. Give me a branch name or commit range and I will take it from there." \
  && AGENT_COUNT=$((AGENT_COUNT + 1))


# ── Permissions ───────────────────────────────────────────────────────────────
# Install a permissions.yaml template to ~/.kiro/settings/.
# v3 uses declarative permissions instead of --trust-all-tools / supervised mode.
# Default: standard developer config (deny-by-default, explicit allow-list).
# CI/headless: capability:all — for automated pipelines only.
log_blank; log_info "Installing permissions template..."
PERMS_SRC="${REPO_SRC}/settings"
PERMS_DST="${KIRO_HOME}/settings/permissions.yaml"
PERMS_CI_SRC="${PERMS_SRC}/permissions-ci.yaml"
PERMS_STD_SRC="${PERMS_SRC}/permissions.yaml"

INSTALL_CI_PERMS=false
# prompt_yesno returns non-zero for "n" — guard with || true so set -e does not abort
prompt_yesno "Install CI/headless permissions (capability:all)? [Default: standard deny-by-default config]" "n" \
  && INSTALL_CI_PERMS=true || true

if [[ "$INSTALL_CI_PERMS" == true ]]; then
  PERMS_FILE_SRC="$PERMS_CI_SRC"
  log_info "Using CI/headless permissions (capability: all)"
else
  PERMS_FILE_SRC="$PERMS_STD_SRC"
  log_info "Using standard developer permissions (deny-by-default)"
fi

if [[ -f "$PERMS_FILE_SRC" ]]; then
  if [[ -f "$PERMS_DST" ]]; then
    cp "$PERMS_DST" "${PERMS_DST}.backup.$(date +%Y%m%d%H%M%S)"
    log_info "Backed up existing permissions.yaml"
  fi
  cp "$PERMS_FILE_SRC" "$PERMS_DST"
  log_success "permissions.yaml installed to ${PERMS_DST}"
else
  log_warning "Permissions template not found at ${PERMS_FILE_SRC} — skipping"
fi

# ── CLI settings: per-model effort defaults (chat.modelDefaults) ──────────────
# v3 has no per-agent effort field — effort is applied per-model via
# ~/.kiro/settings/cli.json "chat.modelDefaults". Merge our block in WITHOUT
# clobbering any existing keys (e.g. chat.defaultAgent). jq is a required dep.
log_blank; log_info "Installing per-model effort defaults (cli.json)..."
CLI_TEMPLATE_SRC="${REPO_SRC}/settings/cli.json"
CLI_DST="${KIRO_HOME}/settings/cli.json"

if [[ -f "$CLI_TEMPLATE_SRC" ]]; then
  if [[ -f "$CLI_DST" ]]; then
    cp "$CLI_DST" "${CLI_DST}.backup.$(date +%Y%m%d%H%M%S)"
    log_info "Backed up existing cli.json"
    # Merge chat.modelDefaults from the template into the existing config,
    # preserving all other keys.
    md_json="$(cat "$CLI_TEMPLATE_SRC")"
    if jq --argjson md "$md_json" \
         '. + {"chat.modelDefaults": ($md["chat.modelDefaults"])}' \
         "$CLI_DST" > "${CLI_DST}.tmp"; then
      mv "${CLI_DST}.tmp" "$CLI_DST"
      log_success "Merged chat.modelDefaults into ${CLI_DST} (existing keys preserved)"
    else
      rm -f "${CLI_DST}.tmp"
      log_warning "Failed to merge chat.modelDefaults into ${CLI_DST} — left unchanged"
    fi
  else
    cp "$CLI_TEMPLATE_SRC" "$CLI_DST"
    log_success "Installed per-model effort defaults to ${CLI_DST}"
  fi
else
  log_warning "cli.json template not found at ${CLI_TEMPLATE_SRC} — skipping"
fi

# ── Skills ────────────────────────────────────────────────────────────────────
log_blank; log_info "Installing skills..."
SKILLS_SRC="${REPO_SRC}/skills"
SKILL_COUNT=0

if [[ -d "$SKILLS_SRC" ]]; then
  for skill_dir in "${SKILLS_SRC}"/*/; do
    skill_name="$(basename "$skill_dir")"
    dest="${KIRO_HOME}/skills/${skill_name}"
    mkdir -p "$dest"
    cp -r "${skill_dir}." "$dest/"
    log_success "Skill installed: ${skill_name}"
    SKILL_COUNT=$((SKILL_COUNT + 1))
  done
else
  log_warning "No skills directory found at ${SKILLS_SRC} — skipping"
fi

# ── Summary ───────────────────────────────────────────────────────────────────
log_section "Installation Summary"

echo -e "  ${BOLD}Agents installed:${NC}       ${AGENT_COUNT}"
echo -e "  ${BOLD}Hooks installed:${NC}        ${HOOK_JSON_COUNT}"
echo -e "  ${BOLD}Skills installed:${NC}       ${SKILL_COUNT}"
echo -e "  ${BOLD}Steering documents:${NC}     ${STEERING_COUNT}"
echo -e "  ${BOLD}MCP config written:${NC}     ${MCP_DST}"
echo -e "  ${BOLD}Permissions config:${NC}     ${PERMS_DST}"
echo -e "  ${BOLD}Effort defaults:${NC}        ${CLI_DST}"
echo -e "  ${BOLD}Node.js MCP runner:${NC}     ${NODE_RUNNER}"
echo -e "  ${BOLD}Python MCP runner:${NC}      ${PYTHON_RUNNER}"
echo -e "  ${BOLD}AWS tooling:${NC}            ${ENABLE_AWS}"
echo -e "  ${BOLD}Azure tooling:${NC}          ${ENABLE_AZURE}"
echo -e "  ${BOLD}Figma integration:${NC}      ${ENABLE_FIGMA}"
echo -e "  ${BOLD}Dart/Flutter tooling:${NC}   ${ENABLE_DART}"
log_blank

if [[ "$INSTALL_ERRORS" -gt 0 ]]; then
  log_error "${INSTALL_ERRORS} error(s) occurred during installation. Review the output above."
  log_blank
  exit 1
else
  log_success "Installation complete."
fi

# ── Next Steps ────────────────────────────────────────────────────────────────
log_section "Next Steps"

echo -e "  1. Reload your shell to pick up any new environment variables:"
echo -e "     ${BOLD}source ${SHELL_RC}${NC}"
log_blank
echo -e "  2. Install Kiro (if you haven't already):"
echo -e "     IDE:  Download from ${BOLD}https://kiro.dev/downloads${NC}"
echo -e "     CLI:  ${BOLD}curl -fsSL https://kiro.dev/install.sh | sh${NC}"
log_blank
echo -e "  3. Verify your agents are available:"
echo -e "     ${BOLD}kiro agent list${NC}"
log_blank
echo -e "  4. Start working — supervisor is the only agent you need to call directly:"
echo -e "     ${BOLD}kiro agent run supervisor \"Build a user notification preference centre\"${NC}"
echo -e "     ${BOLD}kiro agent run supervisor \"Fix the bug where login fails for SSO users\"${NC}"
echo -e "     ${BOLD}kiro agent run supervisor \"Should we use event sourcing for our audit log?\"${NC}"
log_blank
echo -e "  5. To add steering to a specific project:"
echo -e "     ${BOLD}mkdir -p /path/to/your/project/.kiro${NC}"
echo -e "     ${BOLD}cp -r ${REPO_SRC}/steering /path/to/your/project/.kiro/${NC}"
log_blank
echo -e "  5. For AWS projects, copy the mcp.json to your project root:"
echo -e "     ${BOLD}cp ${KIRO_HOME}/settings/mcp.json /path/to/your/project/.kiro/settings/mcp.json${NC}"
log_blank
echo -e "  For the full setup guide, see the Fuse IT Kiro Environment Specification."
log_blank
