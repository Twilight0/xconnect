namespace Xconnect {

    [DBus (name = "org.xconnect.Device.Notifications")]
    public interface NotificationIface : Object {

        public abstract string get_notifications () throws Error;

        public abstract uint get_notification_count () throws Error;

        public abstract void send_action (string id, string key) throws Error;

        public abstract void send_reply (string id, string message) throws Error;

        public abstract void send_cancel (string id) throws Error;

        public abstract void clear_notifications () throws Error;
    }
}
