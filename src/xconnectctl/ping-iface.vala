[DBus (name = "org.xconnect.Device.Ping")]
public interface PingIface : Object {
    public abstract void send_ping () throws Error;
    public signal void ping ();
}
