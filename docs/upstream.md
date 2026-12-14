# Upstream facts

What Hyprland, Noctalia, kitty and the browsers actually do, as opposed to what
their documentation says — with the version it was established against, and the
check that holds it.

Most of this repo was written against the Hyprland Lua API source, the
scrolling-layout docs and the Noctalia v5 config reference rather than against a
running system. This is where the difference is recorded.

**Read this before debugging anything that "looks correct and does nothing."**
Almost every real bug in this repo has been of that shape: a dispatcher that
answers `ok` and does nothing, a config key that validates and is ignored, a
provider killed at a deadline with no error shown.

Versions these were established against: **Hyprland 0.56.2**, **Noctalia
5.0.0-beta.8**, **kitty 0.42**, **zen-browser-bin 1.21.14b**.

Re-run on **Hyprland 0.57.0** on 2026-11-02 (`noct-check --all`, one monitor
enabled): the only Hyprland fact that moved is `hyprctl keyword`'s reply, below.
`hyprctl eval` still prints `ok` or the error and never the value. FP16
rendering is on by default from 0.57 (`render:use_fp16 = 2`) and measured the
same glass as `use_fp16 = 0`.

---

## Hyprland

| Fact | Established | Held by |
|---|---|---|
| `m~n` is **not valid syntax**. The dispatcher answers `ok` and no workspace changes — which is why every number key was dead | Disproven 2026-08-18 | [003](decisions/003-workspace-numbers-are-arithmetic.md), `lib/ws.lua` |
| `m+1` / `m-1` walk only the workspaces that currently *exist* on the monitor — usually one | Disproven 2026-08-18 | [003](decisions/003-workspace-numbers-are-arithmetic.md) |
| `hyprctl keyword` is a **silent no-op under the Lua parser**: "keyword can't work with non-legacy parsers. Use eval." So an A/B test written with it measures nothing and reports success. **0.57.0 removed the legacy parser** (#15539) and the request with it: it now answers `unknown request`, still with exit status 0 | Disproven 2026-08-18; reply changed 2026-11-02 on 0.57.0 | `noct-check keyword-inert` |
| `hyprctl eval` prints `ok` or an error, **never the value you return**. Every `return ...` check was reading its own hope. Assert instead, or write to a file with `io` (the sandbox does provide it) | Disproven 2026-08-18 | TESTING.md diagnostics |
| A dispatcher's `window` selector does **not** take a bare address. `window = "0x…"` answers "window not found"; the hyprctl form `"address:0x…"` is what matches | Disproven 2026-08-18 | `lib/nav.lua` |
| `column.index` and `index_in_column` are **0-based**, and `window.layout` is populated for every tiled window on a scrolling workspace | Verified 2026-08-18 | `lib/nav.lua` |
| `hl.get_workspace_windows(<id>)` accepts a numeric id | Verified 2026-08-18 | `lib/nav.lua` |
| Moving a column's windows to another workspace does **not** keep them in one column — each arriving window starts a column of its own. `move_column()` moves them with `follow = false` and re-consumes them, which also restores row order. The re-consume relies on the moved windows arriving next to each other; on 0.57.0 they do even with a different column focused on the target and another to its right, so no stranger is consumed into the stack | Disproven 2026-08-18; two-window case verified 2026-11-02 on 0.57.0 | `noct-check column-hop`, `column-stack` |
| A workspace rule's `layout_opts` carries `direction` but **not** `column_width`: the layout takes the width only from the global `scrolling:column_width`. Measured: a new window on the 0.5 band came out at 0.333 | Disproven 2026-08-18 | [005](decisions/005-per-monitor-column-width.md), `lib/colwidth.lua` |
| `monitor.focused` fires **before** the switch is recorded — inside the handler `hl.get_active_monitor()` still answers with the monitor you left. Use the event's own argument | Disproven 2026-08-18 | `lib/colwidth.lua` |
| The scrolling layout reports "no column that way" as a **success** and "no row that way" as `NOT_FOUND`, so edge detection cannot be built on the return value | 2026-08-18 | [004](decisions/004-edges-are-read-not-inferred.md) |
| A dispatcher can fail **without raising**, so a `pcall` around it returns true. `SUPER+CTRL+SHIFT+hjkl` silently did nothing, and so did the obvious fix | Disproven 2026-08-18 | `noct-check monitor-hop` |
| A border gradient cannot be one string in a Lua config. `"rgb(a) rgb(b) 45deg"` is hyprland.conf syntax; Lua wants `{ colors = {...}, angle = 45 }`. The string form loads silently and draws a flat border | Disproven 2026-08-18 | `templates/hyprland-colors.lua`, `conf/look.lua` |
| `xray` is a **layer** rule, not a window rule. It is accepted as a window rule and ignored | Disproven 2026-08-18 | `noct-check blur-stacks` |
| With `blur.xray`, each window samples the wallpaper behind **itself**, so two windows at an identical opacity read 4–6 levels apart over different parts of the photo | Measured 2026-08-18 | [011](decisions/011-the-blur-is-small.md) |
| Hyprland pauses idle notifications for as long as a client holds a Wayland idle inhibitor | Protocol behaviour, assumed | [006](decisions/006-idle-has-one-owner.md) |
| An `hl.timer()` whose handle nothing holds: on **0.56.2** a one-shot was collected and never fired ([023](decisions/023-the-panel-is-never-the-last-output.md), 2026-09-11). On **0.57.0** the `repeat` timer in `lib/bar.lua`, handle discarded, kept firing through two forced `collectgarbage("collect")` calls inside the compositor — `bar-hot-edge` passed straight after. Whether that is 0.57 (#16528, "centralize lua ref ownership") or repeat-versus-oneshot is not separated. Hold the handle anyway: it costs one line and is right under both readings | Measured 2026-11-02 on 0.57.0 | `noct-check bar-hot-edge` |
| Gesture action `scroll_move` | Documented, **untested** | `conf/input.lua` |
| `hyprctl repl '<code>'` **does** print what the code returns, where `hyprctl eval` prints only `ok` | Verified 2026-12-02 on 0.57.2 | — |
| `hl.gesture()` is touchpad-only, and `hl.on()` has no touch events: touch reaches only a plugin, through the internal event bus | Read 2026-12-02 in the 0.57.2 headers | [030](decisions/030-touch-gestures-use-hyprgrass.md) |
| `layoutmsg move +N` on the scrolling layout scrolls the tape by N logical pixels: `move +100` shifted every column right by exactly 100 | Measured 2026-12-02 on 0.57.2 | `lib/touch.lua` |
| Loading a plugin (`hyprctl plugin load`, `hyprpm reload`) reloads the config | Measured 2026-12-02 on 0.57.2: binds added with `eval` were gone after the load | `conf/autostart.lua` |
| A switch bind (`switch:on:<name>`) fires only on a change, and `hl.get_devices()` carries no switch state | Measured 2026-12-02 on 0.57.2 | `lib/tablet.lua` |
| A layer rule's `ignore_alpha` is a hard cut-off for the blur, not a fade: a Noctalia bar capsule at opacity 0.40 under `ignore_alpha = 0.5` passed 100% of the stripes behind it at their unblurred contrast; at 0.76 it passed 0.5% | Measured 2026-11-15 on 0.57.2 | `noct-check bar-pill`, `noct-check bar-pill-config` |
| `hl.dsp.window.move({ x, y, window = "address:0x…" })` and `hl.dsp.window.resize({ x, y, window = … })` place and size a floating window in absolute layout pixels | Verified 2026-11-15 on 0.57.2 | `noct-check bar-pill` |
| `hyprctl reload` picks up a newly created `generated/colors.lua` | Unconfirmed — Hyprland reloads on config change, but whether it watches `require`d files is not known, hence the explicit reload | `40-templates.toml` |

## Noctalia

| Fact | Established | Held by |
|---|---|---|
| A dmenu provider gets **~2 seconds** before SIGTERM (exit 143), and the launcher then shows "No results found" with no partial list and no visible error. Undocumented | Measured 2026-08-18 | [018](decisions/018-providers-get-two-seconds.md), `noct-check provider-run` |
| A provider's whole result line is **displayed**, both sides of the tab — so there is nowhere in it to hide a payload | 2026-08-18 | `bin/noct-common.sh` |
| **5.7.0:** `exec` gets `{selection}` and `{query}` **already shell-quoted** (`v5.7.0:src/launcher/dmenu_provider.cpp:38`); 5.6.0 inserted them raw. Quotes written around `{selection}` reach the script as text, the map lookup misses, and every pick silently does nothing — on 5.7.0 that was /aout, /bt, /net and the rest until the quotes came off | Read 2026-12-14 in the v5.6.0 and v5.7.0 source; fixed 2026-12-14 on 5.7.0 | `tests/lint.sh launcher-exec`, `noct-check provider-exec` |
| `noctalia config validate` **does** check widget keys: it names an unknown setting and rejects a value outside a key's allowed set. This is the fastest way to discover a widget's real schema, and how the one in this repo was derived | Disproven-then-verified 2026-08-18 | `10-bar.toml` |
| A bar capsule group is named with `id`, not `name`. `name` validates as an unknown setting and `group:<id>` then matches nothing | Disproven 2026-08-18 | `10-bar.toml` |
| `capsule_fill` and `capsule_opacity` are accepted, appear in `config export merged`, and are **ignored** for group capsules, which draw as opaque `surface_variant`. Verified by setting the fill to `#ff0000` and watching nothing turn red. Radius, padding and thickness do apply | Disproven 2026-08-18 on 5.0.0-beta.8 — **no longer true on 5.5.0**, see below | [009](decisions/009-the-bar-is-three-capsules.md) |
| `capsule_border` colours nothing on its own. The only width available is `border_width`, which outlines the *bar* — and with an invisible bar that draws a full-width line above and below the capsules | Disproven 2026-08-18 on 5.0.0-beta.8 — **a group's own `border` works on 5.5.0**, see below | `10-bar.toml` |
| `margin_ends` is the only width lever for the bar, in absolute pixels, shared across monitors. `"25%"` is not a percentage (flat 88px). `monitor = "DP-3"` validates and is ignored | Disproven 2026-08-20 on 5.0.0-beta.8 — **no longer true on 5.5.0**, see below | [009](decisions/009-the-bar-is-three-capsules.md) |
| **5.5.0:** a `[[bar.default.capsule_group]]`'s `fill` and `opacity` are honoured. A red fill drew `(255,0,0)` at 1.0 and `(183,4,8)` at 0.7 over a dark backdrop. Its `border` and `border_width` outline the capsule itself | Measured 2026-11-15 on 5.5.0 | [028](decisions/028-the-bar-is-one-pill.md), `noct-check bar-pill` |
| **5.5.0:** the group's `foreground` overrides every member's own `color`, not just the default — it took the `primary` off the control-centre button. Colour widgets one at a time | Measured 2026-11-15 on 5.5.0 | `10-bar.toml` |
| **5.5.0:** `margin_ends` takes a percentage, and it is **per end**: `"40%"` gave a 384px bar on a 1920px screen, its right edge at x = 1152 | Measured 2026-11-15 on 5.5.0 | [028](decisions/028-the-bar-is-one-pill.md) |
| **5.5.0:** `[bar.default.monitor.<name>]` with `match = "<connector>"` overrides only the keys it sets and inherits the rest. A new file in `~/.config/noctalia` holding one was live within 1.5s, no restart, and beat a `margin_ends` the Settings UI had set | Measured 2026-11-15 on 5.5.0 | [028](decisions/028-the-bar-is-one-pill.md) |
| **5.5.0:** every config reload destroys and recreates the bar (`[bar] creating #0 "default" on …` in the journal each time), so a config written on every content change would rebuild the bar each time. The workspace indicator was still missing 2s after a reload in three captures out of four | Observed 2026-11-15 on 5.5.0 | [028](decisions/028-the-bar-is-one-pill.md) |
| **5.5.0:** the Settings UI saves to `~/.local/state/noctalia/settings.toml`, which loads after every file in `~/.config/noctalia` and wins — a `capsule_group` list there replaces the file's whole list | Measured 2026-11-15 on 5.5.0 (`config export merged`) | `noct-check bar-pill-config` |
| **5.5.0:** bar `shadow = true` draws nothing for a bar with `background_opacity = 0`: the strip beside the pill came out unchanged | Measured 2026-11-15 on 5.5.0 | `10-bar.toml` |
| The workspace widget draws the workspaces that **exist**; there is no key for a fixed row | 2026-08-18 | [017](decisions/017-workspaces-stay-dynamic.md) |
| `auto_hide` is **not a pointer-proximity reveal**. With it confirmed true in `config export merged` the bar collapses to a strip at the screen edge and stays collapsed with the pointer parked inside that strip — at the top row and a few pixels down, on `top` and on `overlay`, with and without reserved space. Whatever it gates, it is not proximity, which is why the hot edge is polled in `lib/bar.lua` instead. **Caveat:** the pointer was placed by warping and then nudging with relative motion events, not by a hand on a mouse; if a hand-moved pointer does reveal it, that poll can be deleted in favour of one config key | Disproven 2026-08-19 on 5.0.0-beta.8 | [008](decisions/008-the-bar-is-event-driven.md), `lib/bar.lua` |
| The **built-in kitty template writes `themes/noctalia.conf` and rewrites `kitty.conf`** to include it, clobbering the tracked symlink | Disproven 2026-08-18 | `noct-check kitty-untouched` |
| Excluding `kitty` from `builtin_ids` is **not** enough to stop it. It ran anyway, eleven seconds before Noctalia saved `settings.toml` — the GUI's copy of `builtin_ids` loads last and wins. `noctalia msg templates-apply` does not reproduce it, so a correct config file is no evidence the built-in is off | Disproven 2026-08-19 | [010](decisions/010-glass-is-the-terminal-only.md) |
| A user template may share a name with a built-in id (`kitty`, `hyprland`) without colliding — both render while the id is absent from `builtin_ids`. Read alongside the row above | Verified 2026-08-18 | `40-templates.toml` |
| `colors.tertiary` is available to a user template and renders to real hex (`#ffffff` on noirblaze), so the border gradient has a second role to use | Verified 2026-08-18 | `templates/hyprland-colors.lua` |
| The colour roles `kitty-colors.conf` uses (`terminal_*`, `primary`, `outline_variant`) all render to real hex, no leftover placeholders | Verified 2026-08-18 | `templates/kitty-colors.conf` |
| `noctalia msg greeter-sync` **does not exist**; appearance sync to the greeter is a GUI action | 2026-08-19 | [016](decisions/016-greetd-instead-of-plasmalogin.md) |
| Panel layer namespaces (`noctalia-panel`, `-attached-panel`, `-window-switcher`) | Taken from Noctalia's own blur layer rule, not documented | `lib/bar.lua` |
| `[keybinds]` chord names (`ctrl+k`, `iso_left_tab`) | Format documented, these exact names **not confirmed** | `00-shell.toml` |
| dmenu `prefix` is a bare word (`"ssh"` → `/ssh`) | Docs contradict themselves — one example page shows `"/cmd"` | `20-launcher.toml` |
| `control-center` is hyphenated while other widget ids are snake_case | Matches upstream doc titles, which are genuinely inconsistent | `10-bar.toml` |
| Built-in template ids (`qt`, `kcolorscheme`, …) | Taken from CachyOS's shipped config; verify with `noctalia theme --list-templates` | `40-templates.toml` |
| A `post_hook` is run through a shell, so `${VAR:-default}` expands | Docs say hooks are rendered then executed; shell semantics **assumed** | `40-templates.toml` |
| `colors_changed` fires on a scheme change and not only a wallpaper change | Documented as "after the theme palette is resolved". If it turns out to be wallpaper-only, call `noct-glass apply` from `noct-theme act` instead | `50-glass.toml` |
| Custom palettes are read from `~/.config/noctalia/palettes/<name>.json` | Documented; the exact key set came from the docs example | `palettes/noirblaze.json` |
| `[plugins].enabled` activates the wallhaven plugin declaratively | Documented, but the plugin system is beta; `noctalia msg plugins enable noctalia/wallhaven` is the fallback | `60-wallpaper.toml` |

## kitty

| Fact | Established | Held by |
|---|---|---|
| `background_opacity` is applied **at startup only** — with a fresh `SIGUSR1`, running kitties reloaded colours and not opacity. `dynamic_background_opacity yes` is what lifts that (157.5 → 255.0) | Disproven 2026-08-18, fixed 2026-08-19 | [010](decisions/010-glass-is-the-terminal-only.md), `noct-check kitty-live` |
| kitty accepts `-e` as a compatibility alias, undocumented in `--help`. foot, alacritty, ghostty, konsole and xterm take it too, so `in_terminal` can use one form for all of them | Disproven 2026-08-18 | `bin/noct-common.sh` |
| kitty is the one window that fades its background and leaves its **text** alone | 2026-08-19 | [010](decisions/010-glass-is-the-terminal-only.md) |

## Browsers

| Fact | Established | Held by |
|---|---|---|
| Zen's profile root is `~/.config/zen`, not `~/.zen` — which does not exist. The Zen half of `--browsers` had never landed a file | Disproven 2026-08-18 | `install/manifest/browsers.tsv` |
| A Firefox-family browser reads `user.js` exactly **once**, at startup | 2026-08-18 | `tests/lib/probe.sh` |
| A page tinted to match a window is invisible on the pages you actually visit: all four browsers composited at 0.85, 0.00 apart, on an ordinary page. A tint under the page area only shows where the page paints nothing itself | Measured 2026-08-19 | [013](decisions/013-zen-is-translucent-unmatched.md) |
| Brave-specific policy names (`BraveRewardsDisabled`, `BraveAIChatEnabled`, …) are less stable than Chromium's | `brave://policy` is the check | `browsers/brave/policies.json` |

## Packaging and the session

| Fact | Established | Held by |
|---|---|---|
| Every package name in the manifest resolves on CachyOS, and the AUR fallback was never reached | Verified 2026-08-18. No longer true from 2026-11-12: `mdcat` is AUR-only | `./install.sh --check` |
| `shelly install standard/aur --no-confirm` authenticates through **polkit**, so it needs an agent: in a bare TTY it fails and the pacman path takes over | 2026-08-18 | [015](decisions/015-pacman-first.md) |
| `noctalia-greeter-session` is the greetd entry point | From upstream's README; the path is resolved with `command -v` rather than hardcoded | [016](decisions/016-greetd-instead-of-plasmalogin.md) |
| `fisher` exists as a package | If not, the installer warns rather than failing; install it by its documented one-liner and rerun | `install/manifest/packages.tsv` |
| `uwsm start -S -F hyprland.desktop` is the right invocation | Adapted from `start-hyprland`; the original is kept as a fallback in the same file | `config/fish/auto-Hypr.fish` |
| yazi's `%s` opener placeholder is still current | Carried over verbatim from a working config rather than modernised. Still the documented form in 26.9.1, with `%s1` for the first file, and rules match on `url =` | `config/yazi/yazi.toml` |
| `ya pkg add` and `ya pkg upgrade` write `package.toml` through a symlink and leave the link in place; `ya pkg install` deploys the pinned revisions without rewriting it, and is safe to rerun | Measured 2026-11-12, yazi 26.9.1 | `config/yazi/package.toml`, `do_yazi_plugins` |
| Wallhaven result counts hold over time | Measured 2026-08-15; the 21:9 Dragon Ball supply was 4 and can only grow | `wallpapers.conf` |

## Measurement itself

Two ways a reading can be **meaningless rather than wrong**. Both are handled by
skipping, never by concluding.

| Fact | Established | Held by |
|---|---|---|
| A locked screen invalidates every pixel measurement. `grim` photographs the lock screen without complaint: locked, `kitty-live` read 138.9 before and after and reported that kitty ignores `SIGUSR1`; unlocked, the same run measured 157.5 → 255.0. The pixel checks now notice that a window forced to full white did not come back near 255 | Measured 2026-08-19 | `tests/checks/50-glass.sh`, `60-kitty.sh` |
| A tiled probe can land somewhere unmeasurable. On a 3440x1440 + 1920x1080 pair the tape probe opened as the second row of a column on the short monitor, 942px of window starting at y=966 of 1080 — 114px against a 150px floor. Every pixel check skipped, and the message blamed motion. It now reports where the probe actually is | Disproven 2026-08-19 | `tests/lib/probe.sh` |
| `hyprctl monitors` reports a monitor's `width`/`height` **before its transform** — `HDMI-A-1` answers 1920x1080 while occupying 1080x1920 under `transform = 3` — but window coordinates are in the transformed space. `noct_window_geom` clipped against the raw pair, so every y past 1080 on that screen read as off the edge and `glass-visible`, `glass-legible`, `blur-stacks`, `browser-glass` and `column-hop` skipped rather than failed. The axes are swapped for odd transforms now, in `noct_window_geom` and in `noct-glass`'s `backdrop()` | Fixed 2026-09-15; the swap is verified against a synthetic `transform = 3` monitor (patch was empty, now 756x700) | `tests/lib/probe.sh`, `bin/noct-glass` |
| **Scale is not applied to a capture patch, and has never been measured.** `noct_window_geom` treats window coordinates and grim's PNG pixels as the same units, which holds at `scale = 1` and is what both machines run. Whether `grim -o` writes panel pixels or logical ones on a *scaled* output is unknown, so the patch is presumed wrong there | **Open**, 2026-09-15 | [TODO.md](../TODO.md) |

## Facts that stopped mattering

Kept because they are the reasoning behind a gap, and a gap invites a rebuild.

| Fact | Why it no longer matters |
|---|---|
| `zen_transparency_color` tints Zen (measured: a 0.75 pref composited as 0.82 on reddit), and defines the background variable on an element below `:root` so a stylesheet cannot override it from above | Superseded by a generated stylesheet 2026-08-18, then moot 2026-08-19 — nothing tints Zen at all. [013](decisions/013-zen-is-translucent-unmatched.md) |
| `:root .browserStack > browser` loses a specificity fight with the transparency mod (0-2-1 against the mod's `!important` 0-3-1); beatable with `#main-window …` plus a tripled `:root` | Moot 2026-08-19. Having to win that fight silently, every time the mod changes its selector, is one of the reasons the approach went. [013](decisions/013-zen-is-translucent-unmatched.md) |
| Whether setting `mod.sameerasw.*` from `user.js` reaches the Zen mod | Never resolved, and no longer asked. If you ever go back to driving a mod from a pref, this is still unconfirmed |
| Firefox may resolve a symlinked `userChrome.css` before relative `@import`s, so an import next to a repo-linked sheet would look in the repo and fail silently | Avoided rather than confirmed, and moot since nothing generates a stylesheet. Worth remembering before ever linking one out of this repo |

## Adding to this

A fact belongs here when it is about somebody else's software, it was surprising,
and something in this repo depends on it. Give it the date and the version, and
name the check that holds it — a row with no check is a fact that will rot.

If there is no check and one is possible, the check is the better contribution.
