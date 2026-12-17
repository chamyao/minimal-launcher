# Minimal Launcher

Olauncher-style launcher for iPhone (iOS 17+).

- **Home:** clock, date and your first 8 apps. Long-press to edit. **Swipe up** for the drawer: all apps with the search box focused. Search matches anywhere in the name ("tt" finds Settings)
  and once exactly one app matches, it opens. Return opens the top match.
- **Widget:** medium (4 names) or large (8 names), text-only on black. Tapping
  a name goes through the launcher for a split second, then opens the app.
- **edit** (bottom right): add, rename, reorder and delete apps. Each app needs
  a link (like `spotify://`). If it has none, leave the link blank and make a
  Shortcut named `Open <Name>` with one Open App action.

## Build

1. Install Xcode from the Mac App Store and open it once.
2. `brew install xcodegen`, then `xcodegen generate` in this folder.
3. Open `MinimalLauncher.xcodeproj`. For both targets, go to Signing &
   Capabilities and pick your Personal Team. If a bundle ID is taken,
   change `com.chamyao.launcher` everywhere (including the App Group).
4. Plug in the iPhone, select it, and press Run. On the phone, turn on
   Settings → Privacy & Security → Developer Mode, then trust your
   developer certificate under Settings → General → VPN & Device Management.

## On the phone

- Action button: Settings → Action Button → App → Launcher.
- Widget: long-press the home screen → Edit → Add Widget → Launcher.
- With a free account the app stops opening after 7 days; press Run in Xcode
  again (or use SideStore) to renew it.

## Tsumego

A second app in the same project: the 233 small Maeda tsumego (no side longer
than 8 lines), each turned so the corner is bottom left. It opens on the problem
viewer; answers are only entered under **Submit** (tap a point, then
"Submit answer"), which checks Black's first move against the book's correct
lines. Problem data: `Tsumego/maeda.json`, made from goban-trainer's
`data/books/maeda-tsumego-part-*.json`. Every build publishes `Tsumego.ipa`
next to `Launcher.ipa` and lists both in the SideStore source.

## Camera button (Launcher Cam)

`LauncherCam` is a tiny stand-in camera app so the iPhone's Camera Control
button can open Launcher. It carries the lock-screen capture extension and a
Control Center control, and whenever it comes to the front it opens
`minimallauncher://`.

SideStore can't install apps with extensions under `Extensions/`, so install
`https://chamyao.github.io/minimal-launcher/LauncherCam.ipa` with Sideloadly
(it's not in the SideStore source). Open it once to allow camera access, then
choose it under Settings → Camera → Camera Control → Launch Camera.
Launcher itself stays in SideStore.
