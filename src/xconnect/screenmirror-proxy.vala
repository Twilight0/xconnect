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

[DBus (name = "org.xconnect.ScreenMirror")]
public class ScreenMirrorProxy : Object {

    private ScreenMirrorHandler handler = null;
    private uint register_id = 0;

    public bool is_running {
        get; private set; default = false;
    }

    public ScreenMirrorProxy () {
        this.handler = ScreenMirrorHandler.instance ();
    }

    public bool start_mirror (string address, uint16 port) throws Error {
        bool result = handler.start_mirror (address, port);
        this.is_running = result;
        return result;
    }

    public void stop_mirror () throws Error {
        handler.stop_mirror ();
        this.is_running = false;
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
