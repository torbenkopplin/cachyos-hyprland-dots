# 030 — Touch gestures come from hyprgrass, and the keyboard is summoned

**Settled 2026-12-02** on an HP ENVY x360 15-eu0xxx, kernel 7.3.6-3-cachyos,
Hyprland 0.57.2, hyprgrass at its 0.57.2 pin (`50e1660`), squeekboard 1.43.1.
Status: in force. Amends [002](002-hyprland-config-is-lua.md): one plugin, for
the one thing the compositor cannot do.

| Gesture | Does |
|---|---|
| 3 fingers sideways | scrolls the tape, under the fingers |
| 3 fingers up / down | the workspace above / below, under the fingers |
| 4 fingers down, a quarter of the screen | closes the window under them |
| hold 3 fingers, drag | moves the window under them (floating: under the fingers; tiled: it swaps into the place of the tiled window they are over) |
| hold 4 fingers, drag | resizes the window under them (tiled: column width and row height) |
| swipe up from the bottom edge | shows the on-screen keyboard |
| swipe in from a side edge, or unfold | hides it |

`lib/touch.lua` is the gestures, `lib/tablet.lua` the keyboard and the fold.
On a machine with a touchscreen, `lib/touch.lua` runs `hyprpm reload` at
session start. Loading the plugin reloads the config, which is when it finds
`hl.plugin.hyprgrass` and registers. Without the plugin both modules register
nothing and the config loads as before; without a touchscreen hyprpm is not run.

Every gesture that acts on a window picks the one under the fingers, not the
focused one: hyprgrass holds the touches back, so Hyprland never focuses what
they land on. Close is therefore Lua too, and loses the built-in action's live
shrink.

## Why a plugin

Hyprland 0.57.2 has no touchscreen gestures beyond a one-finger edge swipe for
workspaces. `hl.gesture()` is touchpad-only, and Lua gets no touch events
(`hl.on()`'s event list has none). Touch is on the internal event bus, which
only a plugin can subscribe to.

A daemon reading `/dev/input` was the alternative. It needs the user in the
`input` group, which lets every process read the keyboard. It can't stop the app
under the fingers from getting the same touches, and it can't drag a window
smoothly. hyprgrass holds touches back until it knows whether they are a
gesture, and never sends three fingers or more to the app at all.

The cost: the plugin is built against one Hyprland. After an upgrade it fails
to load, hyprpm says so in a notification, and `hyprpm update` rebuilds it. The
config doesn't break; the gestures are just missing until then.

## Why the drags are Lua, not hyprgrass's own

hyprgrass's live gestures report touchpad units: a full monitor width is
`gestures:workspace_swipe_distance` (300). Hyprland's built-in `move`, `resize`
and `scroll_move` actions take those as pixels, so a window trails the finger
at about a sixth of its speed. `lib/touch.lua` converts the motion back to pixels.
The workspace swipe needs no conversion: it compares the same units with the
same distance.

hyprgrass's long-press mouse binds would drag 1:1, but they start the drag
before moving the pointer under the fingers (`src/GestureManager.cpp`
`handleDragGesture`, then `dragGestureUpdate` warps). So the drag picks up
whichever window the pointer was last over. Measured 2026-12-02: it moved the
wrong window. The Lua gesture finds the window under the fingers itself.

Two fingers are not used for anything. hyprgrass passes two-finger touches to
the app after 40 ms, and a two-finger hold opened the app's context menu before
the gesture could take the touches back.

## The fold is visible now

[026](026-rotation-follows-the-sensor.md) found no signal for the fold on kernel
7.2.9. On 7.3.6 `amd_sfh_tabletmode` adds "AMD SFH tablet mode switch", and it
fires: four folds on 2026-12-02 gave on, off, on, off. Only changes can be heard.
The state itself is readable through `EVIOCGSW`, but only by the `input` group, and
Hyprland's device objects carry no state. So unfolding hides the keyboard, and
nothing is decided from the fold at login.

## Settled against

**Showing the keyboard on text focus while folded.** Squeekboard does that by
itself with `org.gnome.desktop.a11y.applications screen-keyboard-enabled`. On
2026-12-02 it showed once and not again in that session. Not investigated; a
`SetVisible false` from the hide swipe had come in between. It also comes up for every focused terminal, because a terminal keeps
its text input on, vim's normal mode included. The swipe was enough.

**Hiding with the same bottom-edge swipe.** A touch that starts on squeekboard
types: hyprgrass never holds touches on the top and overlay layers, so it can't
keep a key press from reaching the keyboard. Hiding starts at a side edge instead.

**A patched hyprgrass for the long-press drag.** The fix is a pointer warp before
the bind runs. But hyprpm builds the commit pinned for each Hyprland version, so
it would be a fork to re-pin after every upgrade until upstream takes it.
