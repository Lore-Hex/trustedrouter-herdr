# TrustedRouter for Herdr

Start Claude Code, OpenCode or Codex on [TrustedRouter](https://trustedrouter.com) from inside [Herdr](https://herdr.dev), and see what your key has left to spend.

![The TrustedRouter panel in Herdr](preview.png)

One TrustedRouter key covers all three agents. Your own Claude Code, OpenCode and Codex settings stay as they are: the launcher only changes the agent it starts.

## Before you start

- macOS or Linux, with `curl`
- At least one of Claude Code, OpenCode or Codex installed
- A [TrustedRouter API key](https://trustedrouter.com/console/api-keys)

## Herdr desktop app

Paste this into any agent running in Herdr:

```text
Read ~/.config/herdr-app/AGENTS.md, then add this mod: https://github.com/Lore-Hex/trustedrouter-herdr
```

Or copy it yourself:

```sh
git clone https://github.com/Lore-Hex/trustedrouter-herdr
mkdir -p ~/.config/herdr-app/mods
cp -R trustedrouter-herdr/mods/trustedrouter ~/.config/herdr-app/mods/
```

Then open the command palette and choose **TrustedRouter: start an agent**. The first time, select **Add key** and paste your key. Press 1, 2 or 3 to start an agent in a new tab.

## Herdr in the terminal (0.9 and later)

```sh
herdr plugin install Lore-Hex/trustedrouter-herdr
herdr plugin action invoke trustedrouter.herdr.key
herdr plugin action invoke trustedrouter.herdr.opencode
```

The other actions are `claude`, `codex` and `spend`, which shows what your key has left. To put one on a key, add this to your Herdr config:

```toml
[[keys.command]]
key = "prefix+t"
type = "plugin_action"
command = "trustedrouter.herdr.opencode"
description = "OpenCode on TrustedRouter"
```

## herdr-core (`hc`) templates

Templates let you, or another agent, start a TrustedRouter agent by name. They use the launcher from the desktop app's mod folder, so copy that first.

```sh
mkdir -p ~/.config/herdr-core/templates
cp trustedrouter-herdr/templates/*.md ~/.config/herdr-core/templates/
hc run --bg --name fix tr-codex "Fix the failing test in src/parse.ts"
```

There is one for each agent: `tr-claude`, `tr-codex` and `tr-opencode`. `tr-opencode` needs OpenCode 2, because OpenCode 1 doesn't tell Herdr when it is ready.

## Models

| Agent | Models |
| --- | --- |
| Claude Code | Claude models by default. Pick one with `/model` as usual. |
| OpenCode, Codex | **Zero retention** (`trustedrouter/zdr`, the default), **Verified** (`trustedrouter/e2e`) or **Low cost** (`trustedrouter/cheap`), chosen in the panel. |

For another [model in the catalog](https://trustedrouter.com/models), run the launcher in any Herdr terminal:

```sh
sh ~/.config/herdr-app/mods/trustedrouter/launch.sh codex --model deepseek/deepseek-v4.1-flash
```

Codex and Claude Code take any catalog ID that supports tools. Claude Code warns when it doesn't recognize the model, and guesses its context window. OpenCode knows the `trustedrouter/` models above; [this page](https://trustedrouter.com/docs/opencode) shows how to add the rest.

## What it does with your key

- The key is read from `TRUSTEDROUTER_API_KEY`, or from `~/.config/trustedrouter/api-key`, which only your user can read.
- The launcher sends it to `api.trustedrouter.com` to check its limits, and passes it to the agent through the environment. It never appears in a command line.
- The panel gets what that check returns, such as the key's name, spend and limits, never the key.
- If your Claude Code settings name another gateway or key, the launcher overrides them for the agent it starts, so neither key reaches the other service. A `claude` that this agent starts from its shell uses your own settings and login, not TrustedRouter.
- Two cases it can't cover. Settings managed by your company still win, so if they set `ANTHROPIC_BASE_URL`, don't start Claude Code from here. And if one of your own Claude Code hooks or MCP servers starts `claude`, that copy may send your Claude login to TrustedRouter.
- To delete the saved key, run `sh ~/.config/herdr-app/mods/trustedrouter/launch.sh forget`. To turn the key off everywhere, use the [console](https://trustedrouter.com/console/api-keys).

## If something goes wrong

| What you see | What to do |
| --- | --- |
| "API key daily spend limit exceeded" with money left | A request is refused when its highest possible cost is more than what is left. Raise the limit, or choose Low cost, which has a much lower ceiling. |
| "sets disableAllHooks" when starting Claude Code | The launcher needs one hook to keep your Claude login away from TrustedRouter. Removing `disableAllHooks` from that settings file fixes this, but it also turns your other Claude Code hooks back on. If you don't want that, start Claude Code without this add-on. |
| Codex warns that model metadata wasn't found | Codex doesn't know the model's name. It still works, with default settings. |
| Codex can't search the web | The launcher turns off Codex's web search, because the zero retention and verified models don't allow it. With another model you can turn it on: add `-c 'web_search="live"'` after the model in the command above. Searches cost extra and go to a search engine. |
| The panel says an agent is not installed | Your shell can't find it. Check that it starts in a normal terminal, then restart Herdr. |
| "No saved key", but `TRUSTEDROUTER_API_KEY` is set | An app opened from the Dock doesn't read your shell's settings. Agents still use the variable, or save the key with **Add key** to see its spend. |

The panel shows what your key can still spend, not your account balance. That is in the [console](https://trustedrouter.com/console).

## License

Apache 2.0
