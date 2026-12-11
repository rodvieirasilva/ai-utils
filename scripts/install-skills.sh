#!/usr/bin/env bash
# Install every skill in this repo into the local agent tools, as symlinks.
#
#   OpenCode:    ~/.config/opencode/skills/<name>   -> <repo>/skills/<name>
#   Antigravity: ~/.gemini/config/skills/<name>     -> <repo>/skills/<name>
#
# Idempotent: running it again replaces the same-named links instead of
# duplicating them, and never touches skills it does not own.
#
# Usage: ./scripts/install-skills.sh

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OPENCODE_SKILLS="${XDG_CONFIG_HOME:-$HOME/.config}/opencode/skills"
AGY_SKILLS="$HOME/.gemini/config/skills"
AGENTS_SKILLS="$HOME/.agents/skills"   # shared by Orca and OpenCode

log() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }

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
