[DBus (name = "org.xconnect.Device.Clipboard")]
public interface ClipboardIface : Object {
    public abstract void send_clipboard_text (string text) throws Error;
    public signal void clipboard_text_received (string text);
    public signal void clipboard_file_received (string path);
}
