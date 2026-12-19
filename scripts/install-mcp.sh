#!/usr/bin/env bash
# Install every MCP server this repo knows about into OpenCode, Antigravity and PicoClaw.
#
# - adds or replaces the entry by name - running it again never duplicates it
# - all other MCP servers in the configs are left untouched
# - uses each tool's own CLI (opencode mcp add / agy mcp add / picoclaw mcp add)
#
# Servers:
#   telegram    ${TELEGRAM_MCP_URL:-http://telegram.home.arpa/mcp}      token: TELEGRAM_MCP_HTTP_TOKEN
#   mymessages  ${MYMESSAGES_MCP_URL:-http://mymessages.home.arpa/v1/mcp} token: MYMESSAGES_MCP_TOKEN
#               (optional, only if the mymessages server is configured with auth)
#   dagu        ${DAGU_MCP_URL:-http://dagu.home.arpa/mcp}              token: DAGU_MCP_TOKEN (optional)
#   process-compose-webui ${PC_WEBUI_MCP_URL:-http://processes.home.arpa/mcp}
#               token: PC_WEBUI_MCP_TOKEN (optional) - aggregates every
#               process-compose host; the old per-host MCPs are removed.
#   ai-memory   ${AI_MEMORY_MCP_URL:-http://memory.home.arpa/mcp}      token: AI_MEMORY_MCP_TOKEN
#               (falls back to the root bearer token in the ai-memory data
#               dir on the phone, read over ssh - never written to disk here)
#
# URLs and tokens come from the environment (your shell loads ~/.credentials);
# ~/dev/setup-motog8power/.env and ~/.credentials are read once as a fallback
# only when a variable is missing. The defaults are the homelab addresses.
#
# PicoClaw runs on the phone, so it is reached over ssh: PICO_SSH
# (default root@192.168.15.188). Its gateway is restarted after the change.
#
# Usage: ./scripts/install-mcp.sh

set -euo pipefail

ENV_FILE="$HOME/dev/setup-motog8power/.env"
CREDENTIALS_FILE="$HOME/.credentials"
PICO_SSH="${PICO_SSH:-root@192.168.15.188}"
PICO_DIR=/data/adb/picoclaw

log() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }

pico_ssh() { ssh -o BatchMode=yes -o ConnectTimeout=5 "$PICO_SSH" "$@"; }
pico_reachable() { pico_ssh true >/dev/null 2>&1; }

# The PicoClaw gateway runs on the phone next to most of these services, and
# its resolver cannot see the AdGuard zone, so Pico reaches them by address:
# loopback for the phone-local ones, the LAN IP for mymessages. Override with
# PICO_<NAME>_MCP_URL when the layout changes.
pico_url() {
	local name="$1" fallback="$2"
	case "$name" in
	telegram) printf '%s' "${PICO_TELEGRAM_MCP_URL:-http://127.0.0.1:8765/mcp}" ;;
	mymessages) printf '%s' "${PICO_MYMESSAGES_MCP_URL:-http://192.168.15.18:8765/v1/mcp}" ;;
	dagu) printf '%s' "${PICO_DAGU_MCP_URL:-http://127.0.0.1:8088/mcp}" ;;
	process-compose-webui) printf '%s' "${PICO_PC_WEBUI_MCP_URL:-http://127.0.0.1:18081/mcp}" ;;
	ai-memory) printf '%s' "${PICO_AI_MEMORY_MCP_URL:-http://127.0.0.1:49374/mcp}" ;;
	*) printf '%s' "$fallback" ;;
	esac
}

# The env vars are normally already exported by the shell (it loads
# ~/.credentials at startup). Only when one is missing do we read the env files
# - once - and the values already set in the environment always win.
load_env_files() {
	local file
	local tg="${TELEGRAM_MCP_HTTP_TOKEN:-}" mm="${MYMESSAGES_MCP_TOKEN:-}" dg="${DAGU_MCP_TOKEN:-}" am="${AI_MEMORY_MCP_TOKEN:-}"
	for file in "$ENV_FILE" "$CREDENTIALS_FILE"; do
		[[ -f "$file" ]] || continue
		set -a
		# shellcheck disable=SC1090,SC1091
		source "$file"
		set +a
	done
	[[ -n "$tg" ]] && TELEGRAM_MCP_HTTP_TOKEN="$tg"
	[[ -n "$mm" ]] && MYMESSAGES_MCP_TOKEN="$mm"
	[[ -n "$dg" ]] && DAGU_MCP_TOKEN="$dg"
	[[ -n "$am" ]] && AI_MEMORY_MCP_TOKEN="$am"
	return 0
}

# Root bearer token of the ai-memory server: the environment wins, then the
# token file inside the running server's data dir on the phone.
ai_memory_token() {
	if [[ -n "${AI_MEMORY_MCP_TOKEN:-}" ]]; then
		printf '%s' "$AI_MEMORY_MCP_TOKEN"
		return 0
	fi
	pico_reachable && pico_ssh 'cat /data/adb/ai-memory/data/auth-tokens/default 2>/dev/null' || true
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

	if pico_reachable; then
		log "pico: adding/updating MCP '$name'"
		local pico_hdr="" purl
		[[ -n "$token" ]] && pico_hdr="-H 'Authorization: Bearer $token'"
		purl="$(pico_url "$name" "$url")"
		pico_ssh "export HOME=$PICO_DIR PATH=$PICO_DIR:\$PATH; cd $PICO_DIR; ./picoclaw mcp add '$name' '$purl' -t http --force --no-deferred $pico_hdr" >/dev/null
		pico_changed=1
	else
		warn "pico ($PICO_SSH) not reachable - skipping"
	fi
}

# remove <name> — clean up renamed/retired MCP entries
remove_mcp() {
	local name="$1"
	local oc_cfg="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/opencode.json"
	if [[ -f "$oc_cfg" ]] && command -v python3 >/dev/null 2>&1; then
		python3 -c '
import json, sys
p, k = sys.argv[1], sys.argv[2]
d = json.load(open(p))
if k in d.get("mcp", {}):
    del d["mcp"][k]
    with open(p, "w") as f:
        json.dump(d, f, indent=2)
    print(f"==> opencode: removed legacy MCP \x27{k}\x27")
' "$oc_cfg" "$name"
	fi
	if command -v agy >/dev/null 2>&1; then
		agy mcp remove "$name" >/dev/null 2>&1 || true
	fi
}

# --- telegram ---------------------------------------------------------------
if [[ -z "${TELEGRAM_MCP_HTTP_TOKEN:-}" || -z "${MYMESSAGES_MCP_TOKEN:-}" || -z "${DAGU_MCP_TOKEN:-}" ]]; then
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

# --- dagu -------------------------------------------------------------------
# Dagu job scheduler MCP at http://dagu.home.arpa/mcp (alias: jobs.home.arpa).
DAGU_TOKEN="${DAGU_MCP_TOKEN:-}"
install dagu "${DAGU_MCP_URL:-http://dagu.home.arpa/mcp}" "$DAGU_TOKEN"

# --- process-compose (aggregated by the webui MCP) --------------------------
# The webui MCP fans out to every configured instance, so the per-host SSE
# servers (and the old single process-compose entry) are retired.
remove_mcp process-compose
remove_mcp process-motog8
remove_mcp process-ryzen
remove_mcp process-dragonboard
install process-compose-webui "${PC_WEBUI_MCP_URL:-http://processes.home.arpa/mcp}" "${PC_WEBUI_MCP_TOKEN:-}"

# --- ai-memory --------------------------------------------------------------
# Long-term memory server for agents, running on the phone (HTTP MCP with a
# bearer token; the token is read from the phone when not in the environment).
AI_MEMORY_TOKEN="$(ai_memory_token)"
if [[ -z "$AI_MEMORY_TOKEN" ]]; then
	warn "ai-memory: no token (AI_MEMORY_MCP_TOKEN unset and the phone token unreadable) - adding without auth"
fi
install ai-memory "${AI_MEMORY_MCP_URL:-http://memory.home.arpa/mcp}" "$AI_MEMORY_TOKEN"

# The PicoClaw gateway only reads MCP servers at startup.
if [[ "${pico_changed:-0}" == 1 ]]; then
	log "pico: restarting the gateway to load the new MCP servers"
	pico_ssh "export TMPDIR=/data/local/tmp; cd /data/adb/process-compose && HOME=/data/adb/process-compose PATH=/data/data/com.termux/files/home/.local/bin:/data/data/com.termux/files/usr/bin:/system/bin:/system/xbin ./process-compose process restart picoclaw -p 9001" >/dev/null ||
		warn "could not restart picoclaw - restart it by hand"
fi

log "done - MCP servers added or replaced, other servers kept"
