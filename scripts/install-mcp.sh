#!/usr/bin/env bash
# Install every MCP server this repo knows about into OpenCode and Antigravity.
#
# - adds or replaces the entry by name - running it again never duplicates it
# - all other MCP servers in the configs are left untouched
# - uses each tool's own CLI (opencode mcp add / agy mcp add)
#
# Servers:
#   telegram    ${TELEGRAM_MCP_URL:-http://telegram.home.arpa/mcp}      token: TELEGRAM_MCP_HTTP_TOKEN
#   mymessages  ${MYMESSAGES_MCP_URL:-http://mymessages.home.arpa/v1/mcp} token: MYMESSAGES_MCP_TOKEN
#               (optional, only if the mymessages server is configured with auth)
#
# URLs and tokens come from the environment (your shell loads ~/.credentials);
# ~/dev/setup-motg8power/.env and ~/.credentials are read once as a fallback
# only when a variable is missing. The defaults are the homelab addresses.
#
# Usage: ./scripts/install-mcp.sh

set -euo pipefail

ENV_FILE="$HOME/dev/setup-motg8power/.env"
CREDENTIALS_FILE="$HOME/.credentials"

log() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }

# The env vars are normally already exported by the shell (it loads
# ~/.credentials at startup). Only when one is missing do we read the env files
# - once - and the values already set in the environment always win.
load_env_files() {
	local file
	local tg="${TELEGRAM_MCP_HTTP_TOKEN:-}" mm="${MYMESSAGES_MCP_TOKEN:-}"
	for file in "$ENV_FILE" "$CREDENTIALS_FILE"; do
		[[ -f "$file" ]] || continue
		set -a
		# shellcheck disable=SC1090,SC1091
		source "$file"
		set +a
	done
	[[ -n "$tg" ]] && TELEGRAM_MCP_HTTP_TOKEN="$tg"
	[[ -n "$mm" ]] && MYMESSAGES_MCP_TOKEN="$mm"
	return 0
}

# install <name> <url> [token]
install() {
	local name="$1" url="$2" token="${3:-}"

	if command -v opencode >/dev/null 2>&1; then
		log "opencode: adding/updating MCP '$name'"
		if [[ -n "$token" ]]; then
			opencode mcp add "$name" --global --url "$url" \
				--header "Authorization=Bearer $token" >/dev/null
		else
			opencode mcp add "$name" --global --url "$url" >/dev/null
		fi
	else
		warn "opencode not found - skipping"
	fi

	if command -v agy >/dev/null 2>&1; then
		log "antigravity: adding/updating MCP '$name'"
		if [[ -n "$token" ]]; then
			agy mcp add --header "Authorization: Bearer $token" "$name" "$url" >/dev/null
		else
			agy mcp add "$name" "$url" >/dev/null
		fi
	else
		warn "agy (antigravity) not found - skipping"
	fi
}

# --- telegram ---------------------------------------------------------------
if [[ -z "${TELEGRAM_MCP_HTTP_TOKEN:-}" || -z "${MYMESSAGES_MCP_TOKEN:-}" ]]; then
	load_env_files
fi
TELEGRAM_TOKEN="${TELEGRAM_MCP_HTTP_TOKEN:-}"
if [[ -n "$TELEGRAM_TOKEN" ]]; then
	install telegram "${TELEGRAM_MCP_URL:-http://telegram.home.arpa/mcp}" "$TELEGRAM_TOKEN"
else
	warn "telegram: missing token TELEGRAM_MCP_HTTP_TOKEN - skipped"
fi

# --- mymessages -------------------------------------------------------------
# Read-only vault MCP at http://mymessages.home.arpa/v1/mcp (no auth by default).
MYMESSAGES_TOKEN="${MYMESSAGES_MCP_TOKEN:-}"
install mymessages "${MYMESSAGES_MCP_URL:-http://mymessages.home.arpa/v1/mcp}" "$MYMESSAGES_TOKEN"

log "done - MCP servers added or replaced, other servers kept"
