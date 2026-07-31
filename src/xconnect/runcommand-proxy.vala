[DBus (name = "org.xconnect.Device.RunCommand")]
public class RunCommandHandlerProxy : Object, PacketHandlerInterfaceProxy {

    private Device device = null;

    public RunCommandHandlerProxy.for_device_handler (Device dev,
                                                      PacketHandlerInterface iface) {
        this.device = dev;
    }

    [DBus (visible = false)]
    public void bus_register (DBusConnection conn, string path) throws IOError {
        conn.register_object (path, this);
    }

    [DBus (visible = false)]
    public void bus_unregister (DBusConnection conn) throws IOError {
    }
}

[DBus (name = "org.xconnect.Device.RunRequestCommand")]
public class RunRequestCommandHandlerProxy : Object, PacketHandlerInterfaceProxy {

    private Device device = null;
    private RunRequestCommandHandler handler = null;

    public RunRequestCommandHandlerProxy.for_device_handler (Device dev,
                                                              PacketHandlerInterface iface) {
        this.device = dev;
        this.handler = (RunRequestCommandHandler) iface;
    }

    [DBus (visible = false)]
    public void bus_register (DBusConnection conn, string path) throws IOError {
        conn.register_object (path, this);
    }

    [DBus (visible = false)]
    public void bus_unregister (DBusConnection conn) throws IOError {
    }

    public void request_command_list () throws Error {
        this.handler.request_command_list (this.device);
    }
}
