/**
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License version 2 as
 * published by the Free Software Foundation.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along
 * with this program; if not, write to the Free Software Foundation, Inc.,
 * 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
 *
 * AUTHORS
 * Maciek Borzecki <maciek.borzecki (at] gmail.com>
 */

namespace Xconnect {

    public class Client {

        private static bool log_debug = false;
        private static bool verbose = false;
        // some hints for valac about the array holding remaining args
        [CCode (array_length = false, array_null_terminated = true)]
        private static string[] remaining;
        private BusType bus_type = BusType.SESSION;

        private const OptionEntry[] options = {
            { "debug", 'd', 0, OptionArg.NONE, ref log_debug,
              "Show debug output", null },
            { "verbose", 'v', 0, OptionArg.NONE, ref verbose,
              "Be verbose", null },
            // there's no Vala const for G_OPTION_REMAINING (which is a #define
            // for "")
            { "", 0, 0, OptionArg.STRING_ARRAY, ref remaining, null,
              "[COMMAND ..]" },
            { null }
        };

        /**
         * Command:
         *
         * command line 'command' wrapper
         */
        private struct Command {
            unowned string command; // textual command, ex. list, show, etc.
            int arg_count; // number of required parameters, not including command
            unowned CommandFunc clbk; // callback

            Command (string command, int arg_count, CommandFunc clbk) {
                this.command = command;
                this.arg_count = arg_count;
                this.clbk = clbk;
            }
        }
        // command callback
        private delegate int CommandFunc (string[] args);

        public static int main (string[] args) {
            Intl.setlocale(LocaleCategory.ALL, "");
            try {
                var opt_context = new OptionContext ();
                opt_context.set_summary (
"""xconnectctl - Command line interface for xconnect

Usage:
  xconnectctl [OPTIONS] <command> [args...]

Available commands:
  list-devices                 List all discovered and paired devices
  show-device <path>           Show detailed info & capabilities of a device
  show-battery <path>          Show battery level and charging status
  show-connectivity <path>     Show network type and signal strength
  notifications <path>         Show stored notifications for device
  dismiss <path> <nid>         Dismiss/cancel notification (alias: dismiss-notification)
  interact <path> <nid> <action> [input]   Send action/reply to notification
  clear-notifications <path>   Clear stored notifications for device
  clear-all-notifications      Clear all stored notifications

  allow-device <path>          Allow device connections
  remove-device <path>         Remove device completely from configuration

  pair-device <path>           Initiate pairing request to device (displays verification key)
  accept-pair <path>           Accept an incoming pairing request
  reject-pair <path>           Reject an incoming pairing request

  find-device <path>           Ring phone (Find My Phone)
  ping-device <path>           Send ping notification to device
  share-url <path> <url>       Open URL on device web browser
  share-text <path> <text>     Send text snippet to device
  share-file <path> <filepath> Transfer file to device
  send-sms <path> <num> <msg>  Send SMS message via phone
  clipboard <path> <text>     Send text to device clipboard
  lock-device <path>           Lock device (alias: lock)
  mirror-screen <path>         Launch screen mirroring via scrcpy (alias: mirror)
  mirror-stop                  Stop screen mirroring
  install-apk <path> <apk>     Install APK package via ADB (alias: install-app)

  start-daemon                 Start xconnect systemd user service
  stop-daemon                  Stop xconnect systemd user service
  help                         Show this help message
"""
                );
                opt_context.set_help_enabled (true);
                opt_context.add_main_entries (options, null);
                opt_context.parse (ref args);
            } catch (OptionError e) {
                stdout.printf ("error: %s\n", e.message);
                stdout.printf ("Run '%s --help' to see a full " +
                               "list of available command line options.\n",
                               args[0]);
                return 1;
            }

            if (log_debug == true)
                Environment.set_variable ("G_MESSAGES_DEBUG", "all", false);

            var cl = new Client ();

            // Try to start daemon if not running
            try {
                var manager = cl.get_manager ();
                if (manager != null) {
                    // Daemon is running
                } else {
                    throw new IOError.FAILED ("no manager");
                }
            } catch (Error e) {
                message ("daemon not running, attempting to start via systemd...");
                try {
                    Process.spawn_command_line_sync (
                        "systemctl --user start xconnect.service");
                    Thread.usleep (1000000); // Wait 1 second
                } catch (SpawnError e2) {
                    warning ("failed to start daemon via systemd: %s", e2.message);
                    stderr.printf ("Error: xconnect daemon is not running.\n");
                    stderr.printf ("Start it with: systemctl --user start xconnect.service\n");
                    return 1;
                }
            }
            Command[] commands = {
                Command ("list-devices", 0, cl.cmd_list_devices),
                Command ("list", 0, cl.cmd_list_devices),
                Command ("refresh", 0, cl.cmd_refresh),
                Command ("allow-device", 1, cl.cmd_allow_device),
                Command ("allow", 1, cl.cmd_allow_device),
                Command ("remove-device", 1, cl.cmd_remove_device),
                Command ("remove", 1, cl.cmd_remove_device),
                Command ("pair-device", 1, cl.cmd_pair_device),
                Command ("pair", 1, cl.cmd_pair_device),
                Command ("accept-pair", 1, cl.cmd_accept_pair),
                Command ("accept", 1, cl.cmd_accept_pair),
                Command ("reject-pair", 1, cl.cmd_reject_pair),
                Command ("reject", 1, cl.cmd_reject_pair),
                Command ("find-device", 1, cl.cmd_find_device),
                Command ("find", 1, cl.cmd_find_device),
                Command ("notifications", 1, cl.cmd_show_notifications),
                Command ("show-notifications", 1, cl.cmd_show_notifications),
                Command ("dismiss-notification", 2, cl.cmd_dismiss_notification),
                Command ("dismiss", 2, cl.cmd_dismiss_notification),
                Command ("interact", -3, cl.cmd_interact),
                Command ("ping-device", 1, cl.cmd_ping_device),
                Command ("ping", 1, cl.cmd_ping_device),
                Command ("show-device", 1, cl.cmd_show_device),
                Command ("show", 1, cl.cmd_show_device),
                Command ("show-battery", 1, cl.cmd_show_battery),
                Command ("battery", 1, cl.cmd_show_battery),
                Command ("show-connectivity", 1, cl.cmd_show_connectivity),
                Command ("connectivity", 1, cl.cmd_show_connectivity),
                Command ("share-url", 2, cl.cmd_share_url),
                Command ("share-text", 2, cl.cmd_share_text),
                Command ("share-file", 2, cl.cmd_share_file),
                Command ("send-sms", 3, cl.cmd_send_sms),
                Command ("mute-ringtone", 1, cl.cmd_mute_ringtone),
                Command ("mute", 1, cl.cmd_mute_ringtone),
                Command ("clipboard", 2, cl.cmd_clipboard),
                Command ("clear-notifications", 1, cl.cmd_clear_notifications),
                Command ("clear-all-notifications", 0, cl.cmd_clear_all_notifications),
                Command ("clear-all", 0, cl.cmd_clear_all_notifications),
                Command ("lock-device", 1, cl.cmd_lock),
                Command ("lock", 1, cl.cmd_lock),
                Command ("mirror-screen", 1, cl.cmd_mirror),
                Command ("mirror", 1, cl.cmd_mirror),
                Command ("mirror-stop", 0, cl.cmd_mirror_stop),
                Command ("install-apk", 2, cl.cmd_install_apk),
                Command ("install-app", 2, cl.cmd_install_apk),
                Command ("start-daemon", 0, cl.cmd_start_daemon),
                Command ("stop-daemon", 0, cl.cmd_stop_daemon),
                Command ("help", 0, cl.cmd_help),
            };
            handle_command (remaining, commands);

            return 0;
        }

        /**
         * handle_command:
         * @args: remaining command line arguments
         * @commands: supported commands array
         *
         * @return exit status of command or -1 on error
         */
        private static int handle_command (string[] args, Command[] commands) {
            // extract command and it's arguments if any
            string command = "list-devices";

            if (args.length > 0)
                command = remaining[0];
            debug ("command is: %s", command);

            string[] command_args = {};
            if (args.length > 1)
                command_args = args[1 : args.length];

            foreach (var cmden in commands) {
                if (cmden.command == command) {
                    debug ("found match for %s, args expect: %zd, have: %zd",
                           command, cmden.arg_count, command_args.length);

                    // negative arg_count means "at least N" (e.g. -3 means 3+)
                    if ((cmden.arg_count >= 0 && command_args.length != cmden.arg_count) ||
                        (cmden.arg_count < 0 && command_args.length < -cmden.arg_count)) {
                        stderr.printf ("Incorrect number of arguments " +
                                       "for command %s, see --help\n",
                                       command);
                        return -1;
                    }

                    debug ("running callback");
                    return cmden.clbk (command_args);
                }
            }

            stderr.printf ("Incorrect command, see --help\n");
            return -1;
        }

        private int cmd_list_devices (string[] args) {
            return checked_dbus_call (() => {
                var manager = get_manager ();
                debug ("list devices");
                var devs = manager.ListDevices ();
                print_paths (devs, "Devices",
                             (path) => {
                    try {
                        var dp = get_device (path);
                        var status = dp.is_paired ? "Paired" : "Unpaired (Available for pairing)";
                        var active = dp.is_connected ? "Connected" : "Offline";
                        string short_id = dp.id != null && dp.id.length > 8 ? dp.id.substring (0, 8) : dp.id;
                        return "%s [%s] (%s, %s) - Short ID: %s - Address: %s".printf (
                            dp.name, dp.device_type, status, active, short_id, dp.address);
                    } catch (IOError e) {
                        warning ("error occurred: %s", e.message);
                        return "(error)";
                    }
                });
                return 0;
            });
        }

        private int cmd_refresh (string[] args) {
            return checked_dbus_call (() => {
                var manager = get_manager ();
                manager.Refresh ();
                stdout.printf ("Triggered network discovery scan\n");
                return 0;
            });
        }

        private int cmd_allow_device (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var manager = get_manager ();
                debug ("allow device %s", opath.to_string ());
                manager.AllowDevice (opath);
                return 0;
            });
        }

        private int cmd_remove_device (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var manager = get_manager ();
                debug ("remove device %s", opath.to_string ());
                manager.RemoveDevice (opath);
                stdout.printf ("Device removed\n");
                return 0;
            });
        }

        private int cmd_pair_device (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var device = get_device (opath);
                device.Pair ();
                try {
                    var vkey = device.GetVerificationKey ();
                    if (vkey != null && vkey.length > 0) {
                        stdout.printf ("Pairing request sent to %s (Verification key: %s)\n", opath.to_string (), vkey);
                    } else {
                        stdout.printf ("Pairing request sent to %s\n", opath.to_string ());
                    }
                } catch (Error e) {
                    stdout.printf ("Pairing request sent to %s\n", opath.to_string ());
                }
                return 0;
            });
        }

        private int cmd_accept_pair (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var device = get_device (opath);
                device.AcceptPair ();
                stdout.printf ("Accepted pairing request for %s\n", opath.to_string ());
                return 0;
            });
        }

        private int cmd_reject_pair (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var device = get_device (opath);
                device.RejectPair ();
                stdout.printf ("Rejected pairing request for %s\n", opath.to_string ());
                return 0;
            });
        }

        private int cmd_help (string[] args) {
            stdout.puts ("xconnectctl - Command line interface for xconnect\n\n");
            stdout.puts ("Usage:\n");
            stdout.puts ("  xconnectctl [OPTIONS] <command> [args...]\n\n");
            stdout.puts ("Device Commands:\n");
            stdout.puts ("  list-devices                 List all discovered and paired devices\n");
            stdout.puts ("  show-device <path>           Show detailed info & capabilities of a device\n");
            stdout.puts ("  show-battery <path>          Show battery level and charging status\n");
            stdout.puts ("  show-connectivity <path>     Show network type and signal strength\n");
            stdout.puts ("Notification Commands:\n");
            stdout.puts ("  notifications <path>         Show active notifications for device\n");
            stdout.puts ("  dismiss <path> <nid>         Dismiss/cancel notification (alias: dismiss-notification)\n");
            stdout.puts ("  interact <path> <nid> <action> [input]  Send action or reply to notification\n");
            stdout.puts ("  clear-notifications <path>   Clear stored notifications for a device\n");
            stdout.puts ("  clear-all-notifications      Clear all stored notifications from all devices\n\n");
            stdout.puts ("Service Commands:\n");
            stdout.puts ("  start-daemon                 Start xconnect systemd user service\n");
            stdout.puts ("  stop-daemon                  Stop xconnect systemd user service\n");
            stdout.puts ("  help                         Show this help message\n\n");
            stdout.puts ("Options:\n");
            stdout.puts ("  -d, --debug                  Show debug output\n");
            stdout.puts ("  -v, --verbose                Be verbose\n");
            stdout.puts ("  -h, --help                   Show command help\n");
            stdout.flush ();
            return 0;
        }

        private int cmd_share_url (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var share = get_share (opath);
                share.share_url (args[1]);
                return 0;
            });
        }

        private int cmd_share_text (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var share = get_share (opath);
                share.share_text (args[1]);
                return 0;
            });
        }

        private int cmd_find_device (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var device = get_find_my_phone (opath);
                device.find ();
                return 0;
            });
        }

        private int cmd_ping_device (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var ping_iface = get_ping (opath);
                ping_iface.send_ping ("Ping!");
                Thread.usleep (500000);
                stdout.printf ("Ping sent to %s\n", opath.to_string ());
                return 0;
            });
        }

        private int cmd_share_file (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var share = get_share (opath);
                var file = File.new_for_path (args[1]);
                var path = file.get_path ();
                debug ("share path: %s", path);
                share.share_file (path);
                return 0;
            });
        }

        private int cmd_send_sms (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var number = args[1];
                var message = args[2];
                var telephony = get_telephony (opath);
                telephony.send_sms (number, message);
                return 0;
            });
        }

        private int cmd_mute_ringtone (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var telephony = get_telephony (opath);
                telephony.mute ();
                stdout.printf ("Mute sent to %s\n", opath.to_string ());
                return 0;
            });
        }

        private int cmd_clipboard (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var clipboard = get_clipboard (opath);
                clipboard.send_clipboard_text (args[1]);
                stdout.printf ("Clipboard text sent to %s\n", opath.to_string ());
                return 0;
            });
        }

        private void print_sorted_caps (string[] caps, string format) {
            // Simple bubble sort to avoid qsort warnings
            for (int i = 0; i < caps.length - 1; i++) {
                for (int j = 0; j < caps.length - i - 1; j++) {
                    if (GLib.strcmp (caps[j], caps[j+1]) > 0) {
                        string tmp = caps[j];
                        caps[j] = caps[j+1];
                        caps[j+1] = tmp;
                    }
                }
            }
            foreach (var cap in caps) {
                stdout.printf (format, cap);
            }
        }

        private int cmd_show_device (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var dp = get_device (opath);

                stdout.printf ("Device\n" +
                               "  Name: %s\n" +
                               "  ID: %s\n" +
                               "  Type: %s\n" +
                               "  Paired: %s\n" +
                               "  Allowed: %s\n" +
                               "  Connected: %s\n" +
                               "  Address: %s\n",
                               dp.name,
                               dp.id,
                               dp.device_type,
                               dp.is_paired ? "yes" : "no",
                               dp.allowed ? "yes" : "no",
                               dp.is_connected ? "yes" : "no",
                               dp.address);

                stdout.printf ("  Incoming Capabilities:\n");
                print_sorted_caps (dp.incoming_capabilities, "    %s\n");
                stdout.printf ("  Outgoing Capabilities:\n");
                print_sorted_caps (dp.outgoing_capabilities, "    %s\n");
                return 0;
            });
        }

        private int cmd_show_battery (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var bt = get_battery (opath);

                stdout.printf ("Level: %u\n" +
                               "Charging: %d\n",
                               bt.level,
                               bt.charging);
                return 0;
            });
        }

        private int cmd_show_connectivity (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var conn = get_connectivity (opath);

                stdout.printf ("Network type: %s\n" +
                               "Signal strength: %d\n",
                               conn.cellular_network_type,
                               conn.cellular_network_strength);
                return 0;
            });
        }

        private int cmd_start_daemon (string[] args) {
            try {
                Process.spawn_command_line_sync (
                    "systemctl --user start xconnect.service");
                stdout.printf ("Daemon started\n");
                return 0;
            } catch (SpawnError e) {
                stderr.printf ("Failed to start daemon: %s\n", e.message);
                return 1;
            }
        }

        private int cmd_stop_daemon (string[] args) {
            try {
                Process.spawn_command_line_sync (
                    "systemctl --user stop xconnect.service");
                stdout.printf ("Daemon stopped\n");
                return 0;
            } catch (SpawnError e) {
                stderr.printf ("Failed to stop daemon: %s\n", e.message);
                return 1;
            }
        }
        private delegate int CheckDBusCallFunc () throws Error;

        /**
         * checked_dbus_call:
         * @clbk: function to wrap
         *
         * Catch any DBus errors and return appropriate status
         */
        private static int checked_dbus_call (CheckDBusCallFunc clbk) {
            try {
                return clbk ();
            } catch (IOError e) {
                warning ("communication returned an error: %s", e.message);
                return -1;
            } catch (DBusError e) {
                warning ("communication with service failed: %s", e.message);
            } catch (Error e) {
                warning ("error: %s", e.message);
            }
            return 0;
        }

        /**
         * get_xconnect_obj_proxy:
         * @path: DBus object path
         *
         * Obtain an interface to a DBus object avaialble at
         * Xconnect service under @path.
         *
         * @return null or interface
         */
        private T ? get_xconnect_obj_proxy<T>(ObjectPath path) throws IOError {
            // Try the systemd user bus (dbus-broker) first. The daemon
            // registers here when started via the systemd user service.
            // On split-bus setups (Cinnamon + dbus-broker), the session
            // bus (BusType.SESSION) is a legacy dbus-daemon that would
            // D-Bus-activate a second daemon if we tried it first.
            var bus_addr = "unix:path=%s/bus".printf (Environment.get_variable ("XDG_RUNTIME_DIR") ?? "/run/user/1000");
            try {
                var conn = new DBusConnection.for_address_sync (
                    bus_addr,
                    DBusConnectionFlags.AUTHENTICATION_CLIENT |
                    DBusConnectionFlags.MESSAGE_BUS_CONNECTION);
                return conn.get_proxy_sync ("org.xconnect", path.to_string (),
                                            DBusProxyFlags.NONE);
            } catch (Error e) {
                debug ("systemd user bus proxy failed: %s, trying session bus...", e.message);
            }

            // Fallback: try the session bus (may auto-activate via D-Bus
            // service file on systems that don't use systemd).
            try {
                return Bus.get_proxy_sync (bus_type, "org.xconnect", path);
            } catch (IOError e) {
                throw new IOError.FAILED ("failed to obtain proxy to xconnect service on systemd user bus or session bus: %s".printf (e.message));
            }
        }

        /**
         * get_manager:
         *
         * Obtain DBus interface to Device Manager
         *
         * @return interface or null
         */
        private DeviceManagerIface ? get_manager () throws IOError {
            return get_xconnect_obj_proxy (
                new ObjectPath (DeviceManagerIface.OBJECT_PATH));
        }

        /**
         * get_device:
         * @path device object path
         *
         * Obtain DBus interface to Device
         *
         * @return interface or null
         */
        private DeviceIface ? get_device (ObjectPath path) throws IOError {
            return get_xconnect_obj_proxy (path);
        }

        /**
         * get_device:
         * @path device object path
         *
         * Obtain DBus interface to Device.Battery
         *
         * @return interface or null
         */
        private BatteryIface ? get_battery (ObjectPath path) throws IOError {
            return get_xconnect_obj_proxy (path);
        }

        private ConnectivityIface ? get_connectivity (ObjectPath path) throws IOError {
            return get_xconnect_obj_proxy (path);
        }

        /**
         * get_share:
         *
         * Obtain DBus interface to Share of given device
         *
         * @return interface or null
         */
        private ShareIface ? get_share (ObjectPath path) throws IOError {
            return get_xconnect_obj_proxy (path);
        }


        /**
         * get_find_my_phone:
         *
         * Obtain DBus interface to Share of given device
         *
         * @return interface or null
         */
        private FindMyPhoneIface ? get_find_my_phone (ObjectPath path) throws IOError {
            return get_xconnect_obj_proxy (path);
        }

        private PingIface ? get_ping (ObjectPath path) throws IOError {
            return get_xconnect_obj_proxy (path);
        }

        /**
         * get_telephony:
         *
         * Obtain DBus interface to Telephony of given device
         *
         * @return interface or null
         */
        private TelephonyIface ? get_telephony (ObjectPath path) throws IOError {
            return get_xconnect_obj_proxy (path);
        }

        private ClipboardIface ? get_clipboard (ObjectPath path) throws IOError {
            return get_xconnect_obj_proxy (path);
        }

        private NotificationIface ? get_notifications_iface (ObjectPath path) throws IOError {
            return get_xconnect_obj_proxy (path);
        }

        private int cmd_show_notifications (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var iface = get_notifications_iface (opath);
                var json_str = iface.get_notifications ();
                var parser = new Json.Parser ();
                parser.load_from_data (json_str);
                var root = parser.get_root ();
                var arr = root.get_array ();
                var dev = get_device (opath);
                var devname = dev != null ? dev.name : opath.to_string ();
                if (arr.get_length () == 0) {
                    stdout.printf ("No notifications for %s (%s)\n", opath.to_string (), devname);
                    return 0;
                }
                stdout.printf ("Notifications for %s (%s):\n", opath.to_string (), devname);
                arr.foreach_element ((_arr, index, element) => {
                    var obj = element.get_object ();
                    var nid = obj.get_string_member ("id");
                    var app = obj.get_string_member ("app");
                    var title = obj.get_string_member ("title");
                    stdout.printf ("  [%d] id=%s app=%s\n", (int)index, nid, app);
                    stdout.printf ("       title: %s\n", title);
                    if (obj.has_member ("actions")) {
                        var actions_str = obj.get_string_member ("actions");
                        if (actions_str != null && actions_str != "[]") {
                            try {
                                var ap = new Json.Parser ();
                                ap.load_from_data (actions_str);
                                var aa = ap.get_root ().get_array ();
                                if (aa.get_length () > 0) {
                                    stdout.printf ("       actions: ");
                                    bool first_act = true;
                                    aa.foreach_element ((__a, __i, __e) => {
                                        var aobj = __e.get_object ();
                                        if (!first_act) {
                                            stdout.printf (" | ");
                                        }
                                        stdout.printf ("%s", aobj.get_string_member ("key"));
                                        first_act = false;
                                    });
                                    stdout.printf ("\n");
                                }
                            } catch (Error e) {
                            }
                        }
                    }
                    if (obj.get_boolean_member ("has_reply")) {
                        stdout.printf ("       reply: %s\n",
                                       obj.get_string_member ("reply_label"));
                    }
                });
                return 0;
            });
        }

        private int cmd_dismiss_notification (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var nid_arg = args[1];
                var iface = get_notifications_iface (opath);
                var json_str = iface.get_notifications ();

                string target_id = nid_arg;
                var parser = new Json.Parser ();
                try {
                    parser.load_from_data (json_str);
                    var arr = parser.get_root ().get_array ();
                    uint idx = (uint) int.parse (nid_arg);
                    if (idx < arr.get_length ()) {
                        var obj = arr.get_object_element (idx);
                        target_id = obj.get_string_member ("id");
                    }
                } catch (Error e) {
                }

                iface.send_cancel (target_id);
                stdout.printf ("Dismiss signal sent to notification %s\n", target_id);
                return 0;
            });
        }

        private int cmd_interact (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var nid_arg = args[1];
                var action_key = args[2];
                string? reply_text = args.length > 3 ? args[3] : null;

                if (action_key == "dismiss" || action_key == "cancel") {
                    string[] dismiss_args = { args[0], nid_arg };
                    return cmd_dismiss_notification (dismiss_args);
                }

                var iface = get_notifications_iface (opath);
                var json_str = iface.get_notifications ();

                string target_id = nid_arg;
                var parser = new Json.Parser ();
                try {
                    parser.load_from_data (json_str);
                    var arr = parser.get_root ().get_array ();
                    uint idx = (uint) int.parse (nid_arg);
                    if (idx < arr.get_length ()) {
                        var obj = arr.get_object_element (idx);
                        target_id = obj.get_string_member ("id");
                    }
                } catch (Error e) {
                }

                if (reply_text != null) {
                    iface.send_reply (target_id, reply_text);
                    stdout.printf ("Reply '%s' sent to notification %s via action %s\n", reply_text, target_id, action_key);
                } else {
                    iface.send_action (target_id, action_key);
                    stdout.printf ("Action '%s' sent to notification %s\n", action_key, target_id);
                }
                return 0;
            });
        }

        private int cmd_clear_notifications (string[] args) {
            return checked_dbus_call (() => {
                var dp = args[0];
                var path = new ObjectPath (dp);
                var iface = get_notifications_iface (path);
                var dev = get_device (path);
                var devname = dev != null ? dev.name : dp;
                iface.clear_notifications ();
                stdout.printf ("Cleared notifications for %s (%s)\n", dp, devname);
                return 0;
            });
        }

        private int cmd_clear_all_notifications (string[] args) {
            return checked_dbus_call (() => {
                var manager = get_manager ();
                manager.ClearAllNotifications ();
                stdout.printf ("Cleared all notifications\n");
                return 0;
            });
        }

        private int cmd_mirror (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var dev = get_device (opath);
                if (dev == null || dev.address == "") {
                    stderr.printf ("Could not resolve device address\n");
                    return 1;
                }
                var mirror = get_xconnect_obj_proxy<ScreenMirrorIface> (
                    new ObjectPath ("/org/xconnect/ScreenMirror"));
                if (mirror.start_mirror (dev.address, 0)) {
                    stdout.printf ("Screen mirror started for %s\n", dev.name);
                    return 0;
                }
                stderr.printf ("Screen mirror is already active or failed to start\n");
                return 1;
            });
        }

        private int cmd_mirror_stop (string[] args) {
            return checked_dbus_call (() => {
                var mirror = get_xconnect_obj_proxy<ScreenMirrorIface> (
                    new ObjectPath ("/org/xconnect/ScreenMirror"));
                mirror.stop_mirror ();
                stdout.printf ("Screen mirror stopped\n");
                return 0;
            });
        }

        private int cmd_lock (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var dev = get_device (opath);
                string address = dev != null ? dev.address : args[0];
                string script = "import sys; sys.path.insert(0, '/usr/share/xconnect/gui'); import adb_utils; t=adb_utils.get_adb_target('" + address + "'); ok,msg=adb_utils.adb_lock_device(t); print(msg); sys.exit(0 if ok else 1)";
                string stdout_str, stderr_str;
                int exit_status;
                Process.spawn_command_line_sync ("python3 -c \"%s\"".printf (script),
                                                 out stdout_str, out stderr_str,
                                                 out exit_status);
                stdout.printf ("%s\n", stdout_str.strip ());
                return exit_status;
            });
        }

        private int cmd_install_apk (string[] args) {
            return checked_dbus_call (() => {
                var opath = resolve_device_path (args[0]);
                var dev = get_device (opath);
                string address = dev != null ? dev.address : args[0];
                string script = "import sys; sys.path.insert(0, '/usr/share/xconnect/gui'); import adb_utils; t=adb_utils.get_adb_target('" + address + "'); ok,msg=adb_utils.adb_install_apk(t, '" + args[1] + "'); print(msg); sys.exit(0 if ok else 1)";
                string stdout_str, stderr_str;
                int exit_status;
                Process.spawn_command_line_sync ("python3 -c \"%s\"".printf (script),
                                                 out stdout_str, out stderr_str,
                                                 out exit_status);
                stdout.printf ("%s\n", stdout_str.strip ());
                return exit_status;
            });
        }

        /**
         * print_paths:
         * @objs: object paths
         * @header: header for printing,
         * @desc_clbk: callback for producing a meaningful description
         *
         * Print a list of object paths, possibly adding a description
         */
        private ObjectPath resolve_device_path (string input) throws Error {
            if (input.has_prefix ("/org/xconnect/device/")) {
                return new ObjectPath (input);
            }

            var manager = get_manager ();
            var paths = manager.ListDevices ();

            // 1. Numeric index (0, 1, 2...)
            try {
                var re = new Regex ("^[0-9]+$");
                if (re.match (input)) {
                    int idx = int.parse (input);
                    if (idx >= 0 && idx < paths.length) {
                        return paths[idx];
                    }
                }
            } catch (RegexError e) {
            }

            // 2. Device ID or Device Name substring
            string input_lower = input.down ();
            for (int i = 0; i < paths.length; i++) {
                var opath = paths[i];
                if (opath.to_string ().contains (input)) {
                    return opath;
                }
                try {
                    var dev = get_device (opath);
                    if (dev != null) {
                        if (dev.id.contains (input) || dev.name.down ().contains (input_lower)) {
                            return opath;
                        }
                    }
                } catch (Error e) {
                }
            }

            if (!input.has_prefix ("/")) {
                return new ObjectPath ("/org/xconnect/device/" + input);
            }
            return new ObjectPath (input);
        }

        private static void print_paths (ObjectPath[] objs, string header,
                                         GetDescFunc desc_clbk) {
            if (objs.length == 0)
                stdout.printf ("No objects were found\n");
            else {
                stdout.printf (header + ":\n");
                int idx = 0;
                foreach (var o in objs) {
                    string desc = null;

                    if (desc_clbk != null) {
                        debug ("calling description callback for obj: %s",
                               o.to_string ());
                        desc = desc_clbk (o);
                    }

                    stdout.printf ("  [%d] %s", idx, o.to_string ());
                    if (desc != null)
                        stdout.printf ("\n      %s", desc);
                    stdout.printf ("\n");
                    idx++;
                }
            }
        }

        private delegate string GetDescFunc (ObjectPath obj_path);
    }
}
