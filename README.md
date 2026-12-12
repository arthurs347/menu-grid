# MenuGrid

MenuGrid is a native macOS menu bar app that tidies your menu bar. Pick the menu bar icons you
want to put away, and MenuGrid hides them from the menu bar and keeps them in a grid. Click the
MenuGrid icon to open a dropdown with that grid, then click any icon in it to open that app's
menu as usual.

- One grid icon in the menu bar, with a dropdown grid of your stored icons
- Choose which apps' icons are stored with a simple on/off switch per icon
- Clicking an icon in the grid opens its real menu or popover
- Shows the real icons (with Screen Recording access) or the apps' icons (without it)
- Icons from newly launched apps are picked up automatically
- Adjustable grid columns and Launch at Login

Requires **macOS 14 Sonoma or later**.

## Build and run

You need Xcode 15 or later (or the matching Command Line Tools).

```sh
git clone https://github.com/arthurs347/menu-grid.git
cd menu-grid
./scripts/build-app.sh
open build/MenuGrid.app
```

To keep it, drag `build/MenuGrid.app` into `/Applications` and open it from there.

To work on the code in Xcode, open `Package.swift`. Note that permissions are granted to the
`.app` bundle, so for testing permissions use the bundle built by the script.

### Code signing and permissions

macOS ties Accessibility and Screen Recording access to the app's code signature. The build script
signs the app ad hoc by default, which changes on every rebuild, so after a rebuild macOS may show
MenuGrid as allowed but still refuse access. If that happens, remove MenuGrid from the list in
System Settings (select it and click −) and add it again.

To avoid this, sign with a stable certificate, for example your free Apple Development certificate
from Xcode:

```sh
security find-identity -v -p codesigning     # list your certificates
CODESIGN_IDENTITY="Apple Development: Your Name (TEAMID)" ./scripts/build-app.sh
```

## Permissions

MenuGrid asks for these on first launch. You can also grant them from **Settings** (right-click
the MenuGrid icon, then Settings…).

| Permission | Required? | What it's used for |
| --- | --- | --- |
| **Accessibility** | Yes | Listing other apps' menu bar icons, opening their menus when you click them in the grid, and moving icons in and out of the grid. |
| **Screen Recording** | Optional | Taking a picture of each menu bar icon so the grid shows the real icon. Without it the grid shows each app's icon instead. Nothing is recorded or saved to disk. |

Where to find them: **System Settings → Privacy & Security → Accessibility** and
**System Settings → Privacy & Security → Screen & System Audio Recording**. macOS often needs
MenuGrid to be quit and reopened before Screen Recording access takes effect.

## Using MenuGrid

- **Click** the grid icon to open the grid. Click an icon in the grid to open its menu.
- **Right-click** (or Option-click) the grid icon for options: Open Grid, Show Stored Icons in Menu
  Bar, Settings…, Quit.
- In **Settings**, turn on **Store in grid** next to any icon to move it into the grid, and turn it
  off to put it back in the menu bar.

### Arranging icons by hand

MenuGrid adds a thin divider line just left of its grid icon. Every icon to the **left** of the
divider is stored in the grid; icons to the right stay in the menu bar. To arrange icons yourself:

1. Right-click the grid icon and choose **Show Stored Icons in Menu Bar**.
2. Hold **⌘ Command** and drag icons to the left or right of the divider.
3. Right-click the grid icon and choose **Hide Stored Icons**.

Use this if moving an icon from Settings doesn't work for a particular app.

## How it works

macOS doesn't let one app take another app's menu bar icon, so MenuGrid uses the same divider
technique as other menu bar managers:

1. **Hiding.** MenuGrid owns two menu bar items: the grid button and a divider to its left. To hide
   stored icons, the divider grows to 10,000 points wide, which pushes every icon to its left off
   the edge of the screen. To show them, it shrinks back to a thin line.
2. **Finding icons.** The Accessibility API exposes each app's menu bar icons (the
   `AXExtrasMenuBar` attribute), with their names and positions. An icon is stored if it sits left
   of the divider.
3. **Moving icons.** Turning on **Store in grid** simulates a ⌘-drag of the icon across the
   divider, exactly what you would do by hand.
4. **Showing icons.** With Screen Recording access, ScreenCaptureKit takes a picture of each icon's
   window while it is visible. Light icons (for a dark menu bar) are shown on a dark tile so they
   stay readable.
5. **Clicking icons.** Clicking an icon in the grid briefly reveals the stored icons, presses the
   icon through the Accessibility API (or with a simulated click if the app doesn't support that),
   and hides the stored icons again once its menu or popover closes.

## Known limitations

- **Not tested on a real Mac yet.** The first version was written in an environment without macOS;
  it is compile-checked on a macOS GitHub Actions runner, but behavior (hiding, moving, clicking,
  capturing) still needs to be tried on a real machine.
- Some system icons, like the clock and Control Center, can't be moved by any app.
- Moving icons from Settings simulates a ⌘-drag and can fail for some apps or layouts. MenuGrid
  says so when it happens, and you can drag the icon by hand (see above).
- Opening a stored icon briefly shows the stored icons in the menu bar, and the bar shifts while
  its menu is open.
- When an app launches, MenuGrid briefly reveals stored icons to check where the new icon landed.
- On MacBooks with a notch, icons that don't fit beside the notch are hidden by macOS itself.
- Multiple displays: positions are read for the menu bar on the main display.

## Project layout

```
Package.swift                  Swift package (macOS 14+)
Resources/Info.plist           App bundle info (menu bar only app, no Dock icon)
scripts/build-app.sh           Builds and signs build/MenuGrid.app
Sources/MenuGrid/
  MenuGridApp.swift            Entry point and app delegate
  AppController.swift          Glue: popover, settings window, storing, clicking, syncing
  AppState.swift               Observable state and saved preferences
  StatusBarController.swift    Grid button and divider in the menu bar
  MenuBarScanner.swift         Finds menu bar icons with the Accessibility API
  MenuBarActions.swift         Presses and ⌘-drags icons, inspects open menus
  IconCapturer.swift           Captures icon images with ScreenCaptureKit
  Permissions.swift            Accessibility and Screen Recording checks
  Views/GridView.swift         The dropdown grid
  Views/SettingsView.swift     Icon picker, permissions and options
```
