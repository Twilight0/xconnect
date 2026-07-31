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
using Gee;

class NotificationHandler : Object, PacketHandlerInterface {

    public const string NOTIFICATION = "kdeconnect.notification";

    private HashMap<string, Device> _pending_notifications;
    private HashMap<string, string> _pending_request_reply_ids;

    // Canonical notification store — all notifications from all devices
    private class StoredNotification : Object {
        public Device dev;
        public string phone_nid;
        public string app;
        public string title;
        public string actions_json;
        public bool has_reply;
        public string reply_label;
    }

    private ArrayList<StoredNotification> _stored;
    private HashMap<string, int64?> _last_refresh;

    /**
     * Emitted when a notification is received from the phone.
     * @dev: the device
     * @id: notification ID
     * @app: application name
     * @title: notification title/ticker
     * @icon_path: path to icon file (may be null)
     * @actions_json: JSON string of action buttons array (may be "[]")
     * @has_reply: whether the notification supports inline reply
     * @reply_label: label for the reply action (may be "")
     */
    public signal void notification_received (Device dev, string id,
                                               string app, string title,
                                               string? icon_path,
                                               string actions_json,
                                               bool has_reply,
                                               string reply_label);

    /**
     * Emitted when a notification is cancelled/removed.
     */
    public signal void notification_cancelled (Device dev, string id);

    /**
     * Emitted when a notification action is invoked by the user.
     */
    public signal void notification_action_invoked (Device dev, string id,
                                                     string key, string? reply_text);

    private static NotificationHandler? _singleton = null;

    public string get_pkt_type () {
        return NOTIFICATION;
    }

    private NotificationHandler () {
        _pending_notifications = new HashMap<string, Device> ();
        _pending_request_reply_ids = new HashMap<string, string>();
        _stored = new ArrayList<StoredNotification> ();
        _last_refresh = new HashMap<string, int64?> ();
    }

    public string get_notifications_json (Device dev) {
        var builder = new Json.Builder ();
        builder.begin_array ();
        foreach (var n in _stored) {
            if (n.dev == dev) {
                builder.begin_object ();
                builder.set_member_name ("id");
                builder.add_string_value (n.phone_nid);
                builder.set_member_name ("app");
                builder.add_string_value (n.app);
                builder.set_member_name ("title");
                builder.add_string_value (n.title);
                builder.set_member_name ("actions");
                builder.add_string_value (n.actions_json);
                builder.set_member_name ("has_reply");
                builder.add_boolean_value (n.has_reply);
                builder.set_member_name ("reply_label");
                builder.add_string_value (n.reply_label);
                builder.end_object ();
            }
        }
        builder.end_array ();
        var gen = new Json.Generator ();
        gen.set_root (builder.get_root ());
        return gen.to_data (null);
    }

    public uint get_notification_count (Device dev) {
        uint count = 0;
        foreach (var n in _stored) {
            if (n.dev == dev) count++;
        }
        return count;
    }

    public static NotificationHandler instance () {
        if (_singleton == null) {
            _singleton = new NotificationHandler ();
        }
        return _singleton;
    }

    public void use_device (Device dev) {
        dev.message.connect (this.message);
        var builder = new Json.Builder ();
        builder.begin_object ();
        builder.set_member_name ("request");
        builder.add_boolean_value (true);
        builder.end_object ();
        dev.send (new Packet ("kdeconnect.notification.request",
                               builder.get_root ().get_object ()));

        // Periodically request notifications from phone as a fallback
        // in case the initial request was missed or the phone's listener restarted
        Timeout.add_seconds (30, () => {
            var b = new Json.Builder ();
            b.begin_object ();
            b.set_member_name ("request");
            b.add_boolean_value (true);
            b.end_object ();
            dev.send (new Packet ("kdeconnect.notification.request",
                                   b.get_root ().get_object ()));

            // Clean stale notifications that haven't been refreshed in 90 seconds
            Timeout.add_seconds (3, () => {
                int64 now = get_real_time ();
                int64 stale_threshold = 90 * 1000000;
                var to_remove = new ArrayList<string> ();
                foreach (var entry in _last_refresh.entries) {
                    if (_pending_notifications.has_key (entry.key) &&
                        _pending_notifications.@get (entry.key) == dev &&
                        (now - entry.value) > stale_threshold) {
                        to_remove.add (entry.key);
                    }
                }
                foreach (var key in to_remove) {
                    debug ("removing stale notification %s", key);
                    notification_cancelled (dev, key);
                    _pending_notifications.unset (key);
                    _pending_request_reply_ids.unset (key);
                    remove_stored (dev, key);
                    _last_refresh.unset (key);
                }
                return false;
            });

            return true;
        });
    }

    public void release_device (Device dev) {
        dev.message.disconnect (this.message);
        clear_notifications (dev);
    }

    public void clear_notifications (Device dev) {
        var to_remove = new ArrayList<string> ();
        for (int i = _stored.size - 1; i >= 0; i--) {
            if (_stored[i].dev == dev) {
                to_remove.add (_stored[i].phone_nid);
                _stored.remove_at (i);
            }
        }
        foreach (var id in to_remove) {
            notification_cancelled (dev, id);
            _pending_notifications.unset (id);
            _pending_request_reply_ids.unset (id);
            _last_refresh.unset (id);
        }
        // notification_cancelled (dev, "__all__");
    }

    public void clear_all_notifications () {
        _stored.clear ();
        _pending_notifications.clear ();
        _pending_request_reply_ids.clear ();
        _last_refresh.clear ();
    }

    public void message (Device dev, Packet pkt) {
        if (pkt.pkt_type != NOTIFICATION) {
            return;
        }
        debug ("got notification packet");
        string tempfile = null;
        if (pkt.payload != null) {
            try {
                GLib.FileUtils.open_tmp("xconnect-icon-XXXXXX", out tempfile);
            } catch (Error e) {
                critical ("failed to create tmp file: %s", e.message);
                this.handle_pkt(dev, pkt, null);
                return;
            }
            debug ("file: %s size: %s", tempfile, format_size (pkt.payload.size));

            var t = new DownloadTransfer (
                dev,
                new InetSocketAddress (dev.host,
                                       (uint16) pkt.payload.port),
                pkt.payload.size,
                tempfile);

            Core.instance ().transfer_manager.push_job (t);
            t.finished.connect ((n) => {
                this.handle_pkt(dev, pkt, tempfile);
                g_free(tempfile);
            });
            t.start_async.begin ();
        } else {
            this.handle_pkt(dev, pkt, null);
        }
    }


    public void handle_pkt (Device dev, Packet pkt, string? filename) {
        // get application ID
        string id = pkt.body.get_string_member ("id");

        // dialer notifications are handled by telephony plugin
        if (id.match_string ("com.android.dialer", false) == true)
            return;

        // maybe it's a notification about a notification being
        // cancelled
        if (pkt.body.has_member ("isCancel") == true &&
            pkt.body.get_boolean_member ("isCancel") == true) {
            debug ("message cancels notification %s", id);
            notification_cancelled (dev, id);
            _pending_notifications.unset (id);
            _pending_request_reply_ids.unset (id);
            remove_stored (dev, id);
            return;
        }

        // other notifications
        if (pkt.body.has_member ("appName") == false ||
            pkt.body.has_member ("ticker") == false)
            return;

        string app = pkt.body.get_string_member ("appName");
        string ticker = pkt.body.get_string_member ("ticker");

        // skip empty notifications
        if (ticker.length == 0)
            return;

        DateTime time = null;
        // check if time was provided, prepend to ticker
        if (pkt.body.has_member ("time") == true) {
            string timestr = pkt.body.get_string_member ("time");
            int64 t = int64.parse (timestr);
            // time in ms since Epoch, convert to seconds
            t /= 1000;
            time = new DateTime.from_unix_local (t);
        } else {
            time = new DateTime.now_local ();
        }
        // format the body of notification, so that a time information
        // is included
        if (time != null)
            ticker = "%s %s".printf (time.format ("%X"),
                                     ticker);

        // Extract actions and reply info before known check
        string actions_json = "[]";
        bool has_reply = false;
        string reply_label = "";

        if (pkt.body.has_member ("actions")) {
            var actions_arr = pkt.body.get_array_member ("actions");
            if (actions_arr != null) {
                var builder = new Json.Builder ();
                builder.begin_array ();
                actions_arr.foreach_element ((arr, index, element) => {
                    if (element.get_node_type () == Json.NodeType.OBJECT) {
                        var action_obj = element.get_object ();
                        if (action_obj != null &&
                            action_obj.has_member ("key") &&
                            action_obj.has_member ("title")) {
                            builder.begin_object ();
                            builder.set_member_name ("key");
                            builder.add_string_value (action_obj.get_string_member ("key"));
                            builder.set_member_name ("title");
                            builder.add_string_value (action_obj.get_string_member ("title"));
                            builder.end_object ();
                        }
                    } else {
                        string? action_str = element.get_string ();
                        if (action_str != null) {
                            builder.begin_object ();
                            builder.set_member_name ("key");
                            builder.add_string_value (action_str);
                            builder.set_member_name ("title");
                            builder.add_string_value (action_str);
                            builder.end_object ();
                        }
                    }
                });
                builder.end_array ();
                var gen = new Json.Generator ();
                gen.set_root (builder.get_root ());
                actions_json = gen.to_data (null);
            }
        }

        // KDE Connect Android uses requestReplyId for reply support
        string? request_reply_id = null;
        if (pkt.body.has_member ("requestReplyId")) {
            var rr_node = pkt.body.get_member ("requestReplyId");
            if (rr_node.get_node_type () == Json.NodeType.VALUE &&
                rr_node.get_value_type () == typeof (string)) {
                request_reply_id = rr_node.get_string ();
            }
        }
        if (request_reply_id != null) {
            has_reply = true;
            reply_label = "Reply";
        }

        // check if silent (from periodic resync)
        bool is_silent = pkt.body.has_member ("silent") &&
                         pkt.body.get_boolean_member ("silent");

        // check if notification is already known — if so, update stored data
        if (_pending_notifications.has_key (id) == true) {
            debug ("notification %s is known, updating stored data", id);
            _pending_notifications.@set (id, dev);
            if (request_reply_id != null) {
                _pending_request_reply_ids.@set (id, request_reply_id);
            }
            _last_refresh.@set (id, get_real_time ());
            update_stored (dev, id, app, ticker, actions_json,
                           has_reply, reply_label);
            // Only emit signal for non-silent updates
            if (!is_silent) {
                notification_received (dev, id, app, ticker, filename,
                                       actions_json, has_reply, reply_label);
            }
            return;
        }

        debug ("new notification %s", id);
        GLib.message ("notification from %s: %s", app, ticker);

        notification_received (dev, id, app, ticker, filename, actions_json,
                               has_reply, reply_label);

        _pending_notifications.@set (id, dev);
        if (request_reply_id != null) {
            _pending_request_reply_ids.@set (id, request_reply_id);
        }
        _last_refresh.@set (id, get_real_time ());

        {
            var sn = new StoredNotification ();
            sn.dev = dev;
            sn.phone_nid = id;
            sn.app = app;
            sn.title = ticker;
            sn.actions_json = actions_json;
            sn.has_reply = has_reply;
            sn.reply_label = reply_label;
            _stored.add (sn);
        }

        // Clean up temp icon file if one was downloaded
        if (filename != null) {
            try {
                File.new_for_path (filename).@delete ();
            } catch (Error e) {
                // ignore
            }
        }
    }

    private void remove_stored (Device dev, string id) {
        for (int i = _stored.size - 1; i >= 0; i--) {
            if (_stored[i].dev == dev && _stored[i].phone_nid == id) {
                _stored.remove_at (i);
            }
        }
    }

    private void update_stored (Device dev, string id, string app,
                                 string title, string actions_json,
                                 bool has_reply, string reply_label) {
        foreach (var sn in _stored) {
            if (sn.dev == dev && sn.phone_nid == id) {
                sn.app = app;
                sn.title = title;
                sn.actions_json = actions_json;
                sn.has_reply = has_reply;
                sn.reply_label = reply_label;
                return;
            }
        }
    }

    private static string? extract_emoji_vala (string text) {
        if (text == null || text.length == 0) return null;
        int index = 0;
        unichar c;
        unichar last_emoji = 0;
        while (text.get_next_char (ref index, out c)) {
            if ((c >= 0x1F600 && c <= 0x1F64F) ||
                (c >= 0x1F300 && c <= 0x1F5FF) ||
                (c >= 0x1F680 && c <= 0x1F6FF) ||
                (c >= 0x1F1E0 && c <= 0x1F1FF) ||
                (c >= 0x2702   && c <= 0x27B0)  ||
                (c >= 0x1F900 && c <= 0x1F9FF) ||
                (c >= 0x1FA70 && c <= 0x1FAFF) ||
                (c >= 0x2600   && c <= 0x26FF)) {
                last_emoji = c;
            }
        }
        if (last_emoji != 0) {
            var sb = new StringBuilder ();
            sb.append_unichar (last_emoji);
            return sb.str;
        }
        return null;
    }

    private void send_action (Device dev, string id, string key,
                               string? reply_text) {
        if (reply_text == null) {
            // Workaround for Messenger (com.facebook.orca)
            // Messenger's "Like" action uses a startActivity PendingIntent that Android blocks for background callers.
            // INSTEAD of sending the blocked action packet, send ONLY the RemoteInput reply with the sniffed emoji.
            if (id.contains ("com.facebook.orca") && (key == "Like" || key == "like" || key == "0")) {
                string emoji = "👍";
                foreach (var sn in _stored) {
                    if (sn.phone_nid == id && sn.title != null) {
                        string? e = extract_emoji_vala (sn.title);
                        if (e != null) {
                            emoji = e;
                        }
                        break;
                    }
                }
                debug ("send_action: Messenger Like action detected — sending ONLY reply with emoji: %s", emoji);
                send_action (dev, id, key, emoji);
                return;
            }

            var builder = new Json.Builder ();
            builder.begin_object ();
            builder.set_member_name ("key");
            builder.add_string_value (id);
            builder.set_member_name ("action");
            builder.add_string_value (key);
            builder.end_object ();
            var gen = new Json.Generator ();
            gen.set_root (builder.get_root ());
            string body_str = gen.to_data (null);
            debug ("send_action: sending kdeconnect.notification.action body=%s", body_str);
            dev.send (new Packet ("kdeconnect.notification.action",
                                   builder.get_root ().get_object ()));
        } else {
            var builder = new Json.Builder ();
            builder.begin_object ();
            string? request_reply_id = _pending_request_reply_ids.@get (id);
            if (request_reply_id != null) {
                builder.set_member_name ("requestReplyId");
                builder.add_string_value (request_reply_id);
            } else {
                builder.set_member_name ("id");
                builder.add_string_value (id);
            }
            builder.set_member_name ("message");
            builder.add_string_value (reply_text);
            builder.end_object ();
            dev.send (new Packet ("kdeconnect.notification.reply",
                                   builder.get_root ().get_object ()));
        }
        notification_action_invoked (dev, id, key, reply_text);
    }

    public void send_notification_action (Device dev, string id, string key,
                                           string? reply_text) {
        send_action (dev, id, key, reply_text);
    }

    public void send_cancel (Device dev, string id) {
        var builder = new Json.Builder ();
        builder.begin_object ();
        builder.set_member_name ("cancel");
        builder.add_string_value (id);
        builder.end_object ();
        debug ("send_cancel: sending cancel for notification %s", id);
        dev.send (new Packet ("kdeconnect.notification.request",
                               builder.get_root ().get_object ()));
        _pending_notifications.unset (id);
        _pending_request_reply_ids.unset (id);
        remove_stored (dev, id);
    }

    private void handle_closed_notification (string id) {
        debug ("notification %s closed by user", id);
        _pending_notifications.unset (id);
        _pending_request_reply_ids.unset (id);
    }
}
