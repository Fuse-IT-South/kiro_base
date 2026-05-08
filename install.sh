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
echo -e "${BOLD}${CYAN}║      Fuse IT Kiro Agentic Environment — Installer        ║${NC}"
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

# GitHub access — gh CLI is preferred; any working git remote auth will do
GH_METHOD=""
if command -v gh &>/dev/null && gh auth status &>/dev/null 2>&1; then
  GH_METHOD="gh"
  log_success "GitHub CLI (gh) found and authenticated"
elif git ls-remote "https://github.com/${REPO_SLUG}.git" HEAD &>/dev/null 2>&1; then
  GH_METHOD="https"
  log_success "GitHub HTTPS access confirmed (credential helper or token)"
elif ssh -T git@github.com 2>&1 | grep -q "successfully authenticated"; then
  GH_METHOD="ssh"
  log_success "GitHub SSH key confirmed"
else
  log_error "No GitHub access found. You need one of:"
  echo "         → GitHub CLI:  https://cli.github.com  then run: gh auth login"
  echo "         → HTTPS token: https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/managing-your-personal-access-tokens"
  echo "         → SSH key:     https://docs.github.com/en/authentication/connecting-to-github-with-ssh"
  ERRORS=$((ERRORS + 1))
fi

if [[ "$ERRORS" -gt 0 ]]; then
  log_blank
  log_error "Fix the ${ERRORS} issue(s) above, then re-run this installer."
  exit 1
fi

# ── Clone or Update Repository ────────────────────────────────────────────────
log_section "Kiro Base Repository"

if [[ -d "${REPO_SRC}/.git" ]]; then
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
if [[ "${KIRO_INSTALL_REEXEC:-}" != "1" ]]; then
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
ENABLE_COUNCIL=false

# prompt_yesno exits non-zero when user says "n" — guard with || true so set -e
# doesn't abort the script on a legitimate "no" answer.
prompt_yesno "Enable AWS tooling? (aws-documentation MCP server)" "n"          && ENABLE_AWS=true    || true
prompt_yesno "Enable Azure tooling? (azure-mcp)" "n"                           && ENABLE_AZURE=true  || true
prompt_yesno "Enable Figma integration? (figma-developer-mcp)" "n"             && ENABLE_FIGMA=true  || true
ENABLE_COUNCIL=true  # Council agents are always installed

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

# Exa API Key (used by the research agent for web search)
log_blank
log_prompt "Exa API Key (used by the research agent for web search)"
echo "  Get a free key at https://exa.ai — leave blank to configure later."
read -rp "  EXA_API_KEY: " exa_key
[[ -n "$exa_key" ]] && add_env_var "EXA_API_KEY" "$exa_key"

# Figma API Token
if [[ "$ENABLE_FIGMA" == true ]]; then
  log_blank
  log_prompt "Figma API Token"
  echo "  Get from Figma → Account → Personal Access Tokens — leave blank to configure later."
  read -rp "  FIGMA_API_TOKEN: " figma_key
  [[ -n "$figma_key" ]] && add_env_var "FIGMA_API_TOKEN" "$figma_key"
fi

# Council model selection (Councillor B — the pragmatist dissenter — can be swapped to a different model)
log_blank
log_prompt "Councillor B model (the independent pragmatist councillor)"
echo "  Default is claude-sonnet-4-6. Options: claude-sonnet-4-6, claude-opus-4-6, claude-haiku-4-5-20251001"
echo "  Leave blank to use the default."
read -rp "  COUNCILLOR_B_MODEL [claude-sonnet-4-6]: " councillor_b_model_input
COUNCILLOR_B_MODEL="${councillor_b_model_input:-claude-sonnet-4-6}"
log_info "Councillor B will use model: ${COUNCILLOR_B_MODEL}"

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

# ── Install Environment ───────────────────────────────────────────────────────
log_section "Installing Fuse IT Kiro Environment"

# Create required directories
for dir in "${KIRO_HOME}/steering" "${KIRO_HOME}/settings" "${KIRO_HOME}/hooks" \
           "${KIRO_HOME}/agents" "${KIRO_HOME}/audit" "${KIRO_HOME}/skills"; do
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
  # Usage: generate_server_entry <name> <runner> <package> [extra_args] [docker_image]
  # docker_image is only used when runner is docker or podman.
  # If docker_image is empty and runner is docker/podman, falls back to npx.
  local name="$1" runner="$2" package="$3" extra_args="${4:-}" docker_image="${5:-}"
  local args_json effective_runner="$runner"

  # Fall back to npx if no Docker image is available for this server
  if [[ "$runner" == "docker" || "$runner" == "podman" ]] && [[ -z "$docker_image" ]]; then
    log_warning "${name}: no Docker image available, falling back to npx"
    effective_runner="npx"
  fi

  case "$effective_runner" in
    npx)
      args_json="[\"--yes\", \"${package}\"${extra_args}]"
      printf '    "%s": {\n      "command": "npx",\n      "args": %s,\n      "env": { "FASTMCP_LOG_LEVEL": "ERROR" },\n      "disabled": false,\n      "autoApprove": []\n    }' \
        "$name" "$args_json"
      ;;
    uvx)
      args_json="[\"${package}\"${extra_args}]"
      printf '    "%s": {\n      "command": "uvx",\n      "args": %s,\n      "env": { "FASTMCP_LOG_LEVEL": "ERROR" },\n      "disabled": false,\n      "autoApprove": []\n    }' \
        "$name" "$args_json"
      ;;
    docker|podman)
      printf '    "%s": {\n      "command": "%s",\n      "args": ["run", "--rm", "-i", "%s"],\n      "env": { "FASTMCP_LOG_LEVEL": "ERROR" },\n      "disabled": false,\n      "autoApprove": []\n    }' \
        "$name" "$effective_runner" "$docker_image"
      ;;
  esac
}

MCP_ENTRIES=()
MCP_ENTRIES+=("$(generate_server_entry "context7" "$NODE_RUNNER" "@upstash/context7-mcp" "" "mcp/context7")")

if [[ "$ENABLE_AWS" == true ]]; then
  MCP_ENTRIES+=("$(generate_server_entry "aws-docs" "$NODE_RUNNER" "@aws/aws-documentation-mcp-server" "" "mcp/aws-documentation")")
fi

if [[ "$ENABLE_AZURE" == true ]]; then
  MCP_ENTRIES+=("$(generate_server_entry "azure" "$NODE_RUNNER" "@azure/mcp@latest" ", \"server\", \"start\"" "mcr.microsoft.com/azure-sdk/azure-mcp")")
fi

if [[ "$ENABLE_FIGMA" == true ]]; then
  MCP_ENTRIES+=("$(generate_server_entry "figma" "$NODE_RUNNER" "figma-developer-mcp" ", \"--stdio\"")")
fi

# Remote MCP servers — no local install required
# Exa: web search and code context (requires EXA_API_KEY)
if [[ -n "${EXA_API_KEY:-}" ]]; then
  MCP_ENTRIES+=("$(generate_remote_entry "exa" "https://mcp.exa.ai/mcp" "EXA_API_KEY")")
  log_success "Exa remote MCP enabled"
else
  log_warning "Exa MCP skipped — EXA_API_KEY not set"
fi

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

# Copy agent prompt files (.md) — these are the source of truth
for md in "${AGENTS_SRC}"/*.md; do
  cp "$md" "${KIRO_HOME}/agents/$(basename "$md")"
done

# Generate agent JSON configs from prompt files
# Each JSON references the .md file rather than inlining the prompt text.
generate_agent() {
  local name="$1"; shift
  local config="$1"; shift   # JSON object string with all agent config fields
  local prompt_path="${KIRO_HOME}/agents/${name}.md"
  if [[ ! -f "$prompt_path" ]]; then
    log_error "Missing prompt file: ${prompt_path}"
    INSTALL_ERRORS=$((INSTALL_ERRORS + 1))
    return 1
  fi
  echo "$config" | jq --arg p "file://${prompt_path}" '. + {prompt: $p}' \
    > "${KIRO_HOME}/agents/${name}.json"
  log_success "${name}"
}

AGENT_COUNT=0

generate_agent "product-designer" '{
  "name": "product-designer",
  "description": "Conducts a structured discovery conversation, delegates to spec-designer to produce a design spec, then hands off to the implementer to build it. Primary entry point for new feature development.",
  "welcomeMessage": "What would you like to build? Give me a brief description and I will help you flesh out the details.",
  "model": null,
  "tools": ["fs_read","fs_write","grep","glob","subagent"],
  "allowedTools": ["fs_read","grep","glob","subagent"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "file://.workbench/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "spec-designer" '{
  "name": "spec-designer",
  "description": "Software architect agent. Produces comprehensive design documents in .workbench/ as single or hierarchical specs. Extends existing specs rather than duplicating. Uses research subagent for unfamiliar domains.",
  "welcomeMessage": "What would you like me to design? Describe the library, system, or feature you have in mind.",
  "model": null,
  "tools": ["web_search","web_fetch","fs_read","fs_write","subagent","grep","glob"],
  "allowedTools": ["web_search","web_fetch","fs_read","grep","glob","subagent"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "implementer" '{
  "name": "implementer",
  "description": "Senior software engineer. Checks .workbench/ for existing specs before starting. For simple tasks implements directly; for moderate tasks spawns spec-designer; for complex tasks spawns research then spec-designer. Follows hierarchical spec dependency order. Enforces git branch workflow.",
  "welcomeMessage": "What would you like me to build?",
  "model": null,
  "tools": ["fs_read","fs_write","shell","grep","glob","code","web_search","web_fetch","subagent"],
  "allowedTools": ["fs_read","grep","glob","code","subagent"],
  "hooks": {
    "agentSpawn": [{"command": "git status --short && echo '---' && git branch --show-current"}]
  },
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "research" '{
  "name": "research",
  "description": "Deep-dives into topics via web search and synthesises findings into a structured markdown document in .workbench/. Includes sources with publication dates and flags conflicts between sources.",
  "welcomeMessage": "What topic would you like to research?",
  "model": null,
  "tools": ["web_search","web_fetch","fs_read","fs_write"],
  "allowedTools": ["web_search","web_fetch","fs_read","fs_write"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "councillor-a" '{
  "name": "councillor-a",
  "description": "Council Advisor A — read-only codebase analysis for multi-model consensus. Provides independent architectural and security perspective.",
  "welcomeMessage": "Provide the architectural or technical decision you want assessed, along with relevant context.",
  "model": "claude-opus-4-6",
  "tools": ["fs_read","grep","glob"],
  "allowedTools": ["fs_read","grep","glob"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "councillor-b" "$(jq -n \
  --arg model "${COUNCILLOR_B_MODEL}" \
  '{
    "name": "councillor-b",
    "description": "Council Advisor B — independent pragmatist perspective on developer experience, ecosystem health, cost, and incremental delivery.",
    "welcomeMessage": "Provide the architectural or technical decision you want assessed, along with relevant context.",
    "model": $model,
    "tools": ["fs_read","grep","glob"],
    "allowedTools": ["fs_read","grep","glob"],
    "hooks": {},
    "mcpServers": {},
    "useLegacyMcpJson": false,
    "resources": [
      "file://~/.kiro/steering/**/*.md",
      "file://.kiro/steering/**/*.md",
      "skill://~/.kiro/skills/*/SKILL.md",
      "skill://.kiro/skills/*/SKILL.md"
    ]
  }')" && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "councillor-c" '{
  "name": "councillor-c",
  "description": "Council Advisor C — devil'\''s advocate perspective. Identifies failure modes, threat models, and unvalidated assumptions.",
  "welcomeMessage": "Provide the architectural or technical decision you want assessed, along with relevant context.",
  "model": "claude-opus-4-6",
  "tools": ["fs_read","grep","glob"],
  "allowedTools": ["fs_read","grep","glob"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "council-master" '{
  "name": "council-master",
  "description": "Council Synthesis Engine — orchestrates councillor-a, councillor-b, and councillor-c as subagents and produces a single synthesised recommendation saved to .workbench/.",
  "welcomeMessage": "Describe the architectural or technical decision you need the council to evaluate. Include the specific question, relevant context, and any constraints.",
  "model": "claude-opus-4-6",
  "tools": ["fs_read","fs_write","grep","glob","subagent"],
  "allowedTools": ["fs_read","fs_write","grep","glob","subagent"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

# ── Implementation pipeline agents ───────────────────────────────────────────

generate_agent "code-supervisor" '{
  "name": "code-supervisor",
  "description": "Implementation orchestrator. Dispatches explorer, planner, developer, reviewer, simplifier, tester, and debugger in waves. Use for complex multi-file implementations. For simple tasks use implementer directly.",
  "welcomeMessage": "Describe what needs to be implemented. I will coordinate the specialist agents to get it done.",
  "model": null,
  "tools": ["fs_read","fs_write","grep","glob","subagent"],
  "allowedTools": ["fs_read","fs_write","grep","glob","subagent"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "file://.workbench/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "explorer" '{
  "name": "explorer",
  "description": "Codebase investigation specialist. Maps project structure, reads documentation, researches library patterns via Context7. Produces exploration-brief.md in .workbench/<task-name>/.",
  "welcomeMessage": "Provide the task name and a description of what needs to be built. I will investigate the codebase and produce an exploration brief.",
  "model": null,
  "tools": ["fs_read","shell","grep","glob","web_search","web_fetch"],
  "allowedTools": ["fs_read","shell","grep","glob","web_search","web_fetch"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "planner" '{
  "name": "planner",
  "description": "Execution planning specialist. Reads the exploration brief and produces a wave-based task plan with sub-tasks assigned to specific agents. Writes task.md and questions.md to .workbench/<task-name>/.",
  "welcomeMessage": "Provide the task name and paths to the exploration brief (and spec if available). I will produce a wave-based execution plan.",
  "model": null,
  "tools": ["fs_read","fs_write","grep","glob"],
  "allowedTools": ["fs_read","fs_write","grep","glob"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "developer" '{
  "name": "developer",
  "description": "Implementation specialist. Receives a bounded sub-task from the plan, reads the exploration brief and task plan, writes code, runs builds and tests, and produces dev-notes.md. Leaf agent — does not plan or orchestrate.",
  "welcomeMessage": "Provide the task name and my specific sub-task. I will read the plan and implement it.",
  "model": null,
  "tools": ["fs_read","fs_write","shell","grep","glob","code","web_search","web_fetch"],
  "allowedTools": ["fs_read","fs_write","shell","grep","glob","code","web_search","web_fetch"],
  "hooks": {
    "agentSpawn": [{"command": "git status --short && echo '"'"'---'"'"' && git branch --show-current"}]
  },
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "reviewer" '{
  "name": "reviewer",
  "description": "Staff Engineer code reviewer. Reads exploration brief, task plan, dev-notes, and source files. Produces severity-categorised review.md (Critical / Important / Suggestion). Does not modify code.",
  "welcomeMessage": "Provide the task name. I will review the implemented code against the plan and project conventions.",
  "model": null,
  "tools": ["fs_read","fs_write","grep","glob"],
  "allowedTools": ["fs_read","fs_write","grep","glob"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "simplifier" '{
  "name": "simplifier",
  "description": "Code refinement specialist. Improves clarity, naming, and consistency of recently implemented code without changing behaviour. Uses Git MCP to identify changed files. Produces simplifier-notes.md.",
  "welcomeMessage": "Provide the task name. I will refine the recently implemented code for clarity and consistency.",
  "model": null,
  "tools": ["fs_read","fs_write","shell","grep","glob"],
  "allowedTools": ["fs_read","fs_write","shell","grep","glob"],
  "hooks": {},
  "mcpServers": {
    "git": {
      "type": "stdio",
      "command": "uvx",
      "args": ["mcp-server-git"],
      "env": {"GIT_CONFIG_GLOBAL": "/dev/null"}
    }
  },
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "tester" '{
  "name": "tester",
  "description": "QA Engineer. Designs and writes tests for implemented code, analyses coverage gaps, and verifies behaviour. Follows the testing framework and patterns already in the project. Produces test-notes.md.",
  "welcomeMessage": "Provide the task name. I will write tests for the implemented code.",
  "model": null,
  "tools": ["fs_read","fs_write","shell","grep","glob"],
  "allowedTools": ["fs_read","fs_write","shell","grep","glob"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "debugger" '{
  "name": "debugger",
  "description": "Bug investigation specialist. Traces code, reproduces issues, and confirms root causes with certainty. Produces feedback-investigation.md with file paths and line numbers. Never modifies source code.",
  "welcomeMessage": "Provide the task name and a description of the issue. I will investigate and confirm the root cause.",
  "model": null,
  "tools": ["fs_read","shell","grep","glob"],
  "allowedTools": ["fs_read","shell","grep","glob"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "librarian" '{
  "name": "librarian",
  "description": "Library documentation and API research specialist. Looks up official docs via Context7, supplements with web search. Provides evidence-based answers with source attribution. Produces librarian-research.md.",
  "welcomeMessage": "What library, framework, or API do you need documentation on? Include the version if you know it.",
  "model": null,
  "tools": ["fs_read","fs_write","web_search","web_fetch","grep","glob"],
  "allowedTools": ["fs_read","fs_write","web_search","web_fetch","grep","glob"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

generate_agent "researcher" '{
  "name": "researcher",
  "description": "Academic and technical research specialist. Finds, filters, and explains research papers and in-depth technical material using the Feynman technique. Flags source conflicts and outdated information.",
  "welcomeMessage": "What topic would you like me to research? I will find authoritative sources and explain the key findings clearly.",
  "model": null,
  "tools": ["fs_read","fs_write","web_search","web_fetch"],
  "allowedTools": ["fs_read","fs_write","web_search","web_fetch"],
  "hooks": {},
  "mcpServers": {},
  "useLegacyMcpJson": false,
  "resources": [
    "file://~/.kiro/steering/**/*.md",
    "file://.kiro/steering/**/*.md",
    "skill://~/.kiro/skills/*/SKILL.md",
    "skill://.kiro/skills/*/SKILL.md"
  ]
}' && AGENT_COUNT=$((AGENT_COUNT + 1))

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
echo -e "  ${BOLD}Skills installed:${NC}       ${SKILL_COUNT}"
echo -e "  ${BOLD}Steering documents:${NC}     ${STEERING_COUNT}"
echo -e "  ${BOLD}MCP config written:${NC}     ${MCP_DST}"
echo -e "  ${BOLD}Node.js MCP runner:${NC}     ${NODE_RUNNER}"
echo -e "  ${BOLD}Python MCP runner:${NC}      ${PYTHON_RUNNER}"
echo -e "  ${BOLD}AWS tooling:${NC}            ${ENABLE_AWS}"
echo -e "  ${BOLD}Azure tooling:${NC}          ${ENABLE_AZURE}"
echo -e "  ${BOLD}Figma integration:${NC}      ${ENABLE_FIGMA}"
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
echo -e "     ${BOLD}kiro agent run product-designer \"I want to build something\"${NC}"
log_blank
echo -e "  4. To add the hooks and steering to a project:"
echo -e "     ${BOLD}mkdir -p /path/to/your/project/.kiro${NC}"
echo -e "     ${BOLD}cp -r ${REPO_SRC}/{steering,hooks,settings} /path/to/your/project/.kiro/${NC}"
log_blank
echo -e "  5. For AWS projects, copy the mcp.json to your project root:"
echo -e "     ${BOLD}cp ${KIRO_HOME}/settings/mcp.json /path/to/your/project/.kiro/settings/mcp.json${NC}"
log_blank
echo -e "  For the full setup guide, see the Fuse IT Kiro Environment Specification."
log_blank
