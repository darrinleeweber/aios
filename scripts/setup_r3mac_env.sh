#!/usr/bin/env bash
# ==============================================================================
# setup_r3mac_env.sh — r3mac Learner Hub & OpenCode MCP Environment Setup
# ==============================================================================
# Provisions ~/.config/opencode/opencode.json from the canonical manifest's
# mcp_servers catalog, optionally pre-caches MCP packages, and optionally
# installs Homebrew + Node.js on macOS.
#
# Usage:
#   ./scripts/setup_r3mac_env.sh                 # configure + pre-cache (no installs)
#   ./scripts/setup_r3mac_env.sh --dry-run       # preview actions only
#   ./scripts/setup_r3mac_env.sh --install-deps   # also install Homebrew / Node.js
#   ./scripts/setup_r3mac_env.sh --no-cache       # skip npx pre-caching
#
# Safety: existing ~/.config/opencode/opencode.json is backed up before writing.
# ==============================================================================

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MANIFEST="$REPO_ROOT/scripts/r3mac_manifest.json"
CONFIG_DIR="$HOME/.config/opencode"
CONFIG_FILE="$CONFIG_DIR/opencode.json"

INSTALL_DEPS=false
DRY_RUN=false
NO_CACHE=false

for arg in "$@"; do
    case "$arg" in
        --install-deps) INSTALL_DEPS=true ;;
        --dry-run)      DRY_RUN=true ;;
        --no-cache)     NO_CACHE=true ;;
        --help|-h)
            echo "Usage: $0 [--install-deps] [--dry-run] [--no-cache]"
            echo "  --install-deps  Install Homebrew and Node.js if missing (opt-in)"
            echo "  --dry-run       Preview actions without changing the system"
            echo "  --no-cache      Skip npx package pre-caching"
            exit 0
            ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

info()  { printf "\033[34m[INFO]\033[0m %s\n" "$1"; }
ok()    { printf "\033[32m[OK]\033[0m %s\n" "$1"; }
warn()  { printf "\033[33m[WARN]\033[0m %s\n" "$1"; }
error() { printf "\033[31m[ERROR]\033[0m %s\n" "$1"; exit 1; }

run() {
    if $DRY_RUN; then
        info "[dry-run] $*"
    else
        "$@"
    fi
}

info "Starting r3mac Learner Hub environment setup..."

# 1. Verify canonical manifest exists
[[ -f "$MANIFEST" ]] || error "Canonical manifest not found: $MANIFEST"

# 2. Install prerequisites only when explicitly requested
if $INSTALL_DEPS; then
    if ! command -v brew &>/dev/null; then
        warn "Homebrew not found — installing (requires interactive confirmation)..."
        run /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    else
        ok "Homebrew is already installed."
    fi

    if ! command -v node &>/dev/null || ! command -v npm &>/dev/null; then
        info "Installing Node.js via Homebrew..."
        run brew install node
    else
        ok "Node.js ($(node -v)) and npm ($(npm -v)) are available."
    fi
else
    info "Skipping dependency installation (pass --install-deps to enable)."
fi

# 3. Generate OpenCode MCP config from canonical manifest
CONFIG_JSON="$(python3 - "$MANIFEST" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
servers = {}
for key, spec in m.get("mcp_servers", {}).items():
    pkg = spec.get("package", key)
    # Map manifest key to safe config name
    name = key.replace("@", "").replace("/", "-")
    servers[name] = {
        "type": "local",
        "command": ["npx", "-y", pkg],
    }
config = {
    "$schema": "https://opencode.ai/config.json",
    "instructions": ["AGENTS.md"],
    "mcp": {"servers": servers},
}
print(json.dumps(config, indent=2))
PY
)" || error "Failed to generate OpenCode config from manifest"

# 4. Backup and write global config
if $DRY_RUN; then
    info "[dry-run] would write $CONFIG_FILE:"
    echo "$CONFIG_JSON"
else
    mkdir -p "$CONFIG_DIR"
    if [[ -f "$CONFIG_FILE" ]]; then
        BACKUP="$CONFIG_FILE.bak.$(date +%Y%m%d%H%M%S)"
        cp "$CONFIG_FILE" "$BACKUP"
        ok "Backed up existing config to $BACKUP"
    fi
    echo "$CONFIG_JSON" > "$CONFIG_FILE"
    ok "OpenCode MCP configuration written to $CONFIG_FILE"
fi

# 5. Pre-cache MCP packages (optional, never fatal)
if ! $NO_CACHE; then
    if ! command -v npx &>/dev/null; then
        warn "npx not available — skipping MCP package pre-caching."
    else
        info "Pre-caching MCP packages via npx..."
        while IFS= read -r pkg; do
            [[ -z "$pkg" ]] && continue
            if $DRY_RUN; then
                info "[dry-run] npx -y \"$pkg\" --help"
            elif npx -y "$pkg" --help &>/dev/null; then
                ok "Cached $pkg"
            else
                warn "Could not pre-cache $pkg (package may not support --help; continuing)"
            fi
        done < <(python3 -c "
import json,sys
m=json.load(open('$MANIFEST'))
for v in m.get('mcp_servers',{}).values(): print(v.get('package',''))
")
    fi
fi

# 6. Verify OpenCode CLI if present
if command -v opencode &>/dev/null; then
    info "Registered MCP servers (opencode mcp list):"
    run opencode mcp list || true
else
    warn "OpenCode CLI not in PATH — config will be picked up by the desktop app."
fi

ok "r3mac Learner Hub environment setup complete!"
