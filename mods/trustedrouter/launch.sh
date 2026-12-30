#!/bin/sh
# Starts a coding agent on TrustedRouter for this one process.
#
#   launch.sh claude|opencode|codex [--model ID] [agent arguments...]
#   launch.sh key        ask for a key, check it and save it
#   launch.sh status     where the key came from and its limits, as JSON
#   launch.sh forget     delete the saved key
#
# It never edits your Claude Code, OpenCode or Codex settings, and never puts
# your key in a command line, where other programs could read it.
set -eu

api=${TRUSTEDROUTER_API_URL:-https://api.trustedrouter.com}
key_file=${XDG_CONFIG_HOME:-$HOME/.config}/trustedrouter/api-key
key_page=https://trustedrouter.com/console/api-keys

case $api in *[!A-Za-z0-9._:/-]*) echo "trustedrouter: unexpected characters in TRUSTEDROUTER_API_URL" >&2; exit 1 ;; esac

say() { printf '%s\n' "$*" >&2; }
fail() { say "trustedrouter: $*"; exit 1; }

# The environment wins over the saved file.
key=${TRUSTEDROUTER_API_KEY:-}
source="env"
if [ -z "$key" ]; then
  source="none"
  if [ -r "$key_file" ]; then key=$(cat "$key_file"); fi
  if [ -n "$key" ]; then source="file"; fi
fi

# GET /v1/key with $1 as the key. Prints the body, then the HTTP code on its
# own line. curl reads the key from stdin, so it isn't in its arguments. -q skips
# ~/.curlrc, which could change the output or turn off certificate checks.
ask_key() {
  printf 'header = "Authorization: Bearer %s"\n' "$1" |
    curl -q -sS -m 15 -K - -w '\n%{http_code}' "$api/v1/key" 2>/dev/null || true
}

valid_key() {
  case $1 in '' | *[!A-Za-z0-9._-]*) return 1 ;; esac
}

save_key() {
  mkdir -p "$(dirname "$key_file")"
  rm -f "$key_file.new" # an old one would keep its own permissions
  (umask 077 && printf '%s\n' "$1" >"$key_file.new")
  mv "$key_file.new" "$key_file"
}

read_key() {
  [ -t 0 ] || fail "no key. Set TRUSTEDROUTER_API_KEY, or run: sh $0 key"
  say "Paste your TrustedRouter API key. Create one at $key_page"
  while :; do
    printf 'Key (hidden): ' >&2
    saved=$(stty -g)
    trap 'stty "$saved"; exit 130' INT TERM
    stty -echo
    IFS= read -r typed || typed=
    stty "$saved"
    trap - INT TERM
    say ""
    [ -n "$typed" ] || fail "no key entered"
    if ! valid_key "$typed"; then say "That doesn't look like a key. Try again."; continue; fi
    code=$(ask_key "$typed" | tail -n 1)
    case $code in
      200) save_key "$typed"; key=$typed; source="file"; say "Key saved to $key_file"; return ;;
      401 | 403) say "TrustedRouter refused that key. Try again." ;;
      *) fail "couldn't reach $api to check the key. Try again later." ;;
    esac
  done
}

status() {
  body=null code=0
  if valid_key "$key"; then
    answer=$(ask_key "$key")
    code=$(printf '%s\n' "$answer" | tail -n 1)
    case $code in '' | *[!0-9]*) code=0 ;; esac
    if [ "$code" = 200 ]; then body=$(printf '%s\n' "$answer" | sed '$d'); body=${body:-null}; fi
  elif [ -n "$key" ]; then
    code=401
  fi
  printf '{"source":"%s","code":%d,"key":%s}\n' "$source" "$((code + 0))" "$body"
}

agent=${1:-}
[ $# -eq 0 ] || shift
case $agent in
  status | key) command -v curl >/dev/null 2>&1 || fail "curl isn't installed" ;;
esac
case $agent in
  status) status; exit ;;
  key)
    read_key
    if [ -n "${TRUSTEDROUTER_API_KEY:-}" ]; then
      say "TRUSTEDROUTER_API_KEY is also set, and it is used instead of the saved key. Unset it to use this one."
    else
      say "You can start agents now."
    fi
    exit
    ;;
  forget) rm -f "$key_file"; say "Deleted $key_file"; exit ;;
  claude | opencode | codex) ;;
  *) fail "usage: launch.sh claude|opencode|codex|key|status|forget" ;;
esac

model=
if [ "${1:-}" = --model ]; then
  model=${2:-}
  [ -n "$model" ] || fail "--model needs a model ID"
  shift 2
fi

command -v "$agent" >/dev/null 2>&1 || fail "$agent isn't installed, or isn't on your PATH"
[ -n "$key" ] || read_key
if ! valid_key "$key"; then
  [ "$source" = file ] || fail "TRUSTEDROUTER_API_KEY has unexpected characters. Set it again, or unset it."
  fail "the saved key has unexpected characters. Run: sh $0 key"
fi
export TRUSTEDROUTER_API_KEY="$key"

case $agent in
  claude)
    # Claude Code picks a Claude model unless --model names another.
    #
    # A settings file beats the environment in Claude Code, so one that names
    # another gateway or key would send this key there, or that key here.
    # --settings beats the file. The helper keeps the key out of the command line.
    for arg; do
      case $arg in --settings | --settings=*) fail "--settings is used by this launcher. Put yours in Claude Code's settings file." ;; esac
    done
    names="ANTHROPIC_BASE_URL ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN ANTHROPIC_CUSTOM_HEADERS
      CLAUDE_CODE_USE_BEDROCK CLAUDE_CODE_USE_VERTEX CLAUDE_CODE_USE_FOUNDRY
      CLAUDE_CODE_USE_MANTLE CLAUDE_CODE_USE_ANTHROPIC_AWS
      CLAUDE_CODE_USE_ANTHROPIC_GOOGLE_CLOUD CLAUDE_CODE_USE_GATEWAY"
    env="" unset="unset"
    for name in $names; do
      unset "$name"
      unset="$unset $name"
      case $name in
        ANTHROPIC_BASE_URL) env="\"$name\":\"$api\"" ;;
        *) env="$env,\"$name\":\"\"" ;;
      esac
    done
    # Commands that Claude Code runs would inherit the address without the key.
    # A second claude started there would send the user's own Claude login to it.
    # The hook prevents that, so stop if hooks are off.
    for file in "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json" .claude/settings.json .claude/settings.local.json; do
      if grep -Eq '"disableAllHooks"[[:space:]]*:[[:space:]]*true' "$file" 2>/dev/null; then
        fail "$file sets disableAllHooks. This launcher needs one hook, so that commands Claude Code runs don't send your Claude login to TrustedRouter."
      fi
    done
    hook="echo '$unset' >> \\\"\$CLAUDE_ENV_FILE\\\""
    if [ -n "$model" ]; then set -- --model "$model" "$@"; fi
    exec claude --settings "{\"apiKeyHelper\":\"printenv TRUSTEDROUTER_API_KEY\",\"env\":{$env},\"hooks\":{\"SessionStart\":[{\"hooks\":[{\"type\":\"command\",\"command\":\"$hook\"}]}]}}" "$@"
    ;;
  opencode)
    # OpenCode lists TrustedRouter already and reads TRUSTEDROUTER_API_KEY.
    model=trustedrouter/${model:-trustedrouter/zdr}
    case $(opencode --version 2>/dev/null) in
      0.* | 1.*) exec opencode --model "$model" "$@" ;;
    esac
    # OpenCode 2 has no --model for its main screen, and its shared server
    # wouldn't see this key.
    case $model in *[!A-Za-z0-9._:/@-]*) fail "unexpected characters in the model ID" ;; esac
    export OPENCODE_CONFIG_CONTENT="{\"model\":\"$model\"}"
    exec opencode --standalone "$@"
    ;;
  codex)
    # Herdr needs Codex's commands to run inside its own terminal. Codex's
    # default web search setting, "cached", makes every request fail with a 501.
    # "live" works, but not on the zero retention and verified routes.
    exec codex --no-daemon \
      -c 'model_provider="trustedrouter"' \
      -c 'model_providers.trustedrouter.name="TrustedRouter"' \
      -c "model_providers.trustedrouter.base_url=\"$api/v1\"" \
      -c 'model_providers.trustedrouter.env_key="TRUSTEDROUTER_API_KEY"' \
      -c 'model_providers.trustedrouter.wire_api="responses"' \
      -c 'web_search="disabled"' \
      --model "${model:-trustedrouter/zdr}" "$@"
    ;;
esac
