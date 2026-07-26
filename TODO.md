# xconnect Capability Audit

Phone: Galaxy A53 5G (KDE Connect for Android)

## Legend

| Icon | Meaning |
|------|---------|
| ✅ | Implemented and registered |
| ⚠️ | Handler exists, no D-Bus proxy (cannot register bus handler) |
| ❌ | Not implemented |

---

## Capabilities Reported by Phone

### Battery

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.battery` | ✅ | battery.vala + battery-proxy.vala |

### Clipboard

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.clipboard` | ⚠️ | clipboard.vala exists, **no clipboard-proxy.vala** |
| `kdeconnect.clipboard.connect` | ❌ | |

### Connectivity Report

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.connectivity_report` | ✅ | connectivity-report.vala + connectivity-report-proxy.vala |

### Contacts

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.contacts.request_all_uids_timestamps` | ❌ | |
| `kdeconnect.contacts.request_vcards_by_uid` | ❌ | |
| `kdeconnect.contacts.response_uids_timestamps` | ❌ | |
| `kdeconnect.contacts.response_vcards` | ❌ | |

### Digitizer (remote input)

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.digitizer` | ❌ | |
| `kdeconnect.digitizer.session` | ❌ | |

### Find My Phone

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.findmyphone.request` | ✅ | findmyphone.vala + findmyphone-proxy.vala |

### Lock Device

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.lock.request` | ✅ | lockdevice.vala + lockdevice-proxy.vala |

### Mousepad / Remote Keyboard

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.mousepad.request` | ✅ | mousepad.vala + mousepad-proxy.vala |
| `kdeconnect.mousepad.echo` | ❌ | |
| `kdeconnect.mousepad.keyboardstate` | ❌ | |

### MPRIS / Media Control

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.mpris` | ✅ | mpris.vala + mpris-proxies.vala |
| `kdeconnect.mpris.request` | ✅ | |

### Notification

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.notification` | ✅ | notification.vala + notification-proxy.vala |
| `kdeconnect.notification.request` | ✅ | |
| `kdeconnect.notification.action` | ❌ | |
| `kdeconnect.notification.reply` | ❌ | |

### Ping

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.ping` | ✅ | ping.vala + ping-proxy.vala |

### Presenter / Remote Presentation

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.presenter` | ✅ | presenter.vala + presenter-proxy.vala |

### Remote Commands (Run Command)

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.runcommand` | ⚠️ | runcommand.vala exists, **no runcommand-proxy.vala** |
| `kdeconnect.runcommand.request` | ⚠️ | |

### Screensaver Inhibit

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.screensaver.inhibit` | ⚠️ | screensaver-inhibit.vala exists, **no screensaver-inhibit-proxy.vala** |

### SFTP / File System Access

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.sftp` | ❌ | |
| `kdeconnect.sftp.request` | ❌ | |

### Share / File Transfer

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.share.request` | ✅ | share.vala + share-proxy.vala |
| `kdeconnect.share.request.update` | ❌ | |
| `kdeconnect.shareinputdevices` | ❌ | |
| `kdeconnect.shareinputdevices.request` | ❌ | |

### SMS / Telephony

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.sms.request` | ❌ | |
| `kdeconnect.sms.request_conversation` | ❌ | |
| `kdeconnect.sms.request_conversations` | ❌ | |
| `kdeconnect.sms.request_attachment` | ❌ | |
| `kdeconnect.sms.messages` | ❌ | |
| `kdeconnect.sms.attachment_file` | ❌ | |

### System Volume

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.systemvolume` | ✅ | systemvolume.vala + systemvolume-proxy.vala |
| `kdeconnect.systemvolume.request` | ✅ | |

### Telephony (Calls)

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.telephony` | ✅ | telephony.vala + telephony-proxy.vala |
| `kdeconnect.telephony.request_mute` | ❌ | |

### Virtual Monitor

| Capability | Status | Notes |
|---|---|---|
| `kdeconnect.virtualmonitor.request` | ✅ | virtual-monitor.vala + virtual-monitor-proxy.vala |

---

## Summary

| Count | Category |
|-------|----------|
| 14 | ✅ Implemented and working |
| 4 | ⚠️ Handler exists but no D-Bus proxy (cannot register bus handler) |
| 26 | ❌ Not implemented |

## Why 4 handlers fail to register

The warning `cannot register bus handler for X` comes from `packethandlers-proxy.vala:67`. The function `new_device_capability_handler()` uses a `switch` on the packet type string and returns a matching proxy class. These 4 capabilities have handler source files (e.g. `clipboard.vala`) but are **missing two things**:

1. **No proxy class file** (e.g. `clipboard-proxy.vala` does not exist) — no class implementing `PacketHandlerInterfaceProxy` with `[DBus]` annotations, `bus_register()`, and D-Bus-exposed methods.
2. **No `case` entry** in the `switch` inside `packethandlers-proxy.vala` — so the code falls through to `default` and logs the warning.
