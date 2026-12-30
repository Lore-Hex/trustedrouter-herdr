# TrustedRouter

A small panel that starts Claude Code, OpenCode or Codex on TrustedRouter in a new tab, and shows what your key has spent today and has left. It opens from the command palette as "TrustedRouter: start an agent".

![TrustedRouter](preview.png)

## What you see

A 340 by 294 px panel on the theme's `popover` color, 13px text, top to bottom:

- The TrustedRouter mark (18px, tinted with `foreground`), the name, and today's spend on the right in `dim`, such as "$0.61 spent today".
- What the key has left, such as "$0.39 of $1.00 left today", over a 3px bar in `accent`. The bar turns `blocked` below 10%. A key with several limits shows the one with the least left. A key with none says "No spend limit on this key", without a bar.
- One 34px row per agent: icon, name, the models it will use, and its number. An agent that is not installed is dimmed and says so.
- "Models for OpenCode and Codex", with three choices: Zero retention, Verified and Low cost. The chosen one has an `accent` border.
- The address of the page where you manage keys.

## How it behaves

- Pressing 1, 2 or 3, or clicking a row, closes the panel and starts that agent in a new tab of the active space, in the space's folder.
- Clicking a model choice applies to OpenCode and Codex and is remembered. Claude Code starts on Claude models.
- With no key, the line reads "No saved key on this computer" with an Add key button, which opens a tab that asks for the key with typing hidden, checks it and saves it.
- A refused key is shown in `blocked`, with Replace key if it is the saved one. If TrustedRouter can't be reached, the line says so and the agents still start.
- In a space on another machine the agent rows are dimmed, the key button is hidden, and a line asks you to switch to a space on this computer.
- Agent status (working, blocked, done, idle) is not drawn here. Herdr shows it as for any other agent.

## Built from

- `mods/trustedrouter/main.js`: one `View`. It calls `exec`, `knownAgents`, `run("tab.new")`, `spaces`, `props`, `closeOverlay`, `theme`, `appHome` and `localStorage`.
- `mods/trustedrouter/mod.json`: place `none`, an overlay size, and one palette entry that runs `mod.open`.
- `mods/trustedrouter/launch.sh`: a POSIX shell script that does the work.
  - `status` prints one line of JSON: where the key came from, the HTTP code of `GET https://api.trustedrouter.com/v1/key`, and the key's limits.
  - `key` asks for a key and saves it to `~/.config/trustedrouter/api-key`, mode 600. `TRUSTEDROUTER_API_KEY` wins over the file.
  - `claude` passes `--settings` with `ANTHROPIC_BASE_URL`, an `apiKeyHelper` that reads the key from the environment, empty values for other keys and cloud providers, and a `SessionStart` hook that removes all of these from the agent's shell commands.
  - `opencode` sets `TRUSTEDROUTER_API_KEY`. OpenCode 1 gets `--model`. OpenCode 2 gets `--standalone` and the model in `OPENCODE_CONFIG_CONTENT`.
  - `codex` passes a `trustedrouter` provider with `-c`, plus `--no-daemon`.
- `mods/trustedrouter/mark.svg`, and Herdr's own agent icons.
- It runs `sh`, `curl` and the agents, and reaches `api.trustedrouter.com`.

## Watch out

- In Claude Code a settings file beats the environment. With environment variables alone, a user whose settings name another gateway would send it their TrustedRouter key. Keep `--settings`.
- Commands that Claude Code runs inherit the address but not the key helper, so a second `claude` would send the user's Claude login to TrustedRouter. Keep the hook that unsets them.
- Ask Herdr which agents are installed. On a Mac, `exec` has a shorter `PATH` than the shell that agents start in.
- The mod never reads the key. Keep it that way: only the script does, and it hands the key to `curl` on stdin so it is not in the process list.
- If you rename the folder, change `FOLDER` in `main.js`, the name in `mod.json`'s palette entry, and the path in the `hc` templates.
- OpenCode 2 has no `--model` for its main screen. Its shared server doesn't see this shell's key, which is why it runs with `--standalone`.
- Codex's default web search setting, `"cached"`, makes every TrustedRouter request fail with a 501, so the script sets `web_search="disabled"`. `"live"` works, but not with the zero retention and verified models.
- The panel shows the key's limits, not the account balance. An ordinary API key can't read the balance.
- macOS and Linux only.

## Done when

- `herdr-app check` passes on the mod folder.
- With no key, the panel offers Add key. After you add one, reopening the panel shows today's spend.
- Each installed agent starts in a new tab in the space's folder and answers a prompt.
- Your own Claude Code, OpenCode and Codex settings files are unchanged.
- `ps` never shows the key while the panel is open or an agent is running.
