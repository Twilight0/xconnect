namespace Xconnect {

    [DBus (name = "org.xconnect.Device.ConnectivityReport")]
    public interface ConnectivityIface : Object {

        public abstract string cellular_network_type {
            owned get;
        }
        public abstract int32 cellular_network_strength {
            owned get;
        }
    }
}
