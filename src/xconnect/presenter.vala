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
 * PresenterHandler:
 *
 * Handles kdeconnect.presenter packets.
 * Allows using the phone as a presentation remote control.
 */
class PresenterHandler : Object, PacketHandlerInterface {

    public const string PRESENTER = "kdeconnect.presenter";
    private Gtk.Window? _overlay = null;
    private Gtk.DrawingArea? _drawing_area = null;
    private double _x = 0.5;
    private double _y = 0.5;

    public string get_pkt_type () {
        return PRESENTER;
    }

    private PresenterHandler () {
    }

    public static PresenterHandler instance () {
        return new PresenterHandler ();
    }

    public void use_device (Device dev) {
        debug ("use device %s for presenter", dev.to_string ());
        dev.message.connect (this.message);
    }

    public void release_device (Device dev) {
        debug ("release device %s", dev.to_string ());
        dev.message.disconnect (this.message);
    }

    private void message (Device dev, Packet pkt) {
        if (pkt.pkt_type != PRESENTER) {
            return;
        }

        debug ("got presenter packet");

        if (pkt.body.has_member ("stop") && pkt.body.get_boolean_member ("stop")) {
            stop_overlay ();
            stop_presenter (dev);
            return;
        }

        if (pkt.body.has_member ("start") && pkt.body.get_boolean_member ("start")) {
            start_overlay ();
            start_presenter (dev);
        }

        if (pkt.body.has_member ("dx") || pkt.body.has_member ("dy")) {
            double dx = 0;
            double dy = 0;
            if (pkt.body.has_member ("dx"))
                dx = pkt.body.get_double_member ("dx");
            if (pkt.body.has_member ("dy"))
                dy = pkt.body.get_double_member ("dy");
            move_overlay (dx, dy);
            pointer_move (dev, dx, dy);
        }
    }

    private void start_overlay () {
        if (_overlay != null) {
            _x = 0.5;
            _y = 0.5;
            _overlay.show_all ();
            present_overlay ();
            _drawing_area.queue_draw ();
            return;
        }

        if (Gdk.Display.get_default () == null) {
            warning ("cannot start presenter overlay without a display");
            return;
        }

        _overlay = new Gtk.Window (Gtk.WindowType.TOPLEVEL);
        _overlay.set_decorated (false);
        _overlay.set_resizable (false);
        _overlay.set_app_paintable (true);
        _overlay.set_accept_focus (false);
        _overlay.set_focus_on_map (false);
        _overlay.set_keep_above (true);
        _overlay.set_skip_taskbar_hint (true);
        _overlay.set_skip_pager_hint (true);

        var screen = _overlay.get_screen ();
        var visual = screen.get_rgba_visual ();
        if (visual != null)
            _overlay.set_visual (visual);

        _drawing_area = new Gtk.DrawingArea ();
        _drawing_area.set_has_window (false);
        _drawing_area.set_hexpand (true);
        _drawing_area.set_vexpand (true);
        _drawing_area.draw.connect ((area, cr) => {
            double px = _x * area.get_allocated_width ();
            double py = _y * area.get_allocated_height ();
            cr.set_source_rgba (1.0, 0.0, 0.0, 0.20);
            cr.arc (px, py, 24.0, 0.0, 2.0 * Math.PI);
            cr.fill ();
            cr.set_source_rgba (1.0, 0.10, 0.10, 0.95);
            cr.arc (px, py, 10.0, 0.0, 2.0 * Math.PI);
            cr.fill ();
            return false;
        });
        _overlay.add (_drawing_area);
        _overlay.show_all ();
        present_overlay ();

        var window = _overlay.get_window ();
        if (window != null)
            window.set_pass_through (true);
    }

    private void present_overlay () {
        if (_overlay == null)
            return;
        var screen = _overlay.get_screen ();
        int monitor_index = screen.get_primary_monitor ();
        Gdk.Rectangle geometry;
        screen.get_monitor_geometry (monitor_index, out geometry);
        _overlay.set_default_size (geometry.width, geometry.height);
        _overlay.move (geometry.x, geometry.y);
        _overlay.fullscreen_on_monitor (screen, monitor_index);
        _overlay.present ();
    }

    private void move_overlay (double dx, double dy) {
        if (_overlay == null || !_overlay.get_visible ())
            start_overlay ();
        if (_overlay == null)
            return;
        var screen = _overlay.get_screen ();
        int monitor_index = screen.get_primary_monitor ();
        Gdk.Rectangle geometry;
        screen.get_monitor_geometry (monitor_index, out geometry);
        double ratio = geometry.width > 0 && geometry.height > 0
            ? (double) geometry.width / geometry.height : 1.0;
        double sensitivity = Core.instance ().config.get_presenter_sensitivity ();
        _x = double.max (0.0, double.min (1.0, _x + dx * sensitivity));
        _y = double.max (0.0, double.min (1.0, _y + dy * ratio * sensitivity));
        _drawing_area.queue_draw ();
    }

    private void stop_overlay () {
        if (_overlay != null)
            _overlay.hide ();
    }

    public signal void pointer_move (Device dev, double dx, double dy);
    public signal void start_presenter (Device dev);
    public signal void stop_presenter (Device dev);
}
