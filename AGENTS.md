# MenuGrid
A menu bar app that hides chosen menu bar icons and shows them in a grid. Native Swift. This repository is public.

## Commands

- Build: `./scripts/build-app.sh`, then `open build/MenuGrid.app`
- Check: `scripts/check.sh`. Run it before merging. CI also builds the app. There are no automated tests

## Structure

- `MenuBarScanner.swift` finds icons, `MenuBarActions.swift` presses and moves them, and `StatusBarController.swift` owns the divider

## Rules

- Never leave icons hidden when the app quits or fails.
- Screen Recording stays optional. Without it, show each app's icon.
- Don't save pictures of the menu bar.
- Never commit personal details or signing identities.

## Traps

- Test permissions with the built `.app`, not from Xcode.
- Rebuilding changes the ad hoc signature, so macOS can show access as allowed but refuse it. Remove and re-add the app, or set `CODESIGN_IDENTITY`.
- Moving icons simulates a Command-drag, which fails for some apps. Keep the message that explains moving them by hand.
