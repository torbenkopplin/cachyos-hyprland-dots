# cachyos-hyprland-dots

A keyboard-first, distraction-free Hyprland setup for CachyOS, based on
[CachyOS/cachyos-hypr-noctalia](https://github.com/CachyOS/cachyos-hypr-noctalia).

- **Hyprland Lua config** — `hyprland.lua` + `conf/` + `lib/`, no plugins.
- **Built-in scrolling layout** with **niri / PaperWM navigation**: `hjkl` moves
  focus, and running out of windows continues into the next workspace
  (vertically) or the next monitor (horizontally) instead of stopping dead.
- **A bar you summon** — hidden while you work, revealed when a shell panel
  opens, and shaped like the rest of the desktop: one glass pill, as wide as
  what is in it, rather than a slab.
- **One palette, everywhere** — wallpaper-derived, rendered into the terminal,
  GTK, Qt and the window borders, live.
- **System control from the launcher** — audio devices, Bluetooth, networks,
  power profiles, screen brightness and colour schemes, all without a mouse.

```sh
# fresh machine, one command
bash <(curl -fsSL https://raw.githubusercontent.com/torbenkopplin/cachyos-hyprland-dots/master/bootstrap.sh) --all

# already cloned
./install.sh --all          # or just ./install.sh to link configs only
./install.sh --dry-run      # see it first
```

Then copy `config/hypr/host.lua.example` to `~/.config/hypr/host.lua` and put
your monitors in it. That and `~/.config/noctalia/glass.local.conf` (from
`glass.local.conf.example`) are the two machine-specific files, and neither is
tracked — everything else is the same on every machine on purpose.

Already installed somewhere, and want what you just pushed from the other
machine:

```sh
./install.sh --update       # pull, relink, and re-apply it to the running session
```

---

## The keys that matter first

`SUPER` throughout, written `M`. **Arrows work anywhere `hjkl` does.**

| Key | Action |
|---|---|
| **tap `SUPER`** | Launcher |
| `M + H J K L` | Move focus — off the end of the tape goes to the next monitor, off the end of a column to the next workspace |
| `M + SHIFT + H J K L` | The same, dragging the window along |
| `M + CTRL + H J K L` | The same for the whole column it sits in |
| `M + 1…9`, `0` | Workspace *n* **on the monitor you are looking at** |
| `M + SHIFT + 1…9` | Send the window there |
| `M + T` / `Return` | Terminal |
| `M + BackSpace` / `Q` | Close window |
| `M + O` / `I` | Pull the next window into this column / push it back out |
| `M + +` / `-` | Cycle column width |
| `M + CTRL + T` | `/theme` — switch colour scheme |
| `M + CTRL + A` | `/design` — switch the whole look (Glass, Flat) |
| `M + W` | Wallpaper picker |
| `M + Escape` | Session menu |

`SHIFT` always means "bring the window with you". `CTRL` on the same four keys
moves the whole **column** — reorder it along the tape, and at the end of the
tape it goes to the next workspace — and, with a letter, opens the launcher
already filtered to one system-control provider: `O`utput, `I`nput,
`B`luetooth, `N`etwork, `P`ower, `S`creen brightness, `T`heme.

**[→ the full keymap](docs/keymap.md)**

---

## How it fits together

```
                    monitor 1                     monitor 2
              ┌───────────────────────┐     ┌──────────────────────┐
   ws 1       │  col0   col1   col2 ▸ │     │  col0   col1  ▸      │
              ├───────────────────────┤     ├──────────────────────┤
   ws 2       │  col0   col1 ▸        │     │  col0 ▸              │
              └───────────────────────┘     └──────────────────────┘
                        │                             │
             K/J walk workspaces          H/L crosses to the next monitor
```

A workspace is an infinite horizontal tape of columns; a column is a vertical
stack of windows; workspaces stack vertically per monitor. Every direction
always means something, which is what makes `hjkl` navigation total.

Each monitor owns a band of ten workspace ids (1–10, 11–20, …), so a number key
always means "the *n*-th workspace of the screen I am looking at". Workspaces
stay dynamic — one exists while something is on it.

Colours come from the wallpaper:

```
   wallpaper ──► Noctalia palette ──► templates ──► app configs ──► reload
```

`/theme` (`M + CTRL + T`) switches between that, ten built-in palettes, and
your own — **noirblaze** ships here, ported from the neovim colourscheme.
`/design` (`M + CTRL + A`) swaps the shape and material along with the palette:
**Glass** is the look described below, **Flat** is square, opaque and Gruvbox.
Frosted glass is the terminal and nothing else. The compositor can frost every
window, but it cannot tell a window's text from its background and fades both, so
that was dropped on 2026-08-19: apps are opaque and kitty — the one window that
fades its background and leaves its text alone — keeps all of it. `SUPER+SHIFT+G`
still cycles the whole desktop through it if you want the old look for a while.

Idle has one owner (Noctalia): lock at 10 minutes, screen off at 15, suspend at
30, and anything playing video holds all three off.

**[→ design notes](docs/design.md)** — the navigation model, and the five
non-obvious things (why tapping `SUPER` is safe, how the bar knows when to
appear, how edges are detected, why workspace numbers are arithmetic, and why
only one thing may own idle).

**[→ colours, wallpapers and glass](docs/theming.md)**

**[→ decisions](docs/decisions/README.md)** — every choice with the date and the
measurement that settled it, and a table of the things that were built, measured
and dropped. Read that table before rebuilding one of them.

**[→ upstream facts](docs/upstream.md)** — what Hyprland 0.56 and Noctalia
5.0.0-beta.8 actually do, as opposed to what their docs say. Start here when
something looks correct and does nothing.

---

## What is where

```
config/hypr/       hyprland.lua, conf/ (options, look, input, rules, binds …),
                   lib/ (nav, ws, bar, supertap)
config/umbriel/    the same keys and look on Umbriel, for trying it out
config/noctalia/   00-shell … 70-idle, palettes/, templates/
config/kitty/      kitty.conf and two kittens
config/fish/       config.fish, plugins, frozen theme colours
bin/noct-*         the launcher providers, the glass level, the wallpaper fetcher
browsers/          policies and user.js for Brave, Chromium, Firefox, Zen
install.sh         the installer's front door: flags, and the order steps run in
install/manifest/  what gets deployed — links, packages, units, browser files
install/lib/       the engine that reads them
docs/              keymap, design notes, theming, install, decisions
TESTING.md         post-install checklist — only what a person has to judge
tests/             noct-check (needs a session), lint.sh and install-fakeroot.sh
                   (need nothing); tests/README.md
```

To change almost anything, start in **`config/hypr/conf/options.lua`**.

**[→ install, packages and switching between setups](docs/install.md)**

---

## Requirements

Hyprland **≥ 0.55** for the Lua config and the built-in scrolling layout
(developed against 0.56), Noctalia **5.x** — not `noctalia-shell` 4.x — and
neovim 0.12+ if you use the companion config. `~/.local/bin` must be on `PATH`,
since the launcher runs its providers through `sh -lc`.
