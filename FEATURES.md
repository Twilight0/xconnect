# xconnect Comprehensive Feature Reference, Parity & Roadmap

This document serves as the single authoritative reference for **`xconnect`**, detailing active features, interface parity between the CLI (`xconnectctl`) and GTK3 GUI (`xconnect-app`), protocol capability audit status, and the development roadmap.

---

## 1. Feature Parity Matrix

Both `xconnectctl` and `xconnect-app` communicate directly with the core Vala daemon over D-Bus (`org.xconnect`), ensuring full functional parity across interfaces.

| Feature / Action | CLI (`xconnectctl`) | GUI (`xconnect-app`) | Protocol Capability & Status |
|---|---|---|---|
| **Device Discovery** | `xconnectctl list-devices` | Left sidebar list | `kdeconnect.identity` (UDP/mDNS) ✅ |
| **Device Specs & Info** | `xconnectctl show-device <target>` | Device details panel | Permanent Unique Device ID (`/org/xconnect/device/<id>`) ✅ |
| **Smart CLI Targeting** | Supports `0`, `Galaxy`, `80eece...`, path | Click device list item | Dynamic D-Bus path resolution ✅ |
| **Initiate Pairing** | `xconnectctl pair <path>` | **Pair** button | `kdeconnect.pair` (`pair: true`) ✅ |
| **Accept Pairing** | `xconnectctl accept <path>` | **Accept** dialog button | `kdeconnect.pair` (`pair: true`) ✅ |
| **Reject Pairing** | `xconnectctl reject <path>` | **Reject** dialog button | `kdeconnect.pair` (`pair: false`) ✅ |
| **Unpair / Forget** | `xconnectctl remove <path>` | **Unpair / Forget** button | `kdeconnect.pair` (`pair: false`) ✅ |
| **Verification Key** | Printed in CLI output | Displayed in GTK dialog | SHA-256 (Public DERs + Timestamp) ✅ |
| **Battery Telemetry** | `xconnectctl battery <path>` | Battery meter widget | `kdeconnect.battery` ✅ |
| **Cellular Network Info** | `xconnectctl show-connectivity <path>` | Signal strength meter | `kdeconnect.connectivity_report` ✅ |
| **Find My Phone** | `xconnectctl find <path>` | **Ring Phone** button | `kdeconnect.findmyphone.request` ✅ |
| **Share File** | `xconnectctl share-file <path> <file>` | **Send File...** picker | `kdeconnect.share.request` ✅ |
| **Share URL** | `xconnectctl share-url <path> <url>` | **Send Link** entry | `kdeconnect.share.request` ✅ |
| **Share Text** | `xconnectctl share-text <path> <text>` | **Send Text** entry | `kdeconnect.share.request` ✅ |
| **Send SMS** | `xconnectctl send-sms <path> <num> <msg>` | SMS composer dialog | `kdeconnect.sms.request` ✅ |
| **Clipboard Sync** | Automatic / D-Bus | Automatic / Tray toggle | `kdeconnect.clipboard` ✅ |
| **Remote Touchpad / Mouse** | Automatic / D-Bus | Touchpad listener | `kdeconnect.mousepad` (libxtst) ✅ |
| **Remote Presentation Pointer**| Automatic / D-Bus | Presentation controls | `kdeconnect.presenter` ✅ |
| **Remote Run Command** | Automatic / D-Bus | Action buttons | `kdeconnect.runcommand` ✅ |
| **MPRIS Media Control** | Automatic / D-Bus | Media player widget | `kdeconnect.mpris` ✅ |
| **System Volume Control** | Automatic / D-Bus | Volume slider | `kdeconnect.systemvolume` ✅ |
| **Lock Device / Screen** | Automatic / D-Bus | **Lock** button | `kdeconnect.lock.request` ✅ |
| **Telephony Call Mute** | Automatic / D-Bus | **Mute Ringtone** button | `kdeconnect.telephony.request_mute` ✅ |
| **Screensaver Inhibit** | Packet parsing / D-Bus signal | Partial; desktop inhibitor backend pending | `kdeconnect.screensaver.inhibit` 🛠️ |
| **Virtual Monitor** | Not planned | No virtual display/RDP backend | `kdeconnect.virtualmonitor.request` ❌ |
| **Notification Mirroring** | `xconnectctl notifications <path>` | Notification history panel | `kdeconnect.notification` ✅ |
| **Notification Actions** | `xconnectctl interact <path> <id> <act>` | Action buttons (`\|` separated) | `kdeconnect.notification.action` ✅ |
| **Notification Dismissal** | `xconnectctl dismiss <path> <id>` | Notification row `X` button | `kdeconnect.notification` (cancel) ✅ |
| **Messenger Emoji Fallback**| Automatic | Automatic | Smart Emoji Sniffer + `RemoteInput` ✅ |
| **Cinnamon Inline Reply** | Native D-Bus signal | Integrated inline entry | `NotificationReplied` & `RemoteInput` ✅ |
| **Systemd Service Control** | `xconnectctl start-daemon`/`stop-daemon` | Service launcher | systemd user unit ✅ |

---

## 2. Complete Protocol Capability Audit

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.battery` | ✅ | battery.vala + battery-proxy.vala |
| `kdeconnect.clipboard` | ✅ | clipboard.vala + clipboard-proxy.vala |
| `kdeconnect.clipboard.connect` | ✅ | clipboard.vala: handles initial connection handshake & content |
| `kdeconnect.connectivity_report` | ✅ | connectivity-report.vala + connectivity-report-proxy.vala |
| `kdeconnect.contacts.request_all_uids_timestamps` | ❌ | Pending Roadmap (Priority 3) |
| `kdeconnect.contacts.request_vcards_by_uid` | ❌ | Pending Roadmap (Priority 3) |
| `kdeconnect.contacts.response_uids_timestamps` | ❌ | Pending Roadmap (Priority 3) |
| `kdeconnect.contacts.response_vcards` | ❌ | Pending Roadmap (Priority 3) |
| `kdeconnect.digitizer` | ❌ | Stylus pen & pressure digitizer (Priority 3) |
| `kdeconnect.digitizer.session` | ❌ | Stylus pen session management (Priority 3) |
| `kdeconnect.findmyphone.request` | ✅ | findmyphone.vala + findmyphone-proxy.vala |
| `kdeconnect.lock.request` | ✅ | lockdevice.vala + lockdevice-proxy.vala |
| `kdeconnect.mousepad.request` | ✅ | mousepad.vala (remote trackpad touch input via libxtst) |
| `kdeconnect.mousepad.echo` | ❌ Not planned | Latency testing echo is out of scope |
| `kdeconnect.mousepad.keyboardstate` | ❌ Not planned | CapsLock/NumLock synchronization is out of scope |
| `kdeconnect.mpris` | ✅ | mpris.vala + mpris-proxies.vala |
| `kdeconnect.mpris.request` | ✅ | mpris.vala + mpris-proxies.vala |
| `kdeconnect.notification` | ✅ | notification.vala + notification-proxy.vala |
| `kdeconnect.notification.request` | ✅ | notification.vala + notification-proxy.vala |
| `kdeconnect.notification.action` | ✅ | notification.vala: action buttons via libnotify & xconnectctl |
| `kdeconnect.notification.reply` | ✅ | notification.vala: Cinnamon NotificationReplied & RemoteInput |
| `kdeconnect.notification.cancel` | ✅ | notification.vala: xconnectctl dismiss & GUI cancel |
| `messenger.emoji_reaction_fallback` | ✅ | notification.vala: Smart Emoji Sniffer for com.facebook.orca |
| `kdeconnect.ping` | ✅ | ping.vala + ping-proxy.vala |
| `kdeconnect.presenter` | ✅ | presenter.vala + presenter-proxy.vala |
| `kdeconnect.runcommand` | ✅ | runcommand.vala + runcommand-proxy.vala |
| `kdeconnect.runcommand.request` | ✅ | runcommand.vala + runcommand-proxy.vala |
| `kdeconnect.screensaver.inhibit` | 🛠️ Partial | Packet parsing and D-Bus signal only |
| `kdeconnect.sftp` | ❌ | Pending Roadmap (Priority 1: Top Priority) |
| `kdeconnect.sftp.request` | ❌ | Pending Roadmap (Priority 1: Top Priority) |
| `kdeconnect.share.request` | ✅ | share.vala + share-proxy.vala |
| `kdeconnect.share.request.update` | ❌ | Real-time transfer progress updates |
| `kdeconnect.shareinputdevices` | ❌ Not planned | Superseded by scrcpy input sharing |
| `kdeconnect.shareinputdevices.request` | ❌ Not planned | Superseded by scrcpy input sharing |
| `kdeconnect.sms.request` | ✅ | telephony.vala (send SMS) |
| `kdeconnect.sms.request_conversation` | ❌ | Pending Roadmap (Priority 2: Medium Priority) |
| `kdeconnect.sms.request_conversations` | ❌ | Pending Roadmap (Priority 2: Medium Priority) |
| `kdeconnect.sms.request_attachment` | ❌ | Pending Roadmap (Priority 2: Medium Priority) |
| `kdeconnect.sms.messages` | ❌ | Pending Roadmap (Priority 2: Medium Priority) |
| `kdeconnect.sms.attachment_file` | ❌ | Pending Roadmap (Priority 2: Medium Priority) |
| `kdeconnect.systemvolume` | ✅ | systemvolume.vala + systemvolume-proxy.vala |
| `kdeconnect.systemvolume.request` | ✅ | systemvolume.vala + systemvolume-proxy.vala |
| `kdeconnect.telephony` | ✅ | telephony.vala + telephony-proxy.vala |
| `kdeconnect.telephony.request_mute` | ✅ | telephony.vala: send_mute() mutes call ringtone |
| `kdeconnect.virtualmonitor.request` | ❌ Not planned | No virtual display/RDP backend |

---

## 3. Development Roadmap & Priorities

### 🥇 Priority 1: SFTP Remote Filesystem Access (Top Priority)
`kdeconnect.sftp` + `kdeconnect.sftp.request`

Mount phone filesystem on PC via SFTP over Wi-Fi. Request SFTP server port & password from phone, parse response, mount storage via `sshfs` / `gio mount sftp://...`, and manage unmount lifecycle on disconnect.
- [ ] Implement `sftp.vala` packet handler and `sftp-proxy.vala` D-Bus interface
- [ ] Add `mount-sftp` / `unmount-sftp` CLI commands to `xconnectctl`
- [ ] Add **Mount Phone Storage** button to `xconnect-app` GUI

### 🥈 Priority 2: Medium Priority Features

#### SMS Conversation Threads & MMS
`kdeconnect.sms.request_conversations` + `sms.request_conversation` + `sms.messages` + `sms.request_attachment` + `sms.attachment_file`

Full SMS/MMS conversation thread history, reading past text messages, and downloading attached photos/files.
- [ ] Implement thread list handler and conversation message stream parser
- [ ] Expose thread history and message streams over D-Bus
- [ ] Add `list-conversations` and `show-conversation` CLI commands
- [ ] Add interactive SMS chat view tab to `xconnect-app` GUI

#### Generic App Reaction Fallback Engine
`messenger.emoji_reaction_fallback` / Configurable Package Rules

Extend the Messenger Smart Emoji Reaction Fallback into a configurable engine for any Android app (e.g., Instagram, Facebook Lite) that uses `PendingIntent.getActivity()` action buttons blocked by Android OS background activity launch restrictions.
- [ ] Add configurable package list (`fallback_apps=com.facebook.orca,com.instagram.android`) in `xconnect.conf`
- [ ] Intercept blocked action buttons prior to transmission and route sniffed reaction emojis via `RemoteInput` reply

### 🥉 Priority 3: Low Priority Features
* **Contacts Sync (`kdeconnect.contacts.*`):** Fetch phone contact address book metadata and vCards to resolve contact names and avatars.
* **Digitizer / Stylus Pen Tablet (`kdeconnect.digitizer.*`):** Pressure-sensitive pen & tilt input for digital drawing apps (Krita/GIMP).
* **Share Input Devices (`kdeconnect.shareinputdevices.*`):** Not planned; scrcpy provides the preferred input-sharing path.
* **Mousepad Echo & Keyboard State (`kdeconnect.mousepad.echo` / `keyboardstate`):** Not planned; latency testing and CapsLock/NumLock synchronization are out of scope.
