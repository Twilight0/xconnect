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

/**
 * ScreenMirrorHandler:
 *
 * Handles phone screen mirroring via scrcpy.
 * This is not a KDE Connect plugin but an xconnect extension.
 */
class ScreenMirrorHandler : Object {

    private static ScreenMirrorHandler? _instance = null;
    private Subprocess? scrcpy_process = null;

    private ScreenMirrorHandler () {
    }

    public static ScreenMirrorHandler instance () {
        if (_instance == null)
            _instance = new ScreenMirrorHandler ();
        return _instance;
    }

    /**
     * start_mirror:
     * @address: phone IP address
     * @port: phone TCP port (default 5555 for ADB)
     *
     * Start scrcpy screen mirroring session.
     */
    public bool start_mirror (string address, uint16 port = 0) throws Error {
        if (scrcpy_process != null && scrcpy_process.get_exit_status () == -1) {
            warning ("scrcpy already running");
            return false;
        }

        string target = address;
        if (!(":" in address) && port != 0) {
            target = "%s:%u".printf (address, port);
        }

        string[] args;
        if (":" in target || !target.contains (".")) {
            args = { "scrcpy", "-s", target };
        } else {
            args = { "scrcpy", "--tcpip=%s".printf (target) };
        }

        var cmd = string.joinv (" ", args);
        message ("starting screen mirror: %s", cmd);

        scrcpy_process = new Subprocess.newv (args, SubprocessFlags.NONE);
        return true;
    }

    /**
     * stop_mirror:
     *
     * Stop the running scrcpy session.
     */
    public void stop_mirror () {
        if (scrcpy_process != null) {
            scrcpy_process.force_exit ();
            scrcpy_process = null;
            message ("screen mirror stopped");
        }
    }

    /**
     * is_running:
     *
     * Check if a scrcpy session is active.
     */
    public bool is_running () {
        return scrcpy_process != null && scrcpy_process.get_exit_status () == -1;
    }
}
