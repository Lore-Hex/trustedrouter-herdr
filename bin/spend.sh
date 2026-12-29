#!/bin/sh
# Terminal version of Herdr: shows today's spend and what the key has left.
# The action opens this same script in a popup, which waits for Enter.
set -eu

if [ "${1:-}" = open ]; then
  exec "${HERDR_BIN_PATH:-herdr}" plugin pane open --plugin trustedrouter.herdr --entrypoint spend
fi

root=${HERDR_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}
status=$(sh "$root/mods/trustedrouter/launch.sh" status)

# One number from the flat key object, or nothing.
number() { printf '%s' "$status" | sed -n "s/.*\"$1\": *\([0-9][0-9.]*\).*/\1/p"; }

case $status in
  *'"code":200'*)
    body=$(printf 'Spent today: $%.2f.' "$(number usage_daily)")
    for limit in "limit_daily today" "limit_weekly this week" "limit_monthly this month" "limit on this key"; do
      name=${limit%% *}
      total=$(number "$name")
      left=$(number "${name}_remaining")
      if [ -n "$total" ] && [ -n "$left" ]; then
        body="$body
$(printf '$%.2f of $%.2f left %s.' "$left" "$total" "${limit#* }")"
      fi
    done
    ;;
  *'"source":"none"'*) body="No key on this computer yet. Run the action that adds one." ;;
  *'"code":401'* | *'"code":403'*) body="TrustedRouter refused this key." ;;
  *) body="Couldn't reach TrustedRouter to check the key." ;;
esac

printf 'TrustedRouter\n\n%s\n\nPress Enter to close.' "$body"
IFS= read -r _ || true
