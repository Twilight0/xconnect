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
using Xconn;

/**
 * General device wrapper.
 */
public class Device : Object {

    public const uint PAIR_TIMEOUT = 60;

    public signal void paired (bool pair);
    public signal void pair_requested (string fingerprint);
    public signal void connected ();
    public signal void disconnected ();
    public signal void message (Packet pkt);

    /**
     * capability_added:
     * @cap: device capability, eg. kdeconnect.notification
     *
     * Device capability was added
     */
    public signal void capability_added (string cap);

    /**
     * capability_removed:
     * @cap: device capability, eg. kdeconnect.notification
     *
     * Device capability was removed
     */
    public signal void capability_removed (string cap);

    public string device_id {
        get; private set; default = "";
    }
    public string device_name {
        get; private set; default = "";
    }
    public string device_type {
        get; private set; default = "";
    }
    public uint protocol_version {
        get; private set; default = 8;
    }
    public uint tcp_port {
        get; private set; default = 1714;
    }
    public InetAddress host {
        get; private set; default = null;
    }
    public bool is_paired {
        get; set; default = false;
    }
    public bool allowed {
        get; set; default = false;
    }
    private int64 _last_seen_timestamp = 0;
    public bool is_active {
        get {
            if (_channel != null && _channel.is_secure) {
                return true;
            }
            if (_last_seen_timestamp != 0 && (GLib.get_real_time () - _last_seen_timestamp) < 30000000) {
                return true;
            }
            return false;
        }
        private set {
            if (value) {
                _last_seen_timestamp = GLib.get_real_time ();
            }
        }
    }

    public bool is_connected {
        get {
            return _channel != null && _channel.is_secure;
        }
    }

    public ArrayList<string> outgoing_capabilities {
        get;
        private set;
        default = null;
    }
    public ArrayList<string> incoming_capabilities {
        get;
        private set;
        default = null;
    }
    private HashSet<string> _capabilities = null;

    public TlsCertificate certificate = null;
    public string certificate_pem {
        owned get {
            if (this.certificate == null) {
                return "";
            }
            return this.certificate.certificate_pem;
        }
        private set {
        }
    }
    public string certificate_fingerprint {
        get; private set; default = "";
    }

    /**
     * verification_key:
     *
     * Pairing verification key, matching KDE Connect's algorithm
     * (PairingHandler::verificationKey() in kdeconnect-kde): SHA256 of both
     * devices' public keys (larger byte-array first), mixed with the
     * pairing timestamp for protocol version >= 8, first 8 hex chars,
     * uppercase. Both sides compute the same code because the timestamp
     * used is the one carried in the original pairing request packet.
     */
    public string verification_key {
        owned get {
            if (this.certificate == null) {
                return "";
            }
            var core = Core.instance ();
            int64 ts = (this.protocol_version >= 8) ? this._pairing_timestamp : 0;
            var key = Crypt.verification_key (core.certificate.certificate_pem,
                                              this.certificate.certificate_pem,
                                              ts);
            debug ("verification_key: protocol_version=%u, timestamp=%s, key=%s",
                   this.protocol_version, ts.to_string (), key);
            return key;
        }
    }

    // set to true if pair request was sent and we are awaiting a response
    private bool _pair_in_progress = false;
    // set to true when user requests pairing but channel isn't live yet;
    // cleared as soon as the pair packet is actually sent
    private bool _pair_pending_send = false;
    private uint _pair_timeout_source = 0;
    // timestamp shared by both peers for the current pairing exchange,
    // used as part of the verification_key computation (protocol >= 8)
    private int64 _pairing_timestamp = 0;
    // outgoing packet queue: packets that could not be sent yet because
    // _channel was present but not yet secure; flushed once the secure
    // connection is established (see secure_incoming_channel)
    private ArrayList<Packet> _outgoing_queue;

    private DeviceChannel _channel = null;

    // registered packet handlers
    private HashMap<string, PacketHandlerInterface> _handlers;

    private Device () {
        incoming_capabilities = new ArrayList<string>();
        outgoing_capabilities = new ArrayList<string>();
        _capabilities = new HashSet<string>();
        _handlers = new HashMap<string, PacketHandlerInterface>();
        _outgoing_queue = new ArrayList<Packet>();
    }

    /**
     * Constructs a new Device wrapper based on identity packet.
     *
     * @param pkt identity packet
     * @param host source host that the packet came from
     */
    public Device.from_discovered_device (DiscoveredDevice disc) {
        this();

        this.host = disc.host;
        this.device_name = disc.device_name;
        this.device_id = disc.device_id;
        this.device_type = disc.device_type;
        this.protocol_version = disc.protocol_version;
        this.tcp_port = disc.tcp_port;
        this.outgoing_capabilities = new ArrayList<string>.wrap (disc.outgoing_capabilities);

        this.incoming_capabilities = new ArrayList<string>.wrap (disc.incoming_capabilities);

        debug ("new device: %s", this.to_string ());
    }

    /**
     * Constructs a new Device wrapper based on data read from device
     * cache file.
     *
     * @cache: device cache file
     * @name: device name
     */
    public static Device ? new_from_cache (KeyFile cache, string name) {
        debug ("device from cache group %s", name);

        try {
            var dev = new Device ();
            dev.device_id = cache.get_string (name, "deviceId");
            dev.device_name = DiscoveredDevice.filter_name (cache.get_string (name, "deviceName"));
            dev.device_type = cache.get_string (name, "deviceType");
            dev.protocol_version = cache.get_integer (name, "protocolVersion");
            dev.tcp_port = (uint) cache.get_integer (name, "tcpPort");
            var last_ip_str = cache.get_string (name, "lastIPAddress");
            debug ("last known address: %s:%u", last_ip_str, dev.tcp_port);
            dev.allowed = cache.get_boolean (name, "allowed");
            dev.is_paired = cache.get_boolean (name, "paired");
            try {
                var cached_certificate = cache.get_string (name, "certificate");
                if (cached_certificate != "") {
                    var cert = new TlsCertificate.from_pem (cached_certificate,
                                                            cached_certificate.length);
                    dev.update_certificate (cert);
                }
            } catch (KeyFileError e) {
                if (e is KeyFileError.KEY_NOT_FOUND) {
                    warning ("device %s using older cache format",
                             dev.device_id);
                } else {
                    throw e;
                }
            }
            dev.outgoing_capabilities = new ArrayList<string>.wrap (cache.get_string_list (name,
                                                                                           "outgoing_capabilities"));

            dev.incoming_capabilities = new ArrayList<string>.wrap (cache.get_string_list (name,
                                                                                           "incoming_capabilities"));

            var host = new InetAddress.from_string (last_ip_str);
            if (host == null) {
                debug ("failed to parse last known IP address (%s) for device %s",
                       last_ip_str, name);
                return null;
            }
            dev.host = host;

            return dev;
        } catch (Error e) {
            warning ("failed to load device data from cache: %s", e.message);
            return null;
        }
    }

    ~Device () {
    }

    /**
     * Generates a unique string for this device
     */
    public string to_unique_string () {
        return Utils.make_unique_device_string (this.device_id,
                                                this.device_name,
                                                this.device_type,
                                                this.protocol_version);
    }

    public string to_string () {
        return Utils.make_device_string (this.device_id,
                                         this.device_name,
                                         this.device_type,
                                         this.protocol_version);
    }

    /**
     * Dump device information to cache
     *
     * @cache: device cache
     * @name: group name
     */
    public void to_cache (KeyFile cache, string name) {
        cache.set_string (name, "deviceId", this.device_id);
        cache.set_string (name, "deviceName", this.device_name);
        cache.set_string (name, "deviceType", this.device_type);
        cache.set_integer (name, "protocolVersion", (int) this.protocol_version);
        cache.set_integer (name, "tcpPort", (int) this.tcp_port);
        cache.set_string (name, "lastIPAddress", this.host.to_string ());
        cache.set_boolean (name, "allowed", this.allowed);
        cache.set_boolean (name, "paired", this.is_paired);
        cache.set_string (name, "certificate", this.certificate_pem);
        cache.set_string_list (name, "outgoing_capabilities",
                               this.outgoing_capabilities.to_array ());
        cache.set_string_list (name, "incoming_capabilities",
                               this.incoming_capabilities.to_array ());
    }

    private async void greet () {
        // Send our identity packet in plain text first
        var core = Core.instance ();
        string name = core.config.get_name ();
        string uuid = core.config.get_uuid ();
        var pkt = Packet.new_identity (name,
                                       uuid,
                                       core.handlers.interfaces,
                                       core.handlers.interfaces,
                                       "desktop",
                                       core.config.get_tcp_port ());
        try {
            yield _channel.send_identity_plain_text (pkt);
        } catch (Error e) {
            warning ("failed to send plain text identity packet: %s", e.message);
            close_and_cleanup ();
            return;
        }

        // Now switch to secure channel
        var secure = yield _channel.secure (this.certificate);

        GLib.message ("secure: %s", secure.to_string ());

        if (secure) {
            this.is_active = true;
            this.update_certificate (_channel.peer_certificate);

            // Send our identity packet inside the secure channel
            yield _channel.send (Packet.new_identity (name,
                                                       uuid,
                                                       core.handlers.interfaces,
                                                       core.handlers.interfaces,
                                                       "desktop",
                                                        core.config.get_tcp_port ()));

            this.maybe_pair ();
            flush_outgoing_queue.begin ();
        } else {
            warning ("failed to enable secure channel");
            close_and_cleanup ();
        }
    }

    /**
     * initiate_pair:
     *
     * Mark that a PC-initiated pairing is in progress so that maybe_pair()
     * will send the pair packet as soon as a live channel exists.
     * Call this before activate() when the device is not yet connected.
     */
    public void initiate_pair () {
        // Clear any stale timeout to avoid phantom pair_timeout() fires
        // from a previous abandoned pairing attempt.
        if (_pair_timeout_source != 0) {
            Source.remove (_pair_timeout_source);
            _pair_timeout_source = 0;
        }
        _pairing_timestamp = GLib.get_real_time () / 1000000;
        // flag: send pair packet on the next live channel.
        _pair_pending_send = true;
        _pair_in_progress = true;
        GLib.message ("initiate_pair: pending pair send for %s, timestamp=%s", this.device_name, _pairing_timestamp.to_string ());
    }

    /**
     * pair: sent pair request
     *
     * Internally changes pair requests state tracking.
     *
     * @param expect_response se to true if expecting a response
     */
    public async void pair (bool expect_response = true) {
        if (_channel != null) {
            GLib.message ("pair(): start pairing for %s, timestamp=%" + int64.FORMAT, this.device_name, this._pairing_timestamp);

            if (expect_response == true) {
                _pair_in_progress = true;
                // Clear any stale timeout before setting a fresh one.
                if (_pair_timeout_source != 0) {
                    Source.remove (_pair_timeout_source);
                    _pair_timeout_source = 0;
                }
                // pairing timeout
                _pair_timeout_source = Timeout.add_seconds (PAIR_TIMEOUT,
                                                            this.pair_timeout);
                // Only update the timestamp if initiate_pair() didn't already set one.
                // This preserves the agreed timestamp between PC and phone.
                if (this._pairing_timestamp == 0) {
                    this._pairing_timestamp = GLib.get_real_time () / 1000000;
                }
            } else if (this._pairing_timestamp == 0) {
                // sending a confirmation without ever having a timestamp
                // (shouldn't normally happen) - fall back to current time
                this._pairing_timestamp = GLib.get_real_time () / 1000000;
            }
            // send request, reusing the shared pairing timestamp so that
            // both peers agree on the same verification_key input
            try {
                yield _channel.send (Packet.new_pair (true, this._pairing_timestamp));
                GLib.message ("pair(): pair request packet sent to %s", this.device_name);
            } catch (Error e) {
                warning ("pair(): failed to send pair request packet: %s", e.message);
            }
        } else {
            warning ("pair(): cannot send pair request, _channel is null");
        }
    }

    /**
     * unpair: send unpair request
     *
     * Sends a pair=false packet to the remote device and updates local pair state.
     */
    public async void unpair () {
        if (_channel != null) {
            debug ("sending unpair request");
            try {
                yield _channel.send (Packet.new_pair (false));
            } catch (Error e) {
                warning ("failed to send unpair request: %s", e.message);
            }
        }

        // Update local state and notify subscribers (which saves the cache and deactivates the device link)
        this.is_paired = false;
        paired (false);

        // Remove device entry from configuration to prevent re‑loading
        var core = Core.instance ();
        string group_name = this.device_name.replace (" ", "-").down ();
        core.config.remove_device (group_name);
    }

    private bool pair_timeout () {
        debug ("pair request timeout");

        _pair_timeout_source = 0;
        _pair_pending_send = false;

        // handle failed pairing
        handle_pair (false);

        // remove timeout source
        return false;
    }

    /**
     * maybe_pair:
     *
     * Called after TLS channel is established. If already paired, just notify
     * local subscribers so the connection is accepted. Do NOT send a pair=true
     * packet — KDE Connect protocol only exchanges pair packets when initiating
     * or breaking a pairing, not on every reconnect.
     *
     * If the remote side lost its pairing state it will send pair=true to us;
     * handle_pair_packet() will respond with pair=true automatically.
     */
    public void maybe_pair () {
        if (is_paired == false) {
            if (_pair_pending_send || _pair_in_progress) {
                if (_channel != null && _channel.is_secure) {
                    // Clear the flag immediately so repeated calls don't resend
                    _pair_pending_send = false;
                    GLib.message ("maybe_pair: pair pending for %s, sending pair request on live channel", this.device_name);
                    // Note: pair() will set _pair_in_progress = true when it sends
                    this.pair.begin (true);
                } else {
                    GLib.message ("maybe_pair: pair pending for %s, waiting for secure channel...", this.device_name);
                }
            } else {
                // Not paired: wait for user or peer to initiate pairing.
                GLib.message ("maybe_pair: device %s is not paired, waiting for user or peer to initiate pairing", this.device_name);
            }
        } else {
            GLib.message ("maybe_pair: device %s is paired, connection active!", this.device_name);
            if (_channel != null && _channel.is_secure) {
                connected ();
            }
            // Already paired: tell local subscribers (manager, D-Bus proxy, etc.)
            // without sending any packet to the remote device.
            debug ("device already paired, accepting incoming packets");
            paired (true);
        }
    }

    public async void accept_pair () {
        debug ("accept_pair called");
        this.is_paired = true;
        paired (true);
        try {
            yield this.pair (false);
        } catch (Error e) {
            warning ("failed to send pair accept: %s", e.message);
        }
    }

    public async void reject_pair () {
        debug ("reject_pair called");
        this.is_paired = false;
        paired (false);
        try {
            yield _channel.send (Packet.new_pair (false));
        } catch (Error e) {
            warning ("failed to send pair reject: %s", e.message);
        }
    }

    /**
     * activate:
     *
     * Activate device. Triggers sending of #paired signal after
     * successfuly opening a connection.
     */
    public void activate () {
        if (_channel != null) {
            debug ("device %s already active", this.to_string ());
            return;
        }

        _channel = new DeviceChannel (this.host, this.tcp_port);
        _channel.disconnected.connect (this.on_channel_disconnected);
        _channel.packet_received.connect (this.on_channel_packet_received);
        _channel.open.begin ((c, res) => {
            this.channel_openend (_channel.open.end (res));
        });
    }

    public void activate_with_channel (DeviceChannel channel) {
        GLib.message ("activate_with_channel: setting up new channel for device %s", this.device_name);
        if (this.host == null && channel.remote_address != null) {
            this.host = channel.remote_address.address;
            this.tcp_port = channel.remote_address.port;
        }

        this.secure_incoming_channel.begin (channel);
    }

    private async void secure_incoming_channel (DeviceChannel new_channel) {
        if (this._channel != null && this._channel != new_channel) {
            GLib.message ("secure_incoming: replacing old channel for %s", this.device_name);
            this._channel.disconnected.disconnect (this.on_channel_disconnected);
            this._channel.packet_received.disconnect (this.on_channel_packet_received);
            this._channel.close ();
        }

        this._channel = new_channel;
        this._channel.disconnected.connect (this.on_channel_disconnected);
        this._channel.packet_received.connect (this.on_channel_packet_received);

        var secure = yield new_channel.secure (this.certificate);
        GLib.message ("secure incoming connection: %s", secure.to_string ());
        if (secure) {
            this.is_active = true;
            connected ();
            this.update_certificate (_channel.peer_certificate);

            // Send our identity packet inside the secure channel
            var core = Core.instance ();
            string name = core.config.get_name ();
            string uuid = core.config.get_uuid ();
            try {
                yield _channel.send (Packet.new_identity (name,
                                                           uuid,
                                                           core.handlers.interfaces,
                                                           core.handlers.interfaces,
                                                           "desktop",
                                                           core.config.get_tcp_port ()));
            } catch (Error e) {
                warning ("secure_incoming: failed to send secure identity packet: %s", e.message);
            }

            this.maybe_pair ();
            flush_outgoing_queue.begin ();
        } else {
            warning ("failed to enable secure channel for incoming connection");
            this._channel.disconnected.disconnect (this.on_channel_disconnected);
            this._channel.packet_received.disconnect (this.on_channel_packet_received);
            new_channel.close ();
        }
    }

    /**
     * deactivate:
     *
     * Deactivate device
     */
    public void deactivate () {
        if (_channel != null) {
            close_and_cleanup ();
        }
    }

    /**
     * channel_openend:
     *
     * Callback after DeviceChannel.open() has completed. If the
     * channel was successfuly opened, proceed with handshake.
     */
    private void channel_openend (bool result) {
        debug ("channel openend: %s", result.to_string ());

        connected ();

        if (result == true) {
            greet.begin ();
        } else {
            // failed to open channel, invoke cleanup
            channel_closed_cleanup ();
        }
    }

    private void packet_received (Packet pkt) {
        if (pkt.pkt_type == Packet.PAIR) {
            GLib.message ("packet_received: GOT PAIR PACKET from %s!", this.device_name);
            handle_pair_packet (pkt);
        } else if (pkt.pkt_type == Packet.IDENTITY) {
            // identity packet during connection handshake
            vdebug ("got identity packet");
        } else {
            if (this.is_paired == false) {
                warning ("not paired and got a packet of type %s, ignoring", pkt.pkt_type);
                return;
            }

            // emit signal
            message (pkt);
        }
    }

    /**
     * handle_pair_packet:
     *
     * Handle incoming packet of Packet.PAIR type. Inside, try to
     * guess if we got a response for a pair request, or is this an
     * unsolicited pair request coming from mobile.
     */
    private void handle_pair_packet (Packet pkt) {
        assert (pkt.pkt_type == Packet.PAIR);

        GLib.message ("handle_pair_packet: processing pair packet from %s", this.device_name);

        bool pair = pkt.body.get_boolean_member ("pair");

        // Only adopt the peer's timestamp when this is a fresh incoming
        // request (i.e. we did not initiate pairing ourselves). If we did
        // initiate (_pair_in_progress == true), this packet is the peer's
        // response to our request, so we keep our own timestamp - this
        // matches kdeconnect-kde's PairingHandler::packetReceived() logic
        // and ensures both sides hash the same timestamp value.
        if (pair && !_pair_in_progress && pkt.body.has_member ("timestamp")) {
            this._pairing_timestamp = pkt.body.get_int_member ("timestamp");
        }

        handle_pair (pair);
    }

    /**
     * handle_pair:
     * @pair: pairing status
     *
     * Update device pair status.
     */
    private void handle_pair (bool pair) {
        if (this._pair_timeout_source != 0) {
            Source.remove (_pair_timeout_source);
            this._pair_timeout_source = 0;
        }

        GLib.message ("handle_pair: pair in progress: %s, pair pending: %s, is paired: %s, pair packet: %s",
               _pair_in_progress.to_string (), _pair_pending_send.to_string (),
               this.is_paired.to_string (), pair.to_string ());
        if (_pair_in_progress == true || (pair == true && _pair_pending_send == true)) {
            // response to host initiated pairing
            if (pair == true) {
                GLib.message ("device %s is paired, pairing complete!", this.device_name);
                this.is_paired = true;
            } else {
                warning ("pairing rejected by device %s", this.device_name);
                this.is_paired = false;
            }
            // pair completed
            _pair_in_progress = false;
            _pair_pending_send = false;
        } else {
            GLib.message ("unsolicited pair change from device %s, pair status: %s",
                   this.device_name, pair.to_string ());
            if (pair == false) {
                // unpair from device
                this.is_paired = false;
            } else {
                if (this.is_paired) {
                    GLib.message ("already paired with %s, ignoring redundant pair packet", this.device_name);
                } else {
                    GLib.message ("incoming unsolicited pairing request from %s, emitting pair_requested signal", this.device_name);
                    pair_requested (this.verification_key);
                    return;
                }
            }
        }

        // emit signal
        paired (is_paired);
    }

    private void on_channel_disconnected (DeviceChannel channel) {
        this.handle_disconnect ();
    }

    private void on_channel_packet_received (DeviceChannel channel, Packet pkt) {
        this.packet_received (pkt);
    }

    /**
     * handle_disconnect:
     *
     * Handler for DeviceChannel.disconnected() signal
     */
    private void handle_disconnect () {
        // channel got disconnected
        debug ("channel disconnected");
        close_and_cleanup ();
    }

    private void close_and_cleanup () {
        if (_channel != null) {
            _channel.close ();
            channel_closed_cleanup ();
        }
    }

    /**
     * channel_closed_cleanup:
     *
     * Single cleanup point after channel has been closed
     */
    private void channel_closed_cleanup () {
        debug ("close cleanup");
        if (_channel != null) {
            _channel.disconnected.disconnect (this.on_channel_disconnected);
            _channel.packet_received.disconnect (this.on_channel_packet_received);
            _channel = null;
        }

        this.is_active = false;

        // emit disconnected
        disconnected ();
    }

    /**
     * register_capability_handler:
     * @cap: capability, eg. kdeconnect.notification
     * @h: packet handler
     *
     * Keep track of capability handler @h that supports capability @cap.
     * Register oneself with capability handler.
     */
    public void register_capability_handler (string cap,
                                             PacketHandlerInterface h) {
        assert (this.has_capability_handler (cap) == false);

        this._handlers.@set (cap, h);
        // make handler connect to device
        h.use_device (this);
    }

    /**
     * has_capability_handler:
     * @cap: capability, eg. kdeconnect.notification
     *
     * Returns true if there is a handler of capability @cap registed for this
     * device.
     */
    public bool has_capability_handler (string cap) {
        return this._handlers.has_key (cap);
    }

    /**
     * unregister_capability_handler:
     * @cap: capability, eg. kdeconnect.notification
     *
     * Unregisters a handler for capability @cap.
     */
    private void unregister_capability_handler (string cap) {
        PacketHandlerInterface handler;
        this._handlers.unset (cap, out handler);
        if (handler != null) {
            // make handler release the device
            handler.release_device (this);
        }
    }

    /**
     * merge_capabilities:
     * @added[out]: capabilities that were added
     * @removed[out]: capabilities that were removed
     *
     * Merge and update existing `outgoing_capabilities` and
     * `incoming_capabilities`. Returns lists of added and removed capabilities.
     */
    private void merge_capabilities (out HashSet<string> added,
                                     out HashSet<string> removed) {

        var caps = new HashSet<string>();
        caps.add_all (this.outgoing_capabilities);
        caps.add_all (this.incoming_capabilities);

        added = new HashSet<string>();
        added.add_all (caps);

        // TODO: simplify capability names, eg kdeconnect.telephony.request ->
        // kdeconnect.telephony
        added.remove_all (this._capabilities);

        removed = new HashSet<string>();
        removed.add_all (this._capabilities);
        removed.remove_all (caps);

        this._capabilities = caps;
    }

    /**
     * update_from_device:
     * @other_dev: other device
     *
     * Update information/state of this device using data from @other_dev. This
     * may happen in case when a discovery packet was received, or a device got
     * connected. In such case, a `this` device (which was likely created from
     * cached data) needs to be updated.
     *
     * As a side effect, updating capabilities will emit @capability_added
     * and @capability_removed signals.
     */
    public void update_from_device (Device other_dev) {
        this.outgoing_capabilities = other_dev.outgoing_capabilities;
        this.incoming_capabilities = other_dev.incoming_capabilities;

        HashSet<string> added;
        HashSet<string> removed;
        this.merge_capabilities (out added, out removed);

        foreach (var c in added) {
            debug ("added: %s", c);
            capability_added (c);
        }

        var core = Core.instance ();
        foreach (var c in this._capabilities) {
            var norm_cap = PacketHandlers.to_capability (c);
            if (!has_capability_handler (norm_cap)) {
                var h = core.handlers.get_capability_handler (norm_cap);
                if (h != null)
                    register_capability_handler (norm_cap, h);
            }
        }

        foreach (var c in removed) {
            debug ("removed: %s", c);
            capability_removed (c);
            // remove capability handlers
            this.unregister_capability_handler (c);
        }


        if (this.host == null || (other_dev.host != null && this.host.to_string () != other_dev.host.to_string ())) {
            if (this.host != null && other_dev.host != null) {
                debug ("host address changed from %s to %s",
                       this.host.to_string (), other_dev.host.to_string ());
                // deactivate first
                this.deactivate ();
            }

            if (other_dev.host != null) {
                host = other_dev.host;
                tcp_port = other_dev.tcp_port;
            }
        }
    }

    private void update_certificate (TlsCertificate cert) {
        this.certificate = cert;

        // prepare fingerprint as uppercase colon-separated hex bytes (SHA256)
        var fingerprint = Crypt.fingerprint_certificate (cert.certificate_pem);
        var sb = new StringBuilder.sized (fingerprint.length * 3);
        foreach (var b in fingerprint) {
            if (sb.len > 0) {
                sb.append_c (':');
            }
            sb.append_printf ("%02x", b);
        }

        this.certificate_fingerprint = sb.str.up ();
    }

    public void send (Packet pkt) {
        if (this._channel != null && this._channel.is_secure) {
            GLib.message ("send: sending packet %s directly to %s", pkt.pkt_type, this.device_name);
            _channel.send.begin (pkt);
        } else {
            GLib.message ("send: queuing packet %s for %s (channel=%s, secure=%s)",
                   pkt.pkt_type, this.device_name,
                   (this._channel != null).to_string (),
                   (this._channel != null && this._channel.is_secure).to_string ());
            _outgoing_queue.add (pkt);
        }
    }

    private async void flush_outgoing_queue () {
        if (_outgoing_queue.size == 0)
            return;
        if (this._channel == null || !this._channel.is_secure)
            return;
        GLib.message ("flush_outgoing_queue: sending %d queued packets", _outgoing_queue.size);
        var queue_copy = new Gee.ArrayList<Packet> ();
        queue_copy.add_all (_outgoing_queue);
        _outgoing_queue.clear ();
        foreach (var pkt in queue_copy) {
            GLib.message ("flush_outgoing_queue: sending %s", pkt.pkt_type);
            yield _channel.send (pkt);
        }
    }
}
