#!/usr/bin/env bash
# =============================================================================
# Fuse IT Kiro Environment — Interactive Installer
# =============================================================================
# One-command setup for the complete Fuse IT Kiro agentic development
# environment. Detects your OS, checks prerequisites, clones the config
# repository, and walks you through an interactive setup.
#
# Usage (copy and paste into your terminal):
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Fuse-IT-South/kiro_base/main/install.sh)"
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
REPO_URL="git@github.com:Fuse-IT-South/kiro_base.git"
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
echo -e "  Detected OS: ${BOLD}${OS}${NC}"
echo -e "  Install path: ${BOLD}${KIRO_HOME}${NC}"
echo ""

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

check_command "git"    "Git"     "See https://git-scm.com/downloads"
check_command "node"   "Node.js" "Install via nvm: curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash"
check_command "jq"     "jq"      "macOS: brew install jq | Linux: apt install jq | Windows: winget install jqlang.jq"

# Node version check
if command -v node &>/dev/null; then
  NODE_VER=$(node --version | sed 's/v//' | cut -d. -f1)
  if [[ "$NODE_VER" -lt 20 ]]; then
    log_error "Node.js 20+ required (found v${NODE_VER}). Run: nvm install 20 && nvm use 20"
    ERRORS=$((ERRORS + 1))
  else
    log_success "Node.js v${NODE_VER} meets requirement (>=20)"
  fi
fi

if [[ "$ERRORS" -gt 0 ]]; then
  log_blank
  log_error "Fix the above before continuing. Then re-run this installer."
  exit 1
fi

# ── Clone or Update Repository ────────────────────────────────────────────────
log_section "Kiro Config Repository"

if [[ -d "${KIRO_HOME}/.git" ]]; then
  log_info "Repository already exists at ${KIRO_HOME} — pulling latest changes..."
  git -C "${KIRO_HOME}" pull --ff-only && log_success "Repository updated"
else
  if [[ -d "${KIRO_HOME}" ]]; then
    log_warning "${KIRO_HOME} exists but is not a git repo. Backing it up..."
    mv "${KIRO_HOME}" "${KIRO_HOME}.backup.$(date +%Y%m%d%H%M%S)"
    log_success "Backed up to ${KIRO_HOME}.backup.*"
  fi
  log_info "Cloning kiro_base repository to ${KIRO_HOME}..."
  git clone "${REPO_URL}" "${KIRO_HOME}"
  log_success "Repository cloned"
fi

SCRIPT_DIR="${KIRO_HOME}"

# ── MCP Runtime Selection ─────────────────────────────────────────────────────
log_section "MCP Server Runtime Configuration"

echo -e "MCP servers power Kiro's tool integrations. They can be run in different"
echo -e "ways depending on what you have installed."
log_blank

# Node.js runtime
log_prompt "How should Node.js-based MCP servers be launched?"
echo "  1) npx   — run on demand, no global install required ${BOLD}(recommended)${NC}"
echo "  2) npm   — install globally with npm install -g"
echo "  3) Docker — run each server in a container"
echo "  4) Podman — run each server in a rootless container"
log_blank
read -rp "  Enter choice [1-4, default 1]: " node_choice
node_choice="${node_choice:-1}"

case "$node_choice" in
  1) NODE_RUNNER="npx"    ; log_success "Node.js MCP servers will use npx" ;;
  2) NODE_RUNNER="npm"    ; log_success "Node.js MCP servers will use npm global" ;;
  3) NODE_RUNNER="docker" ; log_success "Node.js MCP servers will use Docker" ;;
  4) NODE_RUNNER="podman" ; log_success "Node.js MCP servers will use Podman" ;;
  *) NODE_RUNNER="npx"    ; log_warning "Invalid choice — defaulting to npx" ;;
esac

log_blank

# Python runtime
log_prompt "How should Python-based MCP servers be launched?"
echo "  1) uvx    — run with uv, no virtual env required ${BOLD}(recommended)${NC}"
echo "  2) Docker — run each server in a container"
echo "  3) Podman — run each server in a rootless container"
log_blank
read -rp "  Enter choice [1-3, default 1]: " python_choice
python_choice="${python_choice:-1}"

case "$python_choice" in
  1) PYTHON_RUNNER="uvx"    ; log_success "Python MCP servers will use uvx"
     check_command "uvx" "uvx" "curl -LsSf https://astral.sh/uv/install.sh | sh" || true ;;
  2) PYTHON_RUNNER="docker" ; log_success "Python MCP servers will use Docker"
     check_command "docker" "Docker" "See https://docs.docker.com/get-docker/" || true ;;
  3) PYTHON_RUNNER="podman" ; log_success "Python MCP servers will use Podman"
     check_command "podman" "Podman" "See https://podman.io/getting-started/installation" || true ;;
  *) PYTHON_RUNNER="uvx"    ; log_warning "Invalid choice — defaulting to uvx" ;;
esac

# ── Optional Components ───────────────────────────────────────────────────────
log_section "Optional Components"

echo -e "Select which optional components to enable for this machine."
echo -e "You can enable project-specific ones later per project."
log_blank

prompt_yesno() {
  local question="$1" default="${2:-n}"
  local prompt_str
  [[ "$default" == "y" ]] && prompt_str="[Y/n]" || prompt_str="[y/N]"
  read -rp "  ${question} ${prompt_str}: " answer
  answer="${answer:-$default}"
  [[ "${answer,,}" == "y" ]]
}

ENABLE_AWS=false
ENABLE_AZURE=false
ENABLE_FIGMA=false
ENABLE_COUNCIL=false

prompt_yesno "Enable AWS tooling? (aws-mcp, aws-cdk skill, terraform-aws skill)" "n" && ENABLE_AWS=true
prompt_yesno "Enable Azure tooling? (azure-mcp, terraform-azure skill)" "n"          && ENABLE_AZURE=true
prompt_yesno "Enable Figma integration? (figma-developer-mcp, designer agent)" "n"   && ENABLE_FIGMA=true
prompt_yesno "Enable council agents? (councillor-a/b/c, council-master)" "y"         && ENABLE_COUNCIL=true

# ── API Keys ──────────────────────────────────────────────────────────────────
log_section "API Keys & Credentials"

# Exa API Key
log_blank
log_prompt "Exa API Key (for web-search and get-code-context skills)"
echo "  Get a free key at https://exa.ai — leave blank to configure later."
read -rp "  EXA_API_KEY: " exa_key

if [[ -n "$exa_key" ]]; then
  SHELL_RC="${HOME}/.zshrc"
  [[ "$SHELL" == *"bash"* ]] && SHELL_RC="${HOME}/.bashrc"
  if ! grep -q "EXA_API_KEY" "$SHELL_RC" 2>/dev/null; then
    echo "export EXA_API_KEY=\"${exa_key}\"" >> "$SHELL_RC"
    log_success "EXA_API_KEY added to ${SHELL_RC}"
  else
    log_info "EXA_API_KEY already in ${SHELL_RC} — skipping"
  fi
  export EXA_API_KEY="$exa_key"
fi

# Figma API Token
if [[ "$ENABLE_FIGMA" == true ]]; then
  log_blank
  log_prompt "Figma API Token (for the designer agent)"
  echo "  Get from Figma → Account → Personal Access Tokens — leave blank to configure later."
  read -rp "  FIGMA_API_TOKEN: " figma_key
  if [[ -n "$figma_key" ]]; then
    SHELL_RC="${HOME}/.zshrc"
    [[ "$SHELL" == *"bash"* ]] && SHELL_RC="${HOME}/.bashrc"
    if ! grep -q "FIGMA_API_TOKEN" "$SHELL_RC" 2>/dev/null; then
      echo "export FIGMA_API_TOKEN=\"${figma_key}\"" >> "$SHELL_RC"
      log_success "FIGMA_API_TOKEN added to ${SHELL_RC}"
    fi
    export FIGMA_API_TOKEN="$figma_key"
  fi
fi

# AWS Profile
if [[ "$ENABLE_AWS" == true ]]; then
  log_blank
  log_prompt "AWS Configuration"
  if command -v aws &>/dev/null; then
    if aws sts get-caller-identity --profile fuseit &>/dev/null 2>&1; then
      log_success "AWS 'fuseit' profile already configured"
    else
      log_info "AWS CLI found but 'fuseit' profile not configured."
      read -rp "  Configure now? [y/N]: " aws_configure
      if [[ "${aws_configure,,}" == "y" ]]; then
        aws configure --profile fuseit
      else
        log_warning "Run 'aws configure --profile fuseit' before using AWS-based agents."
      fi
    fi
  else
    log_warning "AWS CLI not installed. Install from https://aws.amazon.com/cli/ then run 'aws configure --profile fuseit'."
  fi
fi

# ── Install Environment ───────────────────────────────────────────────────────
log_section "Installing Fuse IT Kiro Environment"

# Create directories
for dir in "${KIRO_HOME}/steering" "${KIRO_HOME}/settings" "${KIRO_HOME}/hooks" \
           "${KIRO_HOME}/agents" "${KIRO_HOME}/audit" "${KIRO_HOME}/skills"; do
  mkdir -p "$dir"
  log_success "Directory: $dir"
done

INSTALL_ERRORS=0

# Install steering documents
log_blank; log_info "Installing steering documents..."
MANDATORY_STEERING=("security.md" "git-conventions.md" "testing.md" "tech-stack.md")
OPTIONAL_STEERING=("code-style.md" "api-design.md" "observability.md")
[[ "$ENABLE_AWS" == true ]]   && OPTIONAL_STEERING+=("aws-patterns.md")
[[ "$ENABLE_AZURE" == true ]] && OPTIONAL_STEERING+=("azure-patterns.md")

for doc in "${MANDATORY_STEERING[@]}"; do
  src="${SCRIPT_DIR}/steering/${doc}"
  if [[ -f "$src" ]]; then
    cp "$src" "${KIRO_HOME}/steering/${doc}"
    log_success "[MANDATORY] ${doc}"
  else
    log_error "Missing: ${src}"; INSTALL_ERRORS=$((INSTALL_ERRORS + 1))
  fi
done

for doc in "${OPTIONAL_STEERING[@]}"; do
  src="${SCRIPT_DIR}/steering/${doc}"
  [[ -f "$src" ]] && cp "$src" "${KIRO_HOME}/steering/${doc}" && log_success "[OPTIONAL]  ${doc}"
done

# Generate MCP configuration
log_blank; log_info "Generating MCP configuration..."
MCP_DST="${KIRO_HOME}/settings/mcp.json"
[[ -f "$MCP_DST" ]] && cp "$MCP_DST" "${MCP_DST}.backup.$(date +%Y%m%d%H%M%S)" && log_info "Backed up existing mcp.json"

python3 "${SCRIPT_DIR}/scripts/generate-mcp.py" \
  --node-runner "$NODE_RUNNER" \
  --python-runner "$PYTHON_RUNNER" \
  --enable-aws "$ENABLE_AWS" \
  --enable-azure "$ENABLE_AZURE" \
  --enable-figma "$ENABLE_FIGMA" \
  --output "$MCP_DST" && log_success "mcp.json generated"

# Install hooks
log_blank; log_info "Installing hooks..."
MANDATORY_HOOKS=("locale.sh" "security-guard.sh" "popia-scan.sh" "audit-log.sh")
OPTIONAL_HOOKS=("rtk-rewrite.sh" "phase-reminder.sh" "cmux-notify.sh")
[[ "$ENABLE_AWS" == true ]] && OPTIONAL_HOOKS+=("cost-tag-check.sh")

for hook in "${MANDATORY_HOOKS[@]}"; do
  src="${SCRIPT_DIR}/hooks/${hook}"
  if [[ -f "$src" ]]; then
    cp "$src" "${KIRO_HOME}/hooks/${hook}"
    chmod +x "${KIRO_HOME}/hooks/${hook}"
    log_success "[MANDATORY] ${hook}"
  else
    log_error "Missing: ${src}"; INSTALL_ERRORS=$((INSTALL_ERRORS + 1))
  fi
done

for hook in "${OPTIONAL_HOOKS[@]}"; do
  src="${SCRIPT_DIR}/hooks/${hook}"
  if [[ -f "$src" ]]; then
    cp "$src" "${KIRO_HOME}/hooks/${hook}"
    chmod +x "${KIRO_HOME}/hooks/${hook}"
    log_success "[OPTIONAL]  ${hook}"
  fi
done

# Install skills
log_blank; log_info "Installing skills..."
MANDATORY_SKILLS=("github-actions" "security-patterns" "docker-best-practices")
[[ "$ENABLE_AWS" == true ]]   && MANDATORY_SKILLS+=("aws-cdk" "terraform-aws")
[[ "$ENABLE_AZURE" == true ]] && MANDATORY_SKILLS+=("terraform-azure")

for skill in "${MANDATORY_SKILLS[@]}"; do
  src="${SCRIPT_DIR}/skills/${skill}"
  if [[ -d "$src" ]]; then
    cp -r "$src" "${KIRO_HOME}/skills/${skill}"
    log_success "[MANDATORY] ${skill}"
  else
    log_error "Missing: ${src}"; INSTALL_ERRORS=$((INSTALL_ERRORS + 1))
  fi
done

# Install agents
log_blank; log_info "Installing agent definitions..."
CORE_AGENTS=("product-designer" "spec-designer" "implementer" "research"
             "reviewer" "tester" "debugger" "explorer"
             "simplifier" "designer" "librarian")
[[ "$ENABLE_COUNCIL" == true ]] && CORE_AGENTS+=("councillor-a" "councillor-b" "councillor-c" "council-master")

AGENT_COUNT=0
for agent in "${CORE_AGENTS[@]}"; do
  src="${SCRIPT_DIR}/agents/${agent}.json"
  if [[ -f "$src" ]]; then
    if jq empty "$src" 2>/dev/null; then
      cp "$src" "${KIRO_HOME}/agents/${agent}.json"
      log_success "${agent}.json"
      AGENT_COUNT=$((AGENT_COUNT + 1))
    else
      log_error "Invalid JSON: ${src}"; INSTALL_ERRORS=$((INSTALL_ERRORS + 1))
    fi
  else
    log_error "Missing: ${src}"; INSTALL_ERRORS=$((INSTALL_ERRORS + 1))
  fi
done

# ── Summary ───────────────────────────────────────────────────────────────────
log_section "Installation Summary"

STEERING_COUNT=$(ls "${KIRO_HOME}/steering/" 2>/dev/null | wc -l | tr -d ' ')
HOOK_COUNT=$(ls "${KIRO_HOME}/hooks/" 2>/dev/null | wc -l | tr -d ' ')
SKILL_COUNT=$(ls "${KIRO_HOME}/skills/" 2>/dev/null | wc -l | tr -d ' ')

echo -e "  ${BOLD}Agents installed:${NC}            ${AGENT_COUNT}"
echo -e "  ${BOLD}Hooks installed:${NC}             ${HOOK_COUNT}"
echo -e "  ${BOLD}Steering documents:${NC}          ${STEERING_COUNT}"
echo -e "  ${BOLD}Skills installed:${NC}            ${SKILL_COUNT}"
echo -e "  ${BOLD}Node.js MCP runner:${NC}          ${NODE_RUNNER}"
echo -e "  ${BOLD}Python MCP runner:${NC}           ${PYTHON_RUNNER}"
echo -e "  ${BOLD}AWS tooling:${NC}                 ${ENABLE_AWS}"
echo -e "  ${BOLD}Azure tooling:${NC}               ${ENABLE_AZURE}"
echo -e "  ${BOLD}Figma integration:${NC}           ${ENABLE_FIGMA}"
echo -e "  ${BOLD}Council agents:${NC}              ${ENABLE_COUNCIL}"
log_blank

if [[ "$INSTALL_ERRORS" -gt 0 ]]; then
  log_error "${INSTALL_ERRORS} error(s) occurred. Review output above before proceeding."
else
  log_success "Installation complete."
fi

# ── Next Steps ────────────────────────────────────────────────────────────────
log_section "Next Steps"

echo -e "  1. Reload your shell to pick up any new environment variables:"
echo -e "     ${BOLD}source ~/.zshrc${NC}   (or ~/.bashrc on Linux)"
log_blank
echo -e "  2. Install Kiro:"
echo -e "     IDE:  Download from ${BOLD}https://kiro.dev/downloads${NC}"
echo -e "     CLI:  ${BOLD}curl -fsSL https://kiro.dev/install.sh | sh${NC}"
log_blank
echo -e "  3. For AWS projects, enable aws-mcp per project:"
echo -e "     Create ${BOLD}.kiro/settings/mcp.json${NC} in your project root"
log_blank
echo -e "  4. Verify the CLI installation:"
echo -e "     ${BOLD}kiro agent list${NC}"
echo -e "     ${BOLD}kiro agent run spec-designer \"List the agents available to me\"${NC}"
log_blank
echo -e "  For the full setup guide, see the Fuse IT Kiro Environment Specification."
log_blank
