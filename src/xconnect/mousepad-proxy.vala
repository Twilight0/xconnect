/**
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License version 2 as
 * published by the Free Software Foundation.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along
 * with this program; if not, write to the Free Software Foundation, Inc.,
 * 51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
 */

[DBus (name = "org.xconnect.Device.Mousepad")]
public class MousepadHandlerProxy : Object, PacketHandlerInterfaceProxy {

    private Device device = null;
    private MousepadHandler handler = null;
    private uint register_id = 0;

    public MousepadHandlerProxy.for_device_handler (Device dev,
                                                     PacketHandlerInterface iface) {
        this.device = dev;
        this.handler = (MousepadHandler) iface;
    }

    public void send_key_press (uint keysym, bool alt, bool ctrl,
                                 bool shift, bool meta) throws Error {
        this.handler.send_key_press (keysym, alt, ctrl, shift, meta);
    }

    public void send_keyboard_state (bool alt, bool ctrl, bool shift,
                                      bool meta) throws Error {
        this.handler.send_keyboard_state (this.device, alt, ctrl, shift, meta);
    }

    [DBus (visible = false)]
    public void bus_register (DBusConnection conn, string path) throws IOError {
        if (this.register_id == 0)
            this.register_id = conn.register_object (path, this);
    }

    [DBus (visible = false)]
    public void bus_unregister (DBusConnection conn) throws IOError {
        if (this.register_id != 0)
            conn.unregister_object (this.register_id);
        this.register_id = 0;
    }
}
