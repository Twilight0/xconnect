[DBus (name = "org.xconnect.Device.ScreensaverInhibit")]
public class ScreensaverInhibitHandlerProxy : Object, PacketHandlerInterfaceProxy {

    private Device device = null;
    private ScreensaverInhibitHandler handler = null;

    public ScreensaverInhibitHandlerProxy.for_device_handler (Device dev,
                                                               PacketHandlerInterface iface) {
        this.device = dev;
        this.handler = (ScreensaverInhibitHandler) iface;
        this.handler.screensaver_inhibit_changed.connect (this.inhibit_changed_cb);
    }

    [DBus (visible = false)]
    public void bus_register (DBusConnection conn, string path) throws IOError {
        conn.register_object (path, this);
    }

    [DBus (visible = false)]
    public void bus_unregister (DBusConnection conn) throws IOError {
    }

    public void send_inhibit (bool inhibit) throws Error {
        this.handler.send_inhibit (this.device, inhibit);
    }

    private void inhibit_changed_cb (Device dev, bool suppress) {
        if (this.device != dev)
            return;
        screensaver_inhibit_changed (suppress);
    }

    public signal void screensaver_inhibit_changed (bool suppress);
}
