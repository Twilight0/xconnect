# Changelog

## [2.4.2-1] - 2026-08-24

### Fixed
- Add missing Vala source files (`ScreenMirrorProxy`, `ScreenMirror`, `ClipboardProxy`, `RunCommandProxy`, `ScreensaverInhibitProxy`, and `xconnectctl` D-Bus interfaces) to `meson.build`.
- Fix `has_active_connected_device()` in `devicemanager.vala` referencing non-existent `is_connected` property.
- Update GUI application version string to 2.4.2.

## [2.4.1-1] - 2026-08-22

### Fixed
- Preserve pairing state across reconnects and compute symmetric verification key correctly for protocol v8+ handshakes.
- Add D-Bus network discovery refresh on network changes to improve device visibility.
- Fix build failure `ScreenMirrorProxy` type not found by ensuring generated DBus proxies are included in the build.
- Rename package from `xconnect-app` to `xconnect` (`provides`/`conflicts`/`replaces` `xconnect-app`) and align local PKGBUILD to build from local files.

## [2.4.0-1] - 2026-08-10

### Added
- ADB device control for locking, APK installation, and screen mirroring via optional `scrcpy` and `android-tools` dependencies.
- `xconnectctl lock`, `mirror-screen`, `mirror-stop`, and `install-apk` commands.
- Presenter fullscreen key and pointer sensitivity configuration.
- MPRIS discovery across split desktop session buses.
- Optional Wayland input paths using `wtype` and `ydotool`.

### Changed
- Presenter remote now displays a fullscreen click-through pointer overlay.
- Unicode keyboard input uses X11 Unicode composition for non-ASCII characters.
- Capability and handler registration is refreshed across reconnects.

### Notes
- Wayland input and Presenter overlay behavior are documented but untested.
- Virtual monitor, share-input-devices, mousepad echo, and keyboard-state capabilities remain out of scope.

## [2.3.0-1] - 2026-07-31

### Added
- **Persistent Short Device IDs**: D-Bus device object paths use permanent 8-character hex short IDs (`/org/xconnect/device/80eeceab`), remaining persistent across restarts and connection events.
- **Smart CLI Device Targeting**: `xconnectctl` commands support targeting by Short ID (`80eeceab`), Numeric Index (`0`), Device Name (`Galaxy`), or full D-Bus path (`/org/xconnect/device/80eeceab`).
- **Notification Dismissal**: Added `xconnectctl dismiss <target> <nid>` / `dismiss-notification` CLI commands and D-Bus `send_cancel()` interface to cancel phone notifications.
- **Cinnamon Native Inline Reply**: Integrated native inline reply handling with Cinnamon desktop notification applet via `org.freedesktop.Notifications.NotificationReplied` D-Bus signal.
- **Messenger Reaction Emoji Fallback**: Smart Emoji Sniffer for Messenger (`com.facebook.orca`) blocked `Like` actions, routing custom emojis (**❤️**, **🔥**, **💞**, **👍**) via `RemoteInput` reply to bypass Android OS `CanceledException`.
- **Pairing Verification Key**: Protocol v8+ SHA-256 (Public DERs + Timestamp) calculation and display in CLI output and GTK modal dialogs.

### Changed
- Pipe-separated (`|`) action button formatting in `xconnectctl notifications` output.
- Diagnostic logging cleaned up; debug logging suppressed unless `-d`/`--debug` is active.
- Consolidated `FEATURES.md`, `FEATURES_LIST.md`, and `TODO.md` into a single master `FEATURES.md` document.

## [2.2.0-1] - 2026-07-26

### Added
- `Device.send()` packet queue: outgoing packets buffer when channel is not yet secure; flushed automatically after TLS handshake completes (greet and secure_incoming_channel)
- `xconnectctl show-connectivity` / `xconnectctl connectivity` — display phone network type (LTE, etc.) and signal strength
- `xconnectctl ping` / `xconnectctl ping-device` — send ping with custom message
- `PingIface.send_ping()` now takes a `custom_message` parameter, included in the KDE Connect ping packet payload
- GUI (`dbus_client.py`): systemd user bus probe before falling back to session bus — fixes D-Bus connection on split-bus setups (Cinnamon + dbus-broker)
- GUI: `Properties.GetAll` call after creating device, battery, connectivity, lock sub-proxies to populate cached properties

### Fixed
- **Dual-bus root cause**: daemon registers on dbus-broker (`/run/user/1000/bus`) but terminals use a legacy dbus-daemon — `xconnectctl` now probes systemd user bus first, falls back to session bus
- **D-Bus activation file removed** from install (`extra/org.xconnect.service`) — prevents legacy dbus-daemon from auto-spawning a second daemon with no TCP listener
- `connected()` signal moved to `secure_incoming_channel()` right after `is_active = true` — ensures GUI is notified of device connectivity
- Proxy handler classes changed from `class` (internal) to `public class` — fixes D-Bus object registration visibility
- Improved error handling in `DeviceDBusProxy.bus_register_handler()` — catches and logs D-Bus registration failures instead of crashing
- `Device.send()` no longer warns when channel is null; packets queue silently instead
- Ping response includes the original message in the packet body

### Changed
- `Device.activate_with_channel()` superseded by `secure_incoming_channel()` — handles channel replacement and reconnection more cleanly
- `get_xconnect_obj_proxy<T>()` in `xconnectctl` tries systemd user bus first
- Logging level of packet sends raised from `debug` to `GLib.message` for better traceability

### Removed
- D-Bus session service file (`extra/org.xconnect.service`) no longer installed by meson

## [2.1.0-1] - 2026-07-21

### Added
- Renamed package from `mconnect` to `xconnect`
- Faster network discovery with periodic D-Bus refresh
- Symmetric verification key computation (SHA256 of public keys + pairing timestamp, protocol ≥ 8)
- Clipboard watcher and sync via xclip
- Downloads folder configuration
- Rate limit config monitor reload

### Fixed
- Pairing state preservation across restarts
- Device reconnection support

## [2.0.1] - 2026-07-13

### Fixed
- Various pairing and connection stability improvements
