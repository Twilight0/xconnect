[DBus (name = "org.xconnect.Device.Clipboard")]
public class ClipboardHandlerProxy : Object, PacketHandlerInterfaceProxy {

    private Device device = null;
    private ClipboardHandler clipboard_handler = null;

    public ClipboardHandlerProxy.for_device_handler (Device dev,
                                                     PacketHandlerInterface iface) {
        this.device = dev;
        this.clipboard_handler = (ClipboardHandler) iface;
        this.clipboard_handler.clipboard_text_received.connect (this.text_received_cb);
        this.clipboard_handler.clipboard_file_received.connect (this.file_received_cb);
    }

    [DBus (visible = false)]
    public void bus_register (DBusConnection conn, string path) throws IOError {
        conn.register_object (path, this);
    }

    [DBus (visible = false)]
    public void bus_unregister (DBusConnection conn) throws IOError {
    }

    public void send_clipboard_text (string text) throws Error {
        this.clipboard_handler.send_clipboard_text (this.device, text);
    }

    private void text_received_cb (Device dev, string text) {
        if (this.device != dev)
            return;
        clipboard_text_received (text);
    }

    private void file_received_cb (Device dev, string path) {
        if (this.device != dev)
            return;
        clipboard_file_received (path);
    }

    public signal void clipboard_text_received (string text);
    public signal void clipboard_file_received (string path);
}
