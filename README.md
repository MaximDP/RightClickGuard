# RightClickGuard

RightClickGuard is a lightweight macOS menu bar utility. It lets the first right-click through, then ignores subsequent right-clicks for one second to filter accidental duplicate inputs from a faulty mouse.

## Getting started

1. Build the app from source using the instructions below, then open `dist/RightClickGuard.app`.
2. Select **Install and launch at login** (`Installer et ouvrir à la connexion`). The app copies itself once to `~/Applications` and relaunches from that permanent location.
3. Grant RightClickGuard permission in **System Settings > Privacy & Security > Accessibility**.
4. The mouse icon in the menu bar turns green when protection is active.

The app is locally signed (ad hoc), but is not notarized. If macOS prevents it from opening, check your Privacy & Security settings and allow the app only after reviewing its source code.

The default delay is one second. The menu lets you choose 0.25, 0.5, 1, 1.5, or 2 seconds, pause protection, and see how many clicks have been filtered. **Launch at login** (`Ouvrir à la connexion`) uses a persistent local launch agent and requires neither an Apple signing certificate nor reinstallation at subsequent logins.

The current app interface is in French; original menu labels are included here to make setup easier.

## Privacy

The filter processes only right-click events. The counter is kept in memory, and the selected delay is saved in local preferences. There is no telemetry, network connection, or transmission of mouse events. macOS requires Accessibility permission to filter clicks.

## Uninstalling

Disable **Launch at login** (`Ouvrir à la connexion`), quit the app, delete it, and revoke its Accessibility permission.

## Building from source

macOS 13 or later and Apple's developer tools are required.

```sh
chmod +x build-app.sh
./build-app.sh
```

See the [quick start guide](Guide%20RightClickGuard.md) for additional setup and usage details.
