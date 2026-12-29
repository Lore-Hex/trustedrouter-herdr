import { View, div, svg, image } from "gpui-kit";
import { h_flex, v_flex } from "gpui-base";
import { appHome, closeOverlay, exec, knownAgents, props, run, spaces, theme } from "herdr";

const FOLDER = "mods/trustedrouter";
const KEYS_PAGE = "trustedrouter.com/console/api-keys";

const AGENTS = [
  { id: "claude", name: "Claude Code", icon: "icons/claude.svg" },
  { id: "opencode", name: "OpenCode", icon: "icons/opencode.svg", tint: true, picksModel: true },
  { id: "codex", name: "Codex", icon: "icons/codex.svg", picksModel: true },
];

// Names as trustedrouter.com uses them.
const MODELS = [
  { id: "trustedrouter/zdr", name: "Zero retention" },
  { id: "trustedrouter/e2e", name: "Verified" },
  { id: "trustedrouter/cheap", name: "Low cost" },
];

const launcher = () => `${appHome()}/${FOLDER}/launch.sh`;
const dollars = (n) => `$${n.toFixed(2)}`;

// The tightest limit on the key, as one line and the share that is left.
export function limitLine(key) {
  const limits = [
    ["today", key.limit_daily, key.limit_daily_remaining],
    ["this week", key.limit_weekly, key.limit_weekly_remaining],
    ["this month", key.limit_monthly, key.limit_monthly_remaining],
    ["on this key", key.limit, key.limit_remaining],
  ].filter(([, limit, left]) => typeof limit === "number" && typeof left === "number");
  if (limits.length === 0) return { text: "No spend limit on this key", left: null };
  const [when, limit, left] = limits.reduce((a, b) => (b[2] < a[2] ? b : a));
  const rest = Math.max(0, left);
  return {
    text: `${dollars(rest)} of ${dollars(limit)} left ${when}`,
    left: limit > 0 ? Math.min(1, rest / limit) : 0,
  };
}

export default class TrustedRouter extends View {
  init(_props, cx) {
    this.state = null; // null while the key check runs
    this.installed = null; // agent ids, null while Herdr looks
    const saved = localStorage.getItem("model");
    this.model = MODELS.some((m) => m.id === saved) ? saved : MODELS[0].id;
    this.handle = cx.focus_handle();
    this.handle.focus();
    cx.spawn(async (cx) => {
      try {
        // The key stays in the launcher: this mod only sees its limits.
        const result = await exec("sh", [launcher(), "status"], { timeout: 20000 });
        this.state = JSON.parse(result.stdout);
      } catch {
        this.state = { source: "none", code: -1, key: null };
      }
      cx.notify();
    });
    cx.spawn(async (cx) => {
      // Herdr asks the shell that agents start in. On a Mac this mod's own PATH
      // is shorter, so the launcher could miss them.
      try {
        this.installed = (await knownAgents()).filter((a) => a.installed).map((a) => a.run[0]);
      } catch {
        this.installed = AGENTS.map((a) => a.id); // the launcher says so if one is missing
      }
      cx.notify();
    });
  }

  open(argv, name) {
    const space = spaces().find((s) => s.active);
    const overlay = props()?.overlay;
    if (overlay) closeOverlay(overlay);
    run("tab.new", { space: space?.id, name, argv: ["sh", launcher(), ...argv] });
  }

  start(agent) {
    this.open([agent.id, ...(agent.picksModel ? ["--model", this.model] : [])], agent.name);
  }

  keyState() {
    const s = this.state;
    if (!s) return { text: "Checking your key…" };
    if (s.code === 200 && s.key?.data) {
      const line = limitLine(s.key.data);
      return { ...line, spent: `${dollars(s.key.data.usage_daily ?? 0)} spent today` };
    }
    if (s.code === -1) return { text: "Couldn't check your key. That needs sh and curl.", bad: true };
    if (s.source === "none") return { text: "No saved key on this computer", ask: "Add key" };
    if (s.code === 401 || s.code === 403) {
      return { text: "TrustedRouter refused this key", bad: true, ask: s.source === "file" ? "Replace key" : null };
    }
    return { text: "Couldn't reach TrustedRouter to check the key", bad: true };
  }

  render() {
    const t = theme();
    const key = this.keyState();
    const metered = typeof key.left === "number";
    const remote = spaces().find((s) => s.active)?.machine ?? null;
    const installed = AGENTS.filter((a) => this.installed?.includes(a.id));

    const row = (agent) => {
      const number = installed.indexOf(agent) + 1;
      const ready = !remote && number > 0;
      const about = agent.picksModel ? MODELS.find((m) => m.id === this.model).name : "Claude models";
      const ink = ready ? t.foreground : t.dim;
      return h_flex().id(agent.id).h(34).px(9).gap(10).rounded(7).items_center().flex_none().text_color(ink)
        .when(ready, (el) => el.hover((s) => s.bg(t.selected)).on_click(() => this.start(agent)))
        .child(agent.tint ? svg(agent.icon).size(15).text_color(ink) : image(agent.icon).size(15))
        .child(div().flex_1().child(agent.name))
        .child(div().text_size(11.5).text_color(t.dim).child(!this.installed ? "" : number > 0 ? about : "not installed"))
        .child(div().w(10).text_size(11).text_color(t.dim).child(ready ? String(number) : ""));
    };

    const chip = (model) => {
      const on = model.id === this.model;
      return h_flex().id(model.id).h(26).px(10).rounded(6).items_center().text_size(12).border(1)
        .border_color(on ? t.accent : t.border).text_color(on ? t.foreground : t.muted)
        .when(on, (el) => el.bg(t.selected)).hover((s) => s.bg(t.hover))
        .on_click((_event, cx) => {
          this.model = model.id;
          localStorage.setItem("model", model.id);
          cx.notify();
        })
        .child(model.name);
    };

    return v_flex().id("trustedrouter").size_full().bg(t.popover).p(8).gap(8).text_size(13).text_color(t.foreground)
      .track_focus(this.handle)
      .on_key_down((e) => {
        if (remote || e.modifiers.control || e.modifiers.platform || e.modifiers.alt) return;
        const agent = /^[1-9]$/.test(e.key) ? installed[Number(e.key) - 1] : null;
        if (agent) this.start(agent);
      })
      .child(h_flex().px(9).pt(4).gap(9).items_center()
        .child(svg(`${FOLDER}/mark.svg`).size(18).text_color(t.foreground))
        .child(div().flex_1().font_semibold().child("TrustedRouter"))
        .child(div().text_size(11.5).text_color(t.dim).child(key.spent ?? "")))
      .child(v_flex().px(9).gap(7)
        .child(h_flex().h(22).items_center().gap(8)
          .child(div().flex_1().text_size(12).text_color(key.bad ? t.blocked : t.muted).child(key.text))
          .when(Boolean(key.ask) && !remote, (el) => el.child(
            h_flex().id("add-key").h(22).px(9).rounded(6).items_center().text_size(12)
              .bg(t.solid).text_color(t.solid_foreground)
              .on_click(() => this.open(["key"], "TrustedRouter key")).child(key.ask))))
        .child(div().h(3).w_full().rounded(2).bg(metered ? t.raised : t.popover)
          .child(div().h(3).rounded(2).w(metered ? Math.round(key.left * 306) : 0)
            .bg(metered && key.left < 0.1 ? t.blocked : t.accent))))
      .child(v_flex().children(AGENTS.map(row)))
      .child(div().h(1).mx(4).bg(t.border))
      .child(v_flex().px(9).gap(7)
        .child(div().text_size(12).text_color(t.muted).child(remote
          ? `This space runs on ${remote}. Switch to a space on this computer.`
          : "Models for OpenCode and Codex"))
        .child(h_flex().gap(6).children(MODELS.map(chip))))
      .child(div().px(9).text_size(11.5).text_color(t.dim).child(`Manage keys: ${KEYS_PAGE}`));
  }
}
