[DBus (name = "org.xconnect.Device.RunCommand")]
public interface RunCommandIface : Object {
}

[DBus (name = "org.xconnect.Device.RunRequestCommand")]
public interface RunRequestCommandIface : Object {
    public abstract void request_command_list () throws Error;
}
