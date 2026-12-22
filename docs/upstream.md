# Upstream

Ikigai maintains its AI-assisted patches downstream; the Smithay destroyed-role guard is the
one sent so far, merged as smithay#2174 on 2026-09-21. See the [fork policy and maintenance decision](review-2026-09.md#fork-policy-and-maintenance).
The technical notes below describe dependencies and workarounds, not a submission roadmap.

What Ikigai works around that belongs in COSMIC, and what it would take to fix there.
Each entry: the symptom, where the workaround lives, the fix, and the size. Ordered by
what a fork would earn first. Started 2026-09-13; every entry re-checked against epoch-1.8.0 of cosmic-comp,
xdg-desktop-portal-cosmic and cosmic-settings-daemon (smithay e3d461a, cosmic-protocols
32283d7) on 2026-09-13, which is what Arch ships. The runitbackdev forks were rebased onto
upstream master on 2026-09-18 (cosmic-comp 651f701f, smithay d3427dc4, cosmic-protocols
c0cff4db, xdg-desktop-portal-cosmic 2f41161, cosmic-settings-daemon ac61900); nothing
upstream since 1.8.0 touches an entry below, and the portal's handler and the daemon's
greeter sync are unchanged at those revs. Rebased again on 2026-09-29 (cosmic-comp 9f746ea3,
smithay 3b133491 upstream, cosmic-protocols c0cff4db unchanged, xdg-desktop-portal-cosmic
38ddd40b, cosmic-settings-daemon f22461b1): of the ten cosmic-comp commits only 50c170c3
touches a fork commit, see the autoscroll entry; the Smithay fork is a plain mirror now.
Rebased again on 2026-10-31 (cosmic-comp eeca8b09, past epoch-1.11.0, smithay 8a27023 as upstream
pins it; the portal and daemon forks untouched, the flake installs nixpkgs' 1.11.0 of both): the
Smithay-pin commit is gone, upstream's own pin is past the merged fix; upstream grouped cursor
hiding into `cursor_hide` and reworked the cursor module, which only moved the pan-cursor
test; the build moved from make to just. Nothing upstream since touches an entry below.
Rebased again on 2026-12-12 (cosmic-comp 5035d8af, 37 commits past epoch-1.12.0, which nixpkgs
ships; the other forks untouched and still not consumed). Six conflicts, all where upstream had
rewritten the lines next to ours: the cursor loader now takes its names from cursor-icon's
`alt_names` (the pan shapes go through the same `cursor_names`), `cursor_size` landed beside
the autoscroll config arm, `add_output` takes the seats and the zoom state, and the output a
seat falls back to when its own is unplugged is upstream's built-in panel, after the
configured primary and before the first one added. Upstream moved keyboard focus on a click
from the press to the release (4e0995f9); a middle press held back for autoscroll takes
focus the same way. Upstream ec674cd7 repairs focus when nothing is focused and a session
lock is up, which is the entry "Keyboard focus never reaches a lock surface" below;
`shell/Lock.qml` keeps its exclusive layer until that has been seen to work without it.
Upstream now reads the cursor theme from the COSMIC theme first (85a8874a) and
`XCURSOR_THEME` only when the theme names none, which Ikigai's does not. Also in: the
toplevel-handle VRAM leak fix (7c90e4cc), no panic when every output goes or one returns
(46419bf3), no frame committed while DPMS is off (b3de54d2). Nothing upstream touches the
Xwayland primary retry or the failed page flip on wake. `just comp-test` passes.
Rebased again on 2026-12-22 (cosmic-comp 2a9fa03a, smithay f9782754 as upstream pins it). The
other forks carry nothing and were fast-forwarded to upstream the same day (cosmic-protocols
7410f60f, xdg-desktop-portal-cosmic d48ec8b5, cosmic-settings-daemon 966416c8, smithay master);
the flake still installs nixpkgs' portal and daemon. One conflict, in the `set_focus` commit:
upstream 93efbab6 keeps the keyboard on the lock surface while locked and moves it there when
nothing valid holds it, so ours now covers exclusive layers only.

## cosmic-comp

### A commit after a layer-shell role is destroyed kills the client

Qt's Wayland plugin hides a layer-shell window by destroying the role and then committing
a null buffer. Smithay's commit hook stays on the surface after the role goes and cosmic-comp
answers the commit with a protocol error, so every Qt layer-shell client died the first
time it hid a window. Until 2026-09-14 Ikigai carried a patched `libQt6WaylandClient.so`,
rebuilt by a pacman hook on every qt6-base upgrade. Vicinae turns layer-shell off on any
desktop named COSMIC because of the same bug, so its unit gets `XDG_CURRENT_DESKTOP=Ikigai`;
that stays, since Vicinae keys on the name, not on the bug. Upstream: smithay#1979 closed on
2026-09-21 by Ikigai's smithay#2174; cosmic-comp#1590 is still open.

Fixed on the fork 2026-09-13 and upstream 2026-09-21: Smithay returns early from the
`wlr_layer` and `session_lock` pre-commit hooks once the role object is dead, the check
Drakulix named as acceptable in smithay#1979 (`72b699d8` on the fork, `ed563d93` upstream as
smithay#2174). Since 2026-09-29 cosmic-comp's first fork commit pins upstream Smithay master
and the runitbackdev/smithay fork carries nothing. `just comp-test` is the proof:
stock Qt survives six hide/show cycles and two lock cycles under the fork and dies on the
first of each under stock. The Qt rebuild is gone with it; Qt is nixpkgs' stock package.

### `set_focus` ignores exclusive layer surfaces for one frame

`Shell::set_focus` (`src/shell/focus/mod.rs` 192) hands keyboard focus straight to a
window. The rule that an exclusive layer surface owns focus lives only in `refresh_focus`
(`focus_target_is_valid`, 624 onward), which runs once per loop and takes it back. Any activate request while an
exclusive overlay is up, a late one from the shell's own switch or an app raising itself,
gives the overlay a keyboard leave and enter a few milliseconds apart. The Alt+Tab card
used to read the leave as "something took over" and cancel; since 2026-09-13 it ignores
focus loss instead (`shell/Switcher.qml`). The launcher and lock make the same assumption
and could see the same blink.

Fixed on the fork 2026-09-15: the overlay rule is one function shared by both, and
`set_focus` keeps the focus-stack append but leaves the keyboard alone while an overlay is
up, so the window is next once it goes. A few lines. Not sent upstream yet. Since the
2026-12-22 rebase it leaves session locks to upstream's own check (93efbab6).

### In kiosk mode the child's exit goes unnoticed until something else wakes the loop

`cosmic-comp <command>` checks `try_wait` on the child at the end of every event-loop
iteration (`src/lib.rs` 225) and nothing else. With no clients left and no input, the loop
sleeps and the compositor outlives its command indefinitely; a stray connection to its
socket is enough to make it exit. Showed up in `just comp-test`, whose lock test ends with
the client's clean exit and nothing after it. Fixed on the fork 2026-09-14: a
`calloop::signals` source for SIGCHLD that does nothing but wake the loop, registered only
when a command was given. A dozen lines plus calloop's `signals` feature. Not sent upstream.

### No move or resize in cosmic-toplevel-management

The protocol activates, minimizes, maximizes and moves windows between workspaces, and that
is what `shell/Restore.qml` puts back after a restart. Exact position and size of a
floating window cannot be set, so restore places by workspace and state only.

Fix: a `set_geometry` request on `zcosmic_toplevel_manager_v1` in cosmic-protocols, its
handler in cosmic-comp, and the bridge sending it. About a day.

### Keyboard focus never reaches a lock surface on an empty desktop

cosmic-comp moves focus to a lock surface only while repairing a focus that became invalid.
With nothing focused it never does, and the password field would need a click.
`shell/Lock.qml` takes focus with an exclusive layer first, locks, then drops the layer.

Fix: set focus to the lock surface when the lock takes effect. Small.

### The pointer is painted into captures whatever the client asked (unconfirmed)

ext-image-copy-capture lets the client say whether cursors go in, and `shell/Shot.qml`
maps a blank-cursor overlay on every screen before grim runs on the assumption that
cosmic-comp ignores it. The code says otherwise: `image_copy_capture/render.rs` 432 reads
`session.draw_cursor()` and picks `CursorMode::None` without it, in 1.7.0 and 1.8.0 alike,
and grim 1.5.0 only sets `paint_cursors` with `-c`. A `grim` versus `grim -c` diff on
2026-09-13 showed no cursor either. Re-test with the overlay removed and the pointer parked
on a still screen before writing anything; the workaround may simply be unnecessary.

### A failed page flip on wake rewrites the output config

On NVIDIA (610.57 open) a DisplayPort monitor leaves the bus when it sleeps and waking
is a hotplug. cosmic-comp's first page flip after the modeset fails with EINVAL,
`Config::read_outputs` logs "Failed to switch primary-plane scanout flags", the outputs
are written Disabled, the next pass logs "Broken config, all outputs disabled" and
generates preferred modes at 60 Hz in connector order into `outputs.ron`. 1.8.0 has the
same code (`config/mod.rs` 404, `backend/kms/mod.rs` 1246); its only change here sorts
the fallback layout by connector name. `ikigai-outputs` (`session/src/bin/ikigai-outputs.rs`) remembers the layout and
puts it back.

Fix: retry the flip before declaring the config broken, and never persist a config the
driver rejected once. Medium; needs the hardware to test.

### Middle-click paste has no off switch

Primary selection is offered to every client and Ghostty, Qt and COSMIC apps have no
per-app switch. On the fork since 2026-09-15: `primary_selection` in cosmic-comp-config,
on by default; off, the global goes through Smithay's `new_with_filter` with a filter
that admits no client, read from an `AtomicBool` the config reload sets, so it takes
effect for every client that connects from then on. Ikigai's system config turns it off.
Not sent upstream yet; would want a Settings toggle.

### Middle-click autoscroll with pan cursors

Windows-style autoscroll everywhere. Was per-app: Zen through policy, the Chromium apps
through a blink flag; GTK, Qt and COSMIC apps had nothing. Only the compositor can do it
everywhere with the cursor, since it owns pointer position, cursor image and the frame
clock.

On the fork since 2026-09-14, off by default (`middle_click_autoscroll` in
cosmic-comp-config; Ikigai's system config turns it on): a middle press over a window
becomes an `AutoscrollGrab` (`src/shell/grabs/autoscroll.rs`) that holds the press back.
Released inside the dead zone the press and release are delivered together, an ordinary
click. Past the dead zone a timer emits continuous axis events to the surface under the
press every 8 ms at Chromium's `0.000008 * d^2.2` px/ms per axis, the pointer moves freely
with the client keeping focus as under an implicit grab, and the cursor is one of nine pan
shapes loaded by name (`pan-all`, `pan-n`, `pan-ne`, ...) with the resize arrows and
`all-scroll` as fallbacks (`CursorShape` in `backend/render/cursor.rs`). Windows with an
active pointer constraint, app ids in `exclude`, and presses with Super held are passed
through. Escape ends one: upstream `50c170c3` (2026-09) cancels only the grabs it
recognises by type, and `AutoscrollGrab` is on that list. Ikigai draws the pan cursors
(`cursors/ikigai`: its own origin ring, Bibata's arrow turned eight ways). Not sent upstream
yet; a feature, not a fix, and the config key would want a Settings page.

### A layer surface with no output goes to the pointer's monitor

`new_layer_surface` (`src/wayland/handlers/layer_shell.rs`) places a surface that names
no output on `seat.active_output()`, which follows the pointer. New toplevels use
`focused_or_active_output()`, the keyboard's. Vicinae names no output, so with two
monitors its window went wherever the mouse rested while the shell's card dropped on
the focused window's screen: Vicinae with no card on one, an empty card on the other.

Fixed on the fork 2026-09-15: layer surfaces take the keyboard's output too, the
pointer's only when nothing has focus. The card holds exclusive focus while it drops,
so Vicinae lands on it. One line. Not sent upstream yet.

### The Xwayland primary is lost after an output comes back

`update_xwayland_primary_output` (`src/xwayland.rs`) runs as soon as an output is
(re)added, but Xwayland learns of the wl_output over the wire and has no RandR output
by that name yet, so Smithay's `set_randr_primary_output` fails with "The provided
output wasn't known to Xwayland" and nothing tries again. Every wake from sleep on this
box logs it three or four times and the X screen has no primary until re-login. Unity's
X11 backend then takes RandR output 0 as the only display: with the primary at 2560,0
(DP-3 at the origin) CRACK's cursor was drawn against a screen that ends at 2560 and
never showed on the primary. `xrandr --output DP-2 --primary` on `:0` is the
session-local workaround; the game must be restarted to re-enumerate.

Fixed on the fork 2026-10-31: on `OutputUnknown` retry every 100 ms for up to 3 s,
replacing any pending retry. Not sent upstream yet; the cleaner version lets Smithay
report RandR output changes so the compositor re-applies on the event.

### Not yet diagnosed

- `Failed to render texture ..., import for wrong devices DrmNode { ty: Render }` in the
  compositor log while the switcher's previews are captured (2026-09-12). Two GPUs on
  this box; the bridge's thumbnail capture may be handed a buffer from the wrong render
  node. Harmless so far.
- New windows open on the active output, which follows keyboard focus, so after login or
  a wake they landed wherever the compositor put focus, and `shell/Screens.qml` nudged
  focus to the primary. On the fork since 2026-09-15: `primary_output` in
  cosmic-comp-config, the output a seat falls back to when its own has gone or none has
  been picked yet, and that becomes the seat's when it appears; the shell writes
  `monitor` through to it. The nudge stays as a belt for a compositor without it.

## xdg-desktop-portal-cosmic

### A window share outlives its window

Share a window in Discord and close that window: the stream stays up on the last frame.
cosmic-comp sends `stopped` on the capture session; the portal's handler
(`src/wayland/mod.rs` 724, "TODO signal users of session in some way?", unchanged in 1.8.0) sets a flag and
the PipeWire thread quits, but nothing emits `Closed` on the
`org.freedesktop.impl.portal.Session` object. `closed` is only sent from the `Close`
method (`src/main.rs` 122), so the frontend never tells the app and Chromium's capturer
treats "no frame" as temporary. GNOME and KDE emit `Closed` here. PR #291 (merged
2026-04-01) made the portal survive the event instead of crashing and left
this. No issue filed.

Fix, about 40 lines: give `ScreencastThread` a stopped notification (a oneshot fired in
`process` next to the existing `thread_stop_tx.send`), spawn a task at the end of
`capture_from_sources` that awaits it, and have it do what `Close` does: build a
`SignalEmitter` for the session path, emit `closed`, remove the interface, run the close
callback. Guard on `closed` against a client `Close` racing it. Keep quitting the loop
rather than `stream.disconnect()`, which the PR notes segfaults.

## cosmic-settings-daemon

"Failed to sync with greeter" (`src/main.rs` 495) on every start: it writes state for cosmic-greeter and
Ikigai's greeter reads nothing there. Noise only. A patch would make the greeter sync
optional or quiet when the greeter directory is absent.
