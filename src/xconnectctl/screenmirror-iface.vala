[DBus (name = "org.xconnect.ScreenMirror")]
public interface ScreenMirrorIface : Object {
    public abstract bool is_running { get; }
    public abstract bool start_mirror (string address, uint16 port) throws Error;
    public abstract void stop_mirror () throws Error;
}
