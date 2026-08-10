[DBus (name = "org.xconnect.Device.LockDevice")]
public interface LockDeviceIface : Object {
    public abstract bool is_locked { get; }
    public abstract void set_locked (bool lock) throws Error;
}
