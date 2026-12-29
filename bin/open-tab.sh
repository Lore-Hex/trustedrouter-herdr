#!/bin/sh
# Terminal version of Herdr: opens a tab in the current workspace and runs the
# launcher there. New tabs start in the focused pane's folder.
set -eu

herdr=${HERDR_BIN_PATH:-herdr}
root=${HERDR_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}
what=$1

case $what in
  claude) label="Claude Code" ;;
  opencode) label="OpenCode" ;;
  codex) label="Codex" ;;
  key) label="TrustedRouter key" ;;
  *) echo "unknown agent: $what" >&2; exit 1 ;;
esac

set -- tab create --label "$label" --focus
if [ -n "${HERDR_WORKSPACE_ID:-}" ]; then set -- "$@" --workspace "$HERDR_WORKSPACE_ID"; fi
pane=$("$herdr" "$@" | sed -n 's/.*"root_pane":{[^}]*"pane_id":"\([^"]*\)".*/\1/p')
[ -n "$pane" ] || { echo "Herdr didn't return a pane for the new tab" >&2; exit 1; }

# Quote the path for the shell in the new tab.
quoted=$(printf '%s' "$root/mods/trustedrouter/launch.sh" | sed "s/'/'\\\\''/g")
"$herdr" pane run "$pane" "sh '$quoted' $what"
