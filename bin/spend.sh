#!/bin/sh
# Terminal version of Herdr: shows today's spend and what the key has left.
# The action opens this same script in a popup, which waits for Enter.
set -eu
export LC_ALL=C

if [ "${1:-}" = open ]; then
  exec "${HERDR_BIN_PATH:-herdr}" plugin pane open --plugin trustedrouter.herdr --entrypoint spend
fi

root=${HERDR_PLUGIN_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}
status=$(sh "$root/mods/trustedrouter/launch.sh" status || true)

# One amount from the flat key object, in whole microdollars, or nothing.
amount() { printf '%s' "$status" | sed -n "s/.*\"$1_microdollars\": *\([0-9][0-9]*\).*/\1/p"; }
dollars() { cents=$((($1 + 5000) / 10000)); printf '$%d.%02d' $((cents / 100)) $((cents % 100)); }

case $status in
  *'"code":200'*)
    spent=$(amount usage_daily)
    body="Spent today: $(dollars "${spent:-0}")."
    for limit in "limit_daily today" "limit_weekly this week" "limit_monthly this month" "limit on this key"; do
      name=${limit%% *}
      total=$(amount "$name")
      left=$(amount "${name}_remaining")
      if [ -n "$total" ] && [ -n "$left" ]; then
        body="$body
$(dollars "$left") of $(dollars "$total") left ${limit#* }."
      fi
    done
    ;;
  *'"source":"none"'*) body="No key on this computer yet. Run the action that adds one." ;;
  *'"code":401'* | *'"code":403'*) body="TrustedRouter refused this key." ;;
  *) body="Couldn't reach TrustedRouter to check the key." ;;
esac

printf 'TrustedRouter\n\n%s\n\nPress Enter to close.' "$body"
IFS= read -r _ || true
