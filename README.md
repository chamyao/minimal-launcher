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
