[DBus (name = "org.xconnect.Device.Ping")]
public interface PingIface : Object {
    public abstract void send_ping (string custom_message = "") throws Error;
    public signal void ping ();
}
