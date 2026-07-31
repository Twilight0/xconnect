[DBus (name = "org.xconnect.Device.ScreensaverInhibit")]
public interface ScreensaverInhibitIface : Object {
    public abstract void send_inhibit (bool inhibit) throws Error;
    public signal void screensaver_inhibit_changed (bool suppress);
}
