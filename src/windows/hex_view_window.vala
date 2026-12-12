using ApkManager.Core;

namespace ApkManager.Windows {
    // Bounded hex + ASCII dump for binary APK entries, with open-externally action.
    public class HexViewWindow : Adw.Window {
        private const int BYTES_PER_LINE = 16;
        private string file_path;

        public HexViewWindow(Gtk.Window parent, string file_path, string title_text, int64 shown_bytes, int64 total_bytes) {
            Object(
                transient_for: parent,
                modal: false,
                title: title_text,
                default_width: 780,
                default_height: 560
            );
            this.file_path = file_path;
            build_ui(title_text, shown_bytes, total_bytes);
        }

        public static void present_file(Gtk.Window parent, string file_path, string? title_override = null) throws Error {
            if (!FileUtils.test(file_path, FileTest.IS_REGULAR)) {
                throw new IOError.NOT_FOUND("File not found: %s".printf(file_path));
            }
            var info = File.new_for_path(file_path).query_info(
                FileAttribute.STANDARD_SIZE,
                FileQueryInfoFlags.NONE
            );
            var total = info.get_size();
            var show = total < MAX_PREVIEW_BYTES ? total : MAX_PREVIEW_BYTES;

            uint8[] data = new uint8[show];
            var stream = File.new_for_path(file_path).read(null);
            size_t got = 0;
            stream.read_all(data, out got, null);
            stream.close(null);
            if (got < data.length) {
                data.resize((int) got);
            }

            var title = title_override ?? Path.get_basename(file_path);
            var win = new HexViewWindow(parent, file_path, title, (int64) got, total);
            win.set_hex_text(format_hex(data));
            win.present();
        }

        private Gtk.TextView text_view;

        private void build_ui(string title_text, int64 shown_bytes, int64 total_bytes) {
            var toolbar = new Adw.ToolbarView();
            var header = new Adw.HeaderBar();
            var subtitle = shown_bytes < total_bytes
                ? "%s · showing first %s of %s".printf(
                    file_path,
                    format_bytes(shown_bytes),
                    format_bytes(total_bytes)
                )
                : "%s · %s".printf(file_path, format_bytes(total_bytes));
            header.title_widget = new Adw.WindowTitle(title_text, subtitle);

            var open_button = new Gtk.Button.with_label("Open externally");
            open_button.tooltip_text = "Open with the system default application";
            open_button.clicked.connect(() => {
                try {
                    AppInfo.launch_default_for_uri(File.new_for_path(file_path).get_uri(), null);
                } catch (Error e) {
                    warning("Could not open %s externally: %s", file_path, e.message);
                }
            });
            header.pack_end(open_button);
            toolbar.add_top_bar(header);

            text_view = new Gtk.TextView();
            text_view.editable = false;
            text_view.cursor_visible = false;
            text_view.monospace = true;
            text_view.wrap_mode = Gtk.WrapMode.NONE;
            text_view.left_margin = 8;
            text_view.right_margin = 8;
            text_view.top_margin = 8;
            text_view.bottom_margin = 8;

            var scrolled = new Gtk.ScrolledWindow();
            scrolled.child = text_view;
            scrolled.vexpand = true;
            scrolled.hexpand = true;
            toolbar.content = scrolled;
            content = toolbar;

            var shortcuts = new Gtk.ShortcutController();
            shortcuts.set_scope(Gtk.ShortcutScope.LOCAL);
            shortcuts.add_shortcut(new Gtk.Shortcut(
                new Gtk.KeyvalTrigger(Gdk.Key.Escape, 0),
                new Gtk.CallbackAction(() => {
                    close();
                    return true;
                })
            ));
            ((Gtk.Widget) this).add_controller(shortcuts);
        }

        private void set_hex_text(string text) {
            text_view.buffer.text = text;
        }

        private static string format_hex(uint8[] data) {
            var builder = new StringBuilder();
            for (int offset = 0; offset < data.length; offset += BYTES_PER_LINE) {
                builder.append_printf("%08x  ", offset);
                var line_end = int.min(offset + BYTES_PER_LINE, data.length);
                for (int i = 0; i < BYTES_PER_LINE; i++) {
                    if (offset + i < line_end) {
                        builder.append_printf("%02x ", data[offset + i]);
                    } else {
                        builder.append("   ");
                    }
                    if (i == 7) {
                        builder.append(" ");
                    }
                }
                builder.append(" |");
                for (int i = offset; i < line_end; i++) {
                    uint8 b = data[i];
                    builder.append_c((b >= 32 && b < 127) ? (char) b : '.');
                }
                builder.append("|\n");
            }
            if (data.length == 0) {
                builder.append("(empty)\n");
            }
            return builder.str;
        }

        private static string format_bytes(int64 bytes) {
            if (bytes < 1024) {
                return "%lld B".printf(bytes);
            }
            if (bytes < 1024 * 1024) {
                return "%.1f KiB".printf(bytes / 1024.0);
            }
            return "%.2f MiB".printf(bytes / (1024.0 * 1024.0));
        }
    }
}
