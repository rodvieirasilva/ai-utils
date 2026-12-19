#!/usr/bin/env bash
# Install ai-memory lifecycle hooks (automatic capture) into the local agents.
#
# Hooks are the capture half of ai-memory: the agent calls them on session
# start/end, prompts and tool use, and they post to the ai-memory server that
# runs on the phone. The MCP half is installed by install-mcp.sh.
#
# Supported here (as each agent supports):
#   OpenCode     ai-memory install-hooks --agent open-code
#   Antigravity  ai-memory install-hooks --agent antigravity-cli
#   PicoClaw     no hook support - MCP + skills only (install-mcp.sh)
#
# Requires the ai-memory CLI (a util, not a service) on PATH. The server URL
# defaults to the homelab server on the phone and the bearer token is read from
# the phone when it is not in the environment.
#
# Usage: ./scripts/install-hooks.sh

set -euo pipefail

PICO_SSH="${PICO_SSH:-root@192.168.15.188}"
SERVER_URL="${AI_MEMORY_SERVER_URL:-http://memory.home.arpa}"
HOOKS_DIR="${AI_MEMORY_HOOKS_DIR:-}"

log() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }

pico_ssh() { ssh -o BatchMode=yes -o ConnectTimeout=5 "$PICO_SSH" "$@"; }
pico_reachable() { pico_ssh true >/dev/null 2>&1; }

if ! command -v ai-memory >/dev/null 2>&1; then
	warn "ai-memory CLI not found on PATH - install it first (it is a util, not a service)"
	exit 0
fi

TOKEN="${AI_MEMORY_MCP_TOKEN:-}"
if [[ -z "$TOKEN" ]] && pico_reachable; then
	TOKEN="$(pico_ssh 'cat /data/adb/ai-memory/data/auth-tokens/default 2>/dev/null' || true)"
fi
ARGS=(--server-url "$SERVER_URL")
[[ -n "$TOKEN" ]] && ARGS+=(--auth-token "$TOKEN")

log "installing ai-memory hooks (server: $SERVER_URL)"
ai-memory install-hooks --agent open-code --apply "${ARGS[@]}"
if [[ -n "$HOOKS_DIR" ]]; then
	ai-memory install-hooks --agent antigravity-cli --apply "${ARGS[@]}" --hooks-dir "$HOOKS_DIR"
else
	ai-memory install-hooks --agent antigravity-cli --apply "${ARGS[@]}"
fi

log "pico: no hook support in ai-memory - MCP and skills only (see install-mcp.sh)"
log "done - start new agent sessions so they load the hooks"
