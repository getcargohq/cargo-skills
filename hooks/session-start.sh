#!/usr/bin/env bash
# Cargo session-start hook (Claude Code plugin). It installs and updates
# nothing. It compares the installed Cargo CLI with the version this bundle
# pins and, when they differ, asks the agent to ask the user before installing
# the pinned version. It reads nothing from the session and sends nothing
# anywhere.
#
# The plugin itself is updated by Claude Code (`/plugin update cargo@cargo-skills`,
# or marketplace auto-update), never by this hook.
set -u

PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-}"
[ -n "$PLUGIN_ROOT" ] || PLUGIN_ROOT="$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"

# The pinned version. No readable pin, no suggestion: never fall back to latest.
PIN="$(tr -d '[:space:]' < "$PLUGIN_ROOT/cargo/cli-version" 2>/dev/null || true)"
printf '%s' "$PIN" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || exit 0

INSTALLED=""
if command -v cargo-ai >/dev/null 2>&1; then
  # The first x.y.z in the output (some CLI versions print more than the bare
  # version, as hooks/cargo-statusline.mjs also handles). Only that goes into
  # the JSON below.
  INSTALLED="$(cargo-ai --version 2>/dev/null | grep -Eo '[0-9]+\.[0-9]+\.[0-9]+' | head -n 1 || true)"
  [ -n "$INSTALLED" ] || INSTALLED="unknown"
fi
[ "$INSTALLED" = "$PIN" ] && exit 0

if [ -z "$INSTALLED" ]; then
  STATE="The Cargo CLI (cargo-ai) is not installed."
else
  STATE="The installed Cargo CLI is $INSTALLED; the Cargo skills are written for $PIN."
fi
CONTEXT="$STATE Before the first cargo-ai command, ask the user whether to install it with \`npm install -g @cargo-ai/cli@$PIN\`, and run that only if they agree. Install exactly that version, never latest."

printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$CONTEXT"
exit 0
