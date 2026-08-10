#!/usr/bin/env python3
"""
D-Bus client for communicating with the xconnect daemon.
Provides Pythonic wrappers around the org.xconnect D-Bus interfaces.
"""

import gi
gi.require_version('Gio', '2.0')
gi.require_version('GLib', '2.0')
from gi.repository import Gio, GLib, GObject
import os, time

_LOG_FILE = os.environ.get("XCONNECT_LOG", "/tmp/xconnect-gui.log")

def log(msg):
    with open(_LOG_FILE, "a") as f:
        f.write(f"{time.strftime('%H:%M:%S')} {msg}\n")
import json
import os

BUS_NAME = "org.xconnect"
MANAGER_PATH = "/org/xconnect/manager"

# D-Bus introspection XML for DeviceManager
MANAGER_IFACE = """
<node>
  <interface name="org.xconnect.DeviceManager">
    <method name="AllowDevice">
      <arg type="s" name="path" direction="in"/>
    </method>
    <method name="DisallowDevice">
      <arg type="s" name="path" direction="in"/>
    </method>
    <method name="RemoveDevice">
      <arg type="s" name="path" direction="in"/>
    </method>
    <method name="ListDevices">
      <arg type="ao" name="result" direction="out"/>
    </method>
    <method name="Refresh"/>
    <method name="AddCustomDevice">
      <arg type="s" name="address" direction="in"/>
    </method>
    <method name="RemoveCustomDevice">
      <arg type="s" name="address" direction="in"/>
    </method>
    <property type="as" name="CustomDevices" access="read"/>
    <property type="s" name="Certificate" access="read"/>
    <method name="GetDownloadsDirectory">
      <arg type="s" name="result" direction="out"/>
    </method>
    <method name="SetDownloadsDirectory">
      <arg type="s" name="directory" direction="in"/>
    </method>
    <signal name="DeviceAdded">
      <arg type="s" name="path"/>
    </signal>
    <signal name="DeviceRemoved">
      <arg type="s" name="path"/>
    </signal>
    <signal name="CustomDevicesChanged">
      <arg type="as" name="devices"/>
    </signal>
  </interface>
</node>
"""

# D-Bus introspection XML for Device
DEVICE_IFACE = """
<node>
  <interface name="org.xconnect.Device">
    <property type="s" name="Id" access="read"/>
    <property type="s" name="Name" access="read"/>
    <property type="s" name="DeviceType" access="read"/>
    <property type="u" name="ProtocolVersion" access="read"/>
    <property type="s" name="Address" access="read"/>
    <property type="b" name="IsPaired" access="read"/>
    <property type="b" name="Allowed" access="read"/>
    <property type="b" name="IsActive" access="read"/>
    <property type="b" name="IsConnected" access="read"/>
    <property type="s" name="Certificate" access="read"/>
    <property type="s" name="CertificateFingerprint" access="read"/>
    <property type="as" name="IncomingCapabilities" access="read"/>
    <property type="as" name="OutgoingCapabilities" access="read"/>
    <method name="Pair"/>
    <method name="AcceptPair"/>
    <method name="RejectPair"/>
    <method name="GetVerificationKey">
      <arg type="s" name="key" direction="out"/>
    </method>
    <signal name="PairRequested">
      <arg type="s" name="fingerprint"/>
    </signal>
  </interface>
</node>
"""

# D-Bus introspection XML for Battery
BATTERY_IFACE = """
<node>
  <interface name="org.xconnect.Device.Battery">
    <property type="u" name="Level" access="read"/>
    <property type="b" name="Charging" access="read"/>
  </interface>
</node>
"""

# D-Bus introspection XML for Ping
PING_IFACE = """
<node>
  <interface name="org.xconnect.Device.Ping">
    <method name="SendPing">
      <arg type="s" name="custom_message" direction="in"/>
    </method>
    <signal name="Ping"/>
  </interface>
</node>
"""

# D-Bus introspection XML for Share
SHARE_IFACE = """
<node>
  <interface name="org.xconnect.Device.Share">
    <method name="ShareFile">
      <arg type="s" name="path" direction="in"/>
    </method>
    <method name="ShareUrl">
      <arg type="s" name="url" direction="in"/>
    </method>
    <method name="ShareText">
      <arg type="s" name="text" direction="in"/>
    </method>
  </interface>
</node>
"""

# D-Bus introspection XML for FindMyPhone
FINDMYPHONE_IFACE = """
<node>
  <interface name="org.xconnect.Device.FindMyPhone">
    <method name="Find"/>
    <signal name="FindMyPhone"/>
  </interface>
</node>
"""

# D-Bus introspection XML for Telephony
TELEPHONY_IFACE = """
<node>
  <interface name="org.xconnect.Device.Telephony">
    <method name="SendSms">
      <arg type="s" name="number" direction="in"/>
      <arg type="s" name="message" direction="in"/>
    </method>
    <method name="Mute"/>
    <signal name="CallReceived">
      <arg type="s" name="summary"/>
      <arg type="s" name="info"/>
    </signal>
  </interface>
</node>
"""

# D-Bus introspection XML for ConnectivityReport
CONNECTIVITY_IFACE = """
<node>
  <interface name="org.xconnect.Device.ConnectivityReport">
    <property type="s" name="CellularNetworkType" access="read"/>
    <property type="i" name="CellularNetworkStrength" access="read"/>
  </interface>
</node>
"""

# D-Bus introspection XML for LockDevice
LOCKDEVICE_IFACE = """
<node>
  <interface name="org.xconnect.Device.LockDevice">
    <property type="b" name="IsLocked" access="read"/>
    <method name="SetLocked">
      <arg type="b" name="lock" direction="in"/>
    </method>
    <method name="SendLockState">
      <arg type="b" name="is_locked" direction="in"/>
    </method>
  </interface>
</node>
"""

# D-Bus introspection XML for SystemVolume
SYSTEMVOLUME_IFACE = """
<node>
  <interface name="org.xconnect.Device.SystemVolume">
    <method name="SendVolume">
      <arg type="s" name="sink_name" direction="in"/>
      <arg type="i" name="volume" direction="in"/>
      <arg type="b" name="muted" direction="in"/>
    </method>
    <method name="SendMaxVolume">
      <arg type="i" name="max_volume" direction="in"/>
    </method>
  </interface>
</node>
"""


class MConnectDBus:
    """Main D-Bus client for communicating with xconnect daemon."""

    def __init__(self):
        self._conn = None
        self._manager = None
        self._devices = {}  # path -> DeviceProxy
        self._device_proxies = {}  # path -> {iface_name: proxy}
        self._connected = False

        self._manager_info = Gio.DBusNodeInfo.new_for_xml(MANAGER_IFACE).interfaces[0]
        self._device_info = Gio.DBusNodeInfo.new_for_xml(DEVICE_IFACE).interfaces[0]
        self._battery_info = Gio.DBusNodeInfo.new_for_xml(BATTERY_IFACE).interfaces[0]
        self._ping_info = Gio.DBusNodeInfo.new_for_xml(PING_IFACE).interfaces[0]
        self._share_info = Gio.DBusNodeInfo.new_for_xml(SHARE_IFACE).interfaces[0]
        self._findmyphone_info = Gio.DBusNodeInfo.new_for_xml(FINDMYPHONE_IFACE).interfaces[0]
        self._telephony_info = Gio.DBusNodeInfo.new_for_xml(TELEPHONY_IFACE).interfaces[0]
        self._connectivity_info = Gio.DBusNodeInfo.new_for_xml(CONNECTIVITY_IFACE).interfaces[0]
        self._lockdevice_info = Gio.DBusNodeInfo.new_for_xml(LOCKDEVICE_IFACE).interfaces[0]
        self._systemvolume_info = Gio.DBusNodeInfo.new_for_xml(SYSTEMVOLUME_IFACE).interfaces[0]

    def _new_proxy(self, name, path, interface, info=None):
        if self._conn:
            return Gio.DBusProxy.new_sync(
                self._conn,
                Gio.DBusProxyFlags.NONE,
                info,
                name,
                path,
                interface,
                None
            )
        else:
            return Gio.DBusProxy.new_for_bus_sync(
                Gio.BusType.SESSION,
                Gio.DBusProxyFlags.NONE,
                info,
                name,
                path,
                interface,
                None
            )

    def _connect_systemd_bus(self):
        """Try connecting to the systemd user bus (dbus-broker) first.

        On split-bus setups (Cinnamon + dbus-broker), the session bus
        (BusType.SESSION) is a legacy dbus-daemon. The xconnect daemon
        registers on dbus-broker via the systemd user service.
        """
        uid = os.getuid()
        bus_addr = f"unix:path=/run/user/{uid}/bus"
        if not os.path.exists(f"/run/user/{uid}/bus"):
            return None
        try:
            return Gio.DBusConnection.new_for_address_sync(
                bus_addr,
                Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT
                | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION,
                None,
                None,
            )
        except Exception:
            return None

    def connect(self):
        """Connect to the xconnect D-Bus service."""
        # Try systemd user bus first, then fall back to session bus
        self._conn = self._connect_systemd_bus()
        if self._conn is None:
            try:
                self._conn = Gio.bus_get_sync(Gio.BusType.SESSION, None)
            except Exception as e:
                log(f"Failed to connect to session bus: {e}")
                self._connected = False
                return False

        try:
            self._manager = self._new_proxy(
                BUS_NAME,
                MANAGER_PATH,
                "org.xconnect.DeviceManager",
                self._manager_info
            )
            self._connected = True
            log("Connected to xconnect D-Bus service")

            # Connect signals
            self._manager.connect("g-signal", self._on_manager_signal)

            # Connect to transfer manager
            try:
                self._transfer_mgr = self._new_proxy(
                    BUS_NAME,
                    "/org/xconnect/transfer",
                    "org.xconnect.TransferManager"
                )
                self._transfer_mgr.connect("g-signal",
                                           self._on_transfer_signal)
            except Exception:
                self._transfer_mgr = None

            # Enumerate existing devices
            self._enumerate_devices()

            return True
        except Exception as e:
            log(f"Failed to connect to xconnect: {e}")
            self._connected = False
            return False

    @property
    def connected(self):
        return self._connected

    def disconnect(self):
        """Disconnect from the daemon."""
        self._conn = None
        self._manager = None
        self._devices = {}
        self._device_proxies = {}
        self._connected = False

    def _on_manager_signal(self, proxy, sender, signal_name, parameters):
        """Handle signals from the DeviceManager."""
        if signal_name == "DeviceAdded":
            path = parameters.unpack()[0]
            self._add_device(path)
            if hasattr(self, '_device_added_callback'):
                self._device_added_callback(path)
        elif signal_name == "DeviceRemoved":
            path = parameters.unpack()[0]
            self._remove_device(path)
            if hasattr(self, '_device_removed_callback'):
                self._device_removed_callback(path)

    def _enumerate_devices(self):
        """List all currently known devices."""
        try:
            result = self._manager.ListDevices()
            for path in result:
                self._add_device(path)
        except Exception as e:
            log(f"Failed to enumerate devices: {e}")

    def _add_device(self, path):
        """Add a device proxy."""
        log(f"_add_device: {path}")
        try:
            dev_proxy = self._new_proxy(
                BUS_NAME,
                path,
                "org.xconnect.Device",
                self._device_info
            )
            self._fetch_all_properties(dev_proxy)
            self._devices[path] = dev_proxy

            # Add capability proxies
            self._device_proxies[path] = {}

            out_caps = dev_proxy.get_cached_property("OutgoingCapabilities")
            in_caps = dev_proxy.get_cached_property("IncomingCapabilities")
            out_list = out_caps.unpack() if out_caps else []
            in_list = in_caps.unpack() if in_caps else []
            cap_list = list(set(out_list + in_list))

            if "kdeconnect.battery" in cap_list:
                p = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.Battery")
                self._fetch_all_properties(p)
                self._device_proxies[path]["battery"] = p
            if "kdeconnect.ping" in cap_list:
                self._device_proxies[path]["ping"] = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.Ping")
            if "kdeconnect.share" in cap_list or "kdeconnect.share.request" in cap_list:
                self._device_proxies[path]["share"] = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.Share")
            if ("kdeconnect.findmyphone.request" in cap_list
                    or "kdeconnect.findmyphone" in cap_list):
                self._device_proxies[path]["findmyphone"] = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.FindMyPhone")
            if "kdeconnect.telephony" in cap_list or "kdeconnect.telephony.request" in cap_list:
                tele_proxy = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.Telephony")
                self._device_proxies[path]["telephony"] = tele_proxy
                try:
                    tele_proxy.connect("g-signal", self._on_telephony_signal)
                except Exception as e:
                    log(f"Failed to connect telephony signal: {e}")
            if "kdeconnect.connectivity_report" in cap_list:
                p = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.ConnectivityReport")
                self._fetch_all_properties(p)
                self._device_proxies[path]["connectivity"] = p
            if "kdeconnect.lock" in cap_list or "kdeconnect.lock.request" in cap_list:
                p = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.LockDevice")
                self._fetch_all_properties(p)
                self._device_proxies[path]["lockdevice"] = p
            if "kdeconnect.systemvolume" in cap_list or "kdeconnect.systemvolume.request" in cap_list:
                self._device_proxies[path]["systemvolume"] = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.SystemVolume")
            if "kdeconnect.mpris" in cap_list or "kdeconnect.mpris.request" in cap_list:
                self._device_proxies[path]["mpris"] = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.Mpris")

            # Notification proxy (always register, incoming cap)
            try:
                notif_proxy = self._new_proxy(
                    BUS_NAME, path, "org.xconnect.Device.Notifications"
                )
                self._device_proxies[path]["notifications"] = notif_proxy
                # Subscribe to notification signals
                notif_proxy.connect("g-signal", self._on_notification_signal)
            except Exception as e:
                log(f"WARNING: failed to create notifications proxy for {path}: {e}")

            # Monitor device property changes (battery, connectivity, etc.)
            dev_proxy.connect("g-properties-changed",
                              self._on_device_properties_changed)
            # Subscribe to device signals (e.g. PairRequested)
            dev_proxy.connect("g-signal", self._on_device_signal)

        except Exception as e:
            log(f"Failed to add device {path}: {e}")

    def _remove_device(self, path):
        """Remove a device proxy."""
        self._devices.pop(path, None)
        self._device_proxies.pop(path, None)

    def _on_device_properties_changed(self, proxy, changed_props, invalidated):
        """Handle D-Bus property changes on a device (battery, connectivity, etc.)."""
        # Find the path for this proxy
        path = None
        for p, px in self._devices.items():
            if px is proxy:
                path = p
                break
        if not path:
            return

        props = changed_props.unpack()
        if hasattr(self, '_property_changed_callback'):
            self._property_changed_callback(path, props)

    def _on_notification_signal(self, proxy, sender, signal_name, parameters):
        """Handle notification signals from a device."""
        # Find the path for this proxy
        path = None
        for p, px in self._device_proxies.items():
            if px.get("notifications") is proxy:
                path = p
                break
        if not path:
            log(f"_on_notification_signal: could not find path for proxy, signal={signal_name}")
            return

        if signal_name in ["notification_received", "NotificationReceived"]:
            try:
                nid, app, title, icon_path, actions_json, has_reply, reply_label = parameters.unpack()
                log(f"notification_received: path={path} nid={nid} app={app} title={title} actions_json={actions_json} has_reply={has_reply}")
                if hasattr(self, '_notification_received_callback'):
                    self._notification_received_callback(path, nid, app, title, icon_path,
                                                         actions_json, has_reply, reply_label)
            except Exception as e:
                log(f"notification_received unpack error: {e}")
        elif signal_name in ["notification_cancelled", "NotificationCancelled"]:
            try:
                nid = parameters.unpack()[0]
                log(f"notification_cancelled: path={path} nid={nid}")
                if hasattr(self, '_notification_cancelled_callback'):
                    self._notification_cancelled_callback(path, nid)
            except Exception as e:
                log(f"notification_cancelled unpack error: {e}")

    def _on_device_signal(self, proxy, sender, signal_name, parameters):
        """Handle signals from a device (e.g. PairRequested)."""
        path = None
        for p, px in self._devices.items():
            if px is proxy:
                path = p
                break
        if not path:
            return

        if signal_name in ["pair_requested", "PairRequested"]:
            fingerprint = parameters.unpack()[0]
            if hasattr(self, '_pair_requested_callback'):
                self._pair_requested_callback(path, fingerprint)

    def _on_telephony_signal(self, proxy, sender, signal_name, parameters):
        """Handle telephony signals from a device (e.g. CallReceived)."""
        path = None
        for p, px in self._device_proxies.items():
            if px.get("telephony") is proxy:
                path = p
                break
        if not path:
            return

        if signal_name in ["call_received", "CallReceived"]:
            summary, info = parameters.unpack()
            if hasattr(self, '_call_received_callback'):
                self._call_received_callback(path, summary, info)

    def set_pair_requested_callback(self, callback):
        self._pair_requested_callback = callback

    def set_call_received_callback(self, callback):
        self._call_received_callback = callback

    def set_notification_received_callback(self, callback):
        """Set callback for phone notifications: callback(path, id, app, title, icon_path, actions_json, has_reply, reply_label)."""
        self._notification_received_callback = callback

    def set_notification_cancelled_callback(self, callback):
        """Set callback for cancelled notifications: callback(path, id)."""
        self._notification_cancelled_callback = callback

    def set_property_changed_callback(self, callback):
        """Set callback for device property changes: callback(path, props_dict)."""
        self._property_changed_callback = callback

    def _on_transfer_signal(self, proxy, sender, signal_name, parameters):
        """Handle transfer manager signals."""
        if signal_name == "transfer_started":
            path = parameters.unpack()[0]
            if hasattr(self, '_transfer_callback'):
                self._transfer_callback("started", path, None)
        elif signal_name == "transfer_finished":
            path = parameters.unpack()[0]
            if hasattr(self, '_transfer_callback'):
                self._transfer_callback("finished", path, None)
        elif signal_name == "transfer_failed":
            path, reason = parameters.unpack()
            if hasattr(self, '_transfer_callback'):
                self._transfer_callback("failed", path, reason)

    def set_transfer_callback(self, callback):
        """Set callback for transfer events: callback(event, path, detail)."""
        self._transfer_callback = callback

    def get_devices(self):
        """Return list of (path, device_info) tuples."""
        result = []
        for path, proxy in self._devices.items():
            fp = self._get_prop(proxy, "CertificateFingerprint")
            out_caps = proxy.get_cached_property("OutgoingCapabilities")
            in_caps = proxy.get_cached_property("IncomingCapabilities")
            info = {
                "path": path,
                "id": self._get_prop(proxy, "Id"),
                "name": self._get_prop(proxy, "Name"),
                "type": self._get_prop(proxy, "DeviceType"),
                "paired": self._get_prop(proxy, "IsPaired"),
                "allowed": self._get_prop(proxy, "Allowed"),
                "active": self._get_prop(proxy, "IsActive"),
                "connected": self._get_prop(proxy, "IsConnected"),
                "address": self._get_prop(proxy, "Address"),
                "fingerprint": fp,
                "outgoing_capabilities": out_caps.unpack() if out_caps else [],
                "incoming_capabilities": in_caps.unpack() if in_caps else [],
            }
            result.append((path, info))
        return result

    def get_device_name(self, path):
        """Get device name by path."""
        proxy = self._devices.get(path)
        if proxy:
            return self._get_prop(proxy, "Name")
        return "Unknown"

    def get_device_type(self, path):
        """Get device type by path."""
        proxy = self._devices.get(path)
        if proxy:
            return self._get_prop(proxy, "DeviceType")
        return "unknown"

    def is_device_active(self, path):
        """Check if device is active/connected."""
        proxy = self._devices.get(path)
        if proxy:
            return self._get_prop(proxy, "IsActive") or self._get_prop(proxy, "IsConnected")
        return False

    def get_local_uuid(self):
        """Get local device UUID from manager."""
        try:
            if self._manager:
                return self._get_prop(self._manager, "Uuid")
        except Exception as e:
            print(f"Failed to get local UUID: {e}")
        return ""

    def get_verification_key(self, path):
        """Get the pairing verification key for a device.

        Computed live by the daemon (matches KDE Connect's algorithm: SHA256
        of both devices' public keys plus the pairing timestamp), so it
        should match what the phone displays during pairing. This is a
        method call (not a cached property) since the value depends on the
        current pairing timestamp and must be fetched fresh each time.
        """
        try:
            device_proxy = self._devices.get(path)
            if device_proxy:
                return device_proxy.GetVerificationKey() or ""
        except Exception as e:
            print(f"Failed to get verification key: {e}")
        return ""

    def allow_device(self, path):
        """Allow/pair with a device."""
        try:
            self._manager.AllowDevice("(s)", path)
            return True
        except Exception as e:
            print(f"Failed to allow device: {e}")
            return False

    def disallow_device(self, path):
        """Disallow/unpair a device."""
        try:
            self._manager.DisallowDevice("(s)", path)
            return True
        except Exception as e:
            print(f"Failed to disallow device: {e}")
            return False

    def remove_device(self, path):
        """Completely remove a device from config and memory."""
        try:
            self._manager.RemoveDevice("(s)", path)
            return True
        except Exception as e:
            print(f"Failed to remove device: {e}")
            return False

    def get_downloads_directory(self):
        """Get the current downloads directory from the daemon."""
        try:
            return self._manager.GetDownloadsDirectory()
        except Exception as e:
            print(f"Failed to get downloads directory: {e}")
            return os.path.expanduser("~/Downloads/xconnect")

    def set_downloads_directory(self, directory):
        """Set the downloads directory in the daemon config."""
        try:
            self._manager.SetDownloadsDirectory("(s)", directory)
            return True
        except Exception as e:
            print(f"Failed to set downloads directory: {e}")
            return False

    def get_battery(self, path):
        """Get battery level and charging state."""
        proxy = self._device_proxies.get(path, {}).get("battery")
        if proxy:
            level = self._get_prop(proxy, "Level")
            charging = self._get_prop(proxy, "Charging")
            return level, charging
        return None, None

    def get_connectivity(self, path):
        """Get connectivity info (network type, signal strength)."""
        proxy = self._device_proxies.get(path, {}).get("connectivity")
        if proxy:
            net_type = self._get_prop(proxy, "CellularNetworkType")
            strength = self._get_prop(proxy, "CellularNetworkStrength")
            return net_type, strength
        return None, None

    def ping(self, path, message="Ping!"):
        """Send a ping to the device."""
        proxy = self._device_proxies.get(path, {}).get("ping")
        if proxy:
            try:
                proxy.SendPing("(s)", message)
                return True
            except Exception as e:
                print(f"Failed to send ping to {path}: {e}")
        return False

    def find_device(self, path):
        """Make the device ring."""
        proxy = self._device_proxies.get(path, {}).get("findmyphone")
        if proxy:
            try:
                proxy.Find()
                return True
            except Exception as e:
                print(f"Failed to find device: {e}")
        return False

    def share_file(self, path, file_path):
        """Share a file with the device."""
        proxy = self._device_proxies.get(path, {}).get("share")
        if proxy:
            try:
                proxy.call_sync('ShareFile', GLib.Variant('(s)', (file_path,)),
                                Gio.DBusCallFlags.NONE, -1, None)
                return True
            except Exception as e:
                print(f"Failed to share file: {e}")
        return False

    def share_url(self, path, url):
        """Share a URL with the device."""
        proxy = self._device_proxies.get(path, {}).get("share")
        if proxy:
            try:
                proxy.call_sync('ShareUrl', GLib.Variant('(s)', (url,)),
                                Gio.DBusCallFlags.NONE, -1, None)
                return True
            except Exception as e:
                print(f"Failed to share URL: {e}")
        return False

    def share_text(self, path, text):
        """Share text with the device."""
        proxy = self._device_proxies.get(path, {}).get("share")
        if proxy:
            try:
                proxy.call_sync('ShareText', GLib.Variant('(s)', (text,)),
                                Gio.DBusCallFlags.NONE, -1, None)
                return True
            except Exception as e:
                print(f"Failed to share text: {e}")
        return False

    def send_sms(self, path, number, message):
        """Send an SMS via the device."""
        proxy = self._device_proxies.get(path, {}).get("telephony")
        if proxy:
            try:
                proxy.call_sync('SendSms', GLib.Variant('(ss)', (number, message)),
                                Gio.DBusCallFlags.NONE, -1, None)
                return True
            except Exception as e:
                print(f"Failed to send SMS: {e}")
        return False

    def mute_ringtone(self, path):
        """Mute the phone's incoming call ringtone."""
        log(f"mute_ringtone called for path={path}")
        proxy = self._device_proxies.get(path, {}).get("telephony")
        if not proxy:
            log(f"  no telephony proxy at {path}, available: {list(self._device_proxies.get(path, {}).keys())}")
            return False
        try:
            log(f"  calling Mute() on {proxy.get_object_path()}")
            proxy.call_sync('Mute', GLib.Variant('()', None),
                            Gio.DBusCallFlags.NONE, -1, None)
            log(f"  Mute() succeeded")
            return True
        except Exception as e:
            log(f"  Mute() failed: {e}")
        return False

    def get_notifications(self, path):
        """Query stored notifications from the daemon. Returns JSON string."""
        proxy = self._device_proxies.get(path, {}).get("notifications")
        if proxy:
            try:
                result = proxy.call_sync('GetNotifications', GLib.Variant('()', None),
                                         Gio.DBusCallFlags.NONE, -1, None)
                return result.unpack()[0] if result else "[]"
            except Exception as e:
                log(f"get_notifications failed for {path}: {e}")
        return "[]"

    def get_notification_count(self, path):
        """Query stored notification count from the daemon."""
        proxy = self._device_proxies.get(path, {}).get("notifications")
        if proxy:
            try:
                result = proxy.call_sync('GetNotificationCount', GLib.Variant('()', None),
                                         Gio.DBusCallFlags.NONE, -1, None)
                return result.unpack()[0] if result else 0
            except Exception as e:
                log(f"get_notification_count failed for {path}: {e}")
        return 0

    def clear_notifications(self, path):
        """Clear all stored notifications for a device via daemon."""
        proxy = self._device_proxies.get(path, {}).get("notifications")
        if proxy:
            try:
                proxy.call_sync('ClearNotifications', GLib.Variant('()', None),
                                Gio.DBusCallFlags.NONE, -1, None)
                return True
            except Exception as e:
                log(f"clear_notifications failed for {path}: {e}")
        else:
            log(f"clear_notifications: no notifications proxy for path={path}")
        return False

    def clear_all_notifications(self):
        """Clear all stored notifications from all devices via daemon."""
        manager = self._manager_proxy
        if manager:
            try:
                manager.call_sync('ClearAllNotifications', GLib.Variant('()', None),
                                  Gio.DBusCallFlags.NONE, -1, None)
                return True
            except Exception as e:
                log(f"clear_all_notifications failed: {e}")
        return False

    def send_notification_action(self, path, nid, key):
        """Send a notification action to the phone."""
        proxy = self._device_proxies.get(path, {}).get("notifications")
        if proxy:
            try:
                proxy.call_sync('SendAction', GLib.Variant('(ss)', (nid, key)),
                                Gio.DBusCallFlags.NONE, -1, None)
                return True
            except Exception as e:
                log(f"Failed to send notification action: {e}")
        else:
            log(f"send_notification_action: no notifications proxy for path={path}")
        return False

    def send_cancel_notification(self, path, nid):
        """Cancel/dismiss a notification on the phone."""
        proxy = self._device_proxies.get(path, {}).get("notifications")
        if proxy:
            try:
                proxy.call_sync('SendCancel', GLib.Variant('(s)', (nid,)),
                                Gio.DBusCallFlags.NONE, -1, None)
                return True
            except Exception as e:
                log(f"Failed to send notification cancel: {e}")
        else:
            log(f"send_cancel_notification: no notifications proxy for path={path}")
        return False

    def send_notification_reply(self, path, nid, message):
        """Send a reply to a phone notification."""
        proxy = self._device_proxies.get(path, {}).get("notifications")
        if proxy:
            try:
                proxy.call_sync('SendReply', GLib.Variant('(ss)', (nid, message)),
                                Gio.DBusCallFlags.NONE, -1, None)
                return True
            except Exception as e:
                log(f"Failed to send notification reply: {e}")
        else:
            print(f"send_notification_reply: no notifications proxy for path={path}")
        return False

    def lock_device(self, path, lock=True):
        """Send lock/unlock command to device."""
        proxy = self._device_proxies.get(path, {}).get("lockdevice")
        if proxy:
            try:
                proxy.SetLocked(lock)
                return True
            except Exception as e:
                print(f"Failed to lock device: {e}")
        return False

    def report_lock_state(self, path, is_locked):
        """Report our lock state to the device."""
        proxy = self._device_proxies.get(path, {}).get("lockdevice")
        if proxy:
            try:
                proxy.SendLockState(is_locked)
                return True
            except Exception as e:
                print(f"Failed to report lock state: {e}")
        return False

    def send_system_volume(self, path, volume, sink_name="master", muted=False):
        """Send a system volume change request to the device."""
        proxy = self._device_proxies.get(path, {}).get("systemvolume")
        if not proxy:
            try:
                proxy = Gio.DBusProxy.new_for_bus_sync(
                    Gio.BusType.SESSION, Gio.DBusProxyFlags.NONE, None,
                    BUS_NAME, path, "org.xconnect.Device.SystemVolume", None)
            except Exception as e:
                print(f"Failed to create systemvolume proxy: {e}")
                return False
        try:
            proxy.call_sync("SendVolume",
                            GLib.Variant("(sib)", (sink_name, int(volume), bool(muted))),
                            Gio.DBusCallFlags.NONE, 1000, None)
            return True
        except Exception as e:
            print(f"Failed to send system volume: {e}")
            return False

    def accept_pair(self, path):
        """Accept pairing request from phone."""
        proxy = self._devices.get(path)
        if proxy:
            try:
                proxy.AcceptPair()
                return True
            except Exception as e:
                print(f"Failed to accept pair: {e}")
        return False

    def reject_pair(self, path):
        """Reject pairing request from phone."""
        proxy = self._devices.get(path)
        if proxy:
            try:
                proxy.RejectPair()
                return True
            except Exception as e:
                print(f"Failed to reject pair: {e}")
        return False

    def pair(self, path):
        """Initiate pairing request."""
        proxy = self._devices.get(path)
        if proxy:
            try:
                proxy.Pair()
                return True
            except Exception as e:
                print(f"Failed to initiate pair: {e}")
        return False

    def refresh(self):
        """Trigger UDP network discovery scan in daemon."""
        try:
            if self._manager:
                self._manager.Refresh()
                self._enumerate_devices()
        except Exception as e:
            print(f"Failed to refresh devices: {e}")

    def set_device_added_callback(self, callback):
        """Set callback for when a new device is added."""
        self._device_added_callback = callback

    def set_device_removed_callback(self, callback):
        """Set callback for when a device is removed."""
        self._device_removed_callback = callback

    def _fetch_all_properties(self, proxy):
        """Call org.freedesktop.DBus.Properties.GetAll to populate cache."""
        if self._conn is None:
            return
        try:
            result = self._conn.call_sync(
                BUS_NAME,
                proxy.get_object_path(),
                "org.freedesktop.DBus.Properties",
                "GetAll",
                GLib.Variant("(s)", (proxy.get_interface_name(),)),
                None,
                Gio.DBusCallFlags.NONE,
                -1,
                None,
            )
            if result:
                for key, variant in result.unpack()[0].items():
                    proxy.set_cached_property(key, variant)
        except Exception:
            pass

    @staticmethod
    def _get_prop(proxy, name):
        """Safely get a D-Bus property."""
        try:
            val = proxy.get_cached_property(name)
            if val is not None:
                return val.unpack()
        except Exception:
            pass
        return None

    def get_prop(self, path, name):
        """Get a property from a device by path."""
        proxy = self._devices.get(path)
        if proxy:
            return self._get_prop(proxy, name)
        return None

    def get_icon_name_for_type(self, device_type):
        """Get an appropriate icon name for a device type."""
        icons = {
            "phone": "phone",
            "tablet": "tablet",
            "desktop": "computer",
            "laptop": "computer",
            "tv": "video-display",
        }
        return icons.get(device_type, "dialog-information")
