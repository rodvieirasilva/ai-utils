#!/usr/bin/env bash
# Install every skill in this repo into the local agent tools, as symlinks,
# and into PicoClaw on the phone, as copies.
#
#   OpenCode:    ~/.config/opencode/skills/<name>   -> <repo>/skills/<name>
#   Antigravity: ~/.gemini/config/skills/<name>     -> <repo>/skills/<name>
#   agents:      ~/.agents/skills/<name>            -> <repo>/skills/<name>
#   PicoClaw:    /data/adb/picoclaw/.picoclaw/workspace/skills/<name>
#                (on the phone over ssh, PICO_SSH default root@192.168.15.188)
#
# Idempotent: running it again replaces the same-named links/copies instead of
# duplicating them, and never touches skills it does not own.
#
# Usage: ./scripts/install-skills.sh

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OPENCODE_SKILLS="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/skills"
AGY_SKILLS="$HOME/.gemini/config/skills"
AGENTS_SKILLS="$HOME/.agents/skills"   # shared by Orca and OpenCode
PICO_SSH="${PICO_SSH:-root@192.168.15.188}"
PICO_SKILLS=/data/adb/picoclaw/.picoclaw/workspace/skills

log() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }

pico_ssh() { ssh -o BatchMode=yes -o ConnectTimeout=5 "$PICO_SSH" "$@"; }
pico_reachable() { pico_ssh true >/dev/null 2>&1; }

installed=0
for src in "$ROOT"/skills/*/; do
	[[ -f "$src/SKILL.md" ]] || continue
	name="$(basename "$src")"
	for dest in "$OPENCODE_SKILLS" "$AGY_SKILLS" "$AGENTS_SKILLS"; do
		mkdir -p "$dest"
		if [[ -e "$dest/$name" && ! -L "$dest/$name" ]]; then
			warn "$dest/$name exists and is not a symlink - skipping"
			continue
		fi
		ln -sfn "${src%/}" "$dest/$name"
		log "linked $name -> $dest/$name"
		installed=$((installed + 1))
	done
done

log "$installed link(s) installed"

# PicoClaw runs on the phone: copy the skills there (symlinks do not cross ssh).
if pico_reachable; then
	names=()
	for src in "$ROOT"/skills/*/; do
		[[ -f "$src/SKILL.md" ]] && names+=("$(basename "$src")")
	done
	if ((${#names[@]})); then
		log "pico: copying ${#names[@]} skill(s) to $PICO_SKILLS"
		pico_ssh "mkdir -p $PICO_SKILLS && cd $PICO_SKILLS && rm -rf ${names[*]}"
		tar cf - -C "$ROOT/skills" "${names[@]}" | pico_ssh "tar xf - -C $PICO_SKILLS"
		log "pico: ${#names[@]} skill(s) installed (restart the gateway to reload)"
	fi
else
	warn "pico ($PICO_SSH) not reachable - skipping"
fi
