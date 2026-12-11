#!/usr/bin/env bash
# Install the telegram MCP server into OpenCode and Antigravity.
#
# - adds or replaces the entry named "telegram" - running it again never
#   duplicates the entry
# - all other MCP servers in the configs are left untouched
# - uses each tool's own CLI (opencode mcp add / agy mcp add)
#
# Token: TELEGRAM_MCP_HTTP_TOKEN from the environment, or read from
# ~/dev/setup-motg8power/.env when present.
#
# Usage: ./scripts/install-mcp-telegram.sh [URL] [TOKEN]

set -euo pipefail

URL="${1:-http://telegram.home.arpa/mcp}"
TOKEN="${2:-${TELEGRAM_MCP_HTTP_TOKEN:-}}"
ENV_FILE="$HOME/dev/setup-motg8power/.env"
NAME=telegram

log() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }

if [[ -z "$TOKEN" && -f "$ENV_FILE" ]]; then
	TOKEN="$(
		set -a
		# shellcheck disable=SC1090,SC1091
		source "$ENV_FILE"
		set +a
		printf '%s' "${TELEGRAM_MCP_HTTP_TOKEN:-}"
	)"
fi

if [[ -z "$TOKEN" && -f "$HOME/.credentials" ]]; then
	TOKEN="$(
		set -a
		# shellcheck disable=SC1090,SC1091
		source "$HOME/.credentials"
		set +a
		printf '%s' "${TELEGRAM_MCP_HTTP_TOKEN:-}"
	)"
fi
[[ -n "$TOKEN" ]] || {
	echo "missing token: pass it as the second argument or set TELEGRAM_MCP_HTTP_TOKEN" >&2
	exit 1
}

# --- OpenCode ---------------------------------------------------------------
if command -v opencode >/dev/null 2>&1; then
	log "opencode: adding/updating MCP '$NAME'"
	opencode mcp add "$NAME" --global --url "$URL" \
		--header "Authorization=Bearer $TOKEN" >/dev/null
else
	warn "opencode not found - skipping"
fi

# --- Antigravity ------------------------------------------------------------
if command -v agy >/dev/null 2>&1; then
	log "antigravity: adding/updating MCP '$NAME'"
	agy mcp add --header "Authorization: Bearer $TOKEN" "$NAME" "$URL" >/dev/null
else
	warn "agy (antigravity) not found - skipping"
fi

log "done - '$NAME' added or replaced, other MCP servers kept"
