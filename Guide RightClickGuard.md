# RightClickGuard: quick start guide

## Installation

1. Quit any previous version of RightClickGuard.
2. Build the app from source (see the [README](README.md)), then open `dist/RightClickGuard.app`.
3. Select **Install and launch at login** (`Installer et ouvrir à la connexion`). RightClickGuard copies itself once to your `~/Applications` folder, then relaunches from that permanent location.
4. In **System Settings > Privacy & Security > Accessibility**, grant permission to **RightClickGuard**. The icon turns green as soon as protection is active.

The app is locally signed, but is not notarized. Check your Privacy & Security settings if macOS prevents it from opening. The current interface is in French; original menu labels are included for reference.

## How it works

- The first right-click is passed through normally.
- Any additional right-click within the next second is blocked.
- Left-clicks, scrolling, and mouse movement are unaffected.
- The menu lets you choose a delay between 0.25 and 2 seconds, pause protection, and see the number of unwanted clicks blocked.
- **Launch at login** (`Ouvrir à la connexion`) remains enabled across sessions. Installation is only needed once; you do not need to keep or reopen the downloaded archive.

A one-second delay also intentionally prevents rapid right-button double-clicks. If this gets in your way, try setting the delay to 0.5 seconds.

## Uninstalling

Disable **Launch at login** (`Ouvrir à la connexion`), quit RightClickGuard from its menu, and move the application to the Trash. You can then revoke its permission in Accessibility settings.

RightClickGuard runs entirely locally, with no internet connection or data collection.
