import sys
import json
import gi
import os
import tempfile


gi.require_version("Gtk", "3.0")
gi.require_version("Wnck", "3.0")
gi.require_version("GdkX11", "3.0")

from gi.repository import Gtk, Gdk, GdkX11, Wnck, GLib


class WindowBackend:
    def __init__(self):
        self.icon_dir = tempfile.TemporaryDirectory(
            prefix="quickshell-dock-icons-"
        )

        self.icon_cache = {}
        self.icon_serial = 0
        self.stdin_buffer = b""

        Gtk.init([])

        Wnck.set_client_type(Wnck.ClientType.PAGER)

        self.screen = Wnck.Screen.get_default()

        if self.screen is None:
            raise RuntimeError("Cannot access X11 screen")

        self.screen.force_update()

        self.watched = {}
        self.pending_update = False

        self.screen.connect(
            "window-opened", self.on_window_opened
        )
        self.screen.connect(
            "window-closed", self.on_window_closed
        )
        self.screen.connect(
            "active-window-changed", self.on_changed
        )
        self.screen.connect(
            "active-workspace-changed", self.on_changed
        )

        for window in self.screen.get_windows():
            self.watch_window(window)

        GLib.io_add_watch(
            sys.stdin,
            GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR,
            self.on_command,
        )

        self.publish()

    def get_window_icon(self, window):
        xid = window.get_xid()

        if xid in self.icon_cache:
            return self.icon_cache[xid]

        if window.get_icon_is_fallback():
            return ""

        icon = window.get_icon()

        if icon is None:
            return ""

        self.icon_serial += 1
        path = os.path.join(
            self.icon_dir.name,
            f"{xid}-{self.icon_serial}.png"
        )

        icon.savev(path, "png", [], [])

        self.icon_cache[xid] = path

        return path

    def timestamp(self):
        root = Gdk.get_default_root_window()
        return GdkX11.x11_get_server_time(root)

    def watch_window(self, window):
        xid = window.get_xid()

        if xid in self.watched:
            return

        handlers = [
            window.connect("name-changed", self.on_changed),
            window.connect("state-changed", self.on_changed),
            window.connect("workspace-changed", self.on_changed),
            window.connect("class-changed", self.on_changed),
            window.connect("geometry-changed", self.on_changed),
        ]

        self.watched[xid] = handlers

    def on_window_opened(self, screen, window):
        self.watch_window(window)
        self.schedule_update()

    def on_window_closed(self, screen, window):
        xid = window.get_xid()
        for handler in self.watched.pop(xid, []):
            window.disconnect(handler)

        icon_path = self.icon_cache.pop(xid, None)
        if icon_path is not None:
            try:
                os.unlink(icon_path)
            except FileNotFoundError:
                pass

        self.schedule_update()

    def on_changed(self, *args):
        self.schedule_update()

    def schedule_update(self):
        if not self.pending_update:
            self.pending_update = True
            GLib.idle_add(self.publish)

    def publish(self):
        active_workspace = self.screen.get_active_workspace()
        self.pending_update = False

        active = self.screen.get_active_window()
        windows = []

        for window in self.screen.get_windows():
            if window.is_skip_tasklist():
                continue

            if window.get_window_type() not in (
                Wnck.WindowType.NORMAL,
                Wnck.WindowType.DIALOG,
            ):
                continue

            workspace = window.get_workspace()

            x, y, width, height = window.get_geometry()

            visible = (
                active_workspace is not None
                and window.is_visible_on_workspace(active_workspace)
            )

            windows.append({
                "x": x,
                "y": y,
                "width": width,
                "height": height,
                "visible": visible,
                "fullscreen": window.is_fullscreen(),
                "id": hex(window.get_xid()),
                "title": window.get_name(),
                "iconPath": self.get_window_icon(window),
                "windowClass": (
                    window.get_class_group_name() or ""
                ),
                "instance": (
                    window.get_class_instance_name() or ""
                ),
                "workspace": (
                    workspace.get_number()
                    if workspace else -1
                ),
                "minimized": window.is_minimized(),
                "active": window.is_active(),
            })

        message = {
            "type": "windows",
            "activeWindow": (
                hex(active.get_xid()) if active else ""
            ),
            "windows": windows,
        }

        print(json.dumps(message), flush=True)

        return False

    def find_window(self, window_id):
        xid = int(str(window_id), 0)

        return next(
            (
                window
                for window in self.screen.get_windows()
                if window.get_xid() == xid
            ),
            None,
        )

    def focus(self, window):
        timestamp = self.timestamp()
        workspace = window.get_workspace()
        active_workspace = self.screen.get_active_workspace()

        if workspace is not None:
            if (
                active_workspace is None
                or workspace.get_number() != active_workspace.get_number()
            ):
                workspace.activate(timestamp)

        if window.is_minimized():
            window.unminimize(timestamp)

        window.activate(timestamp)

    def execute(self, command):
        action = command.get("action")

        if action == "refresh":
            self.screen.force_update()
            self.publish()
            return

        window = self.find_window(command["id"])

        if window is None:
            return

        if action == "focus":
            self.focus(window)

        elif action == "minimize":
            window.minimize()

        elif action == "toggle":
            if window.is_minimized() or not window.is_active():
                self.focus(window)
            else:
                window.minimize()

        elif action == "close":
            window.close(self.timestamp())

    def on_command(self, source, condition):
        data = b""
        if condition & GLib.IO_IN:
            try:
                data = os.read(sys.stdin.fileno(), 65536)
            except BlockingIOError:
                return True

            if data:
                self.stdin_buffer += data
                while b"\n" in self.stdin_buffer:
                    line, self.stdin_buffer = self.stdin_buffer.split(b"\n", 1)
                    if not line.strip():
                        continue

                    try:
                        self.execute(json.loads(line.decode("utf-8")))
                    except Exception as error:
                        print(error, file=sys.stderr, flush=True)

                return True

        if condition & (GLib.IO_HUP | GLib.IO_ERR) or not data:
            Gtk.main_quit()
            return False

    def run(self):
        Gtk.main()


if __name__ == "__main__":
    WindowBackend().run()
