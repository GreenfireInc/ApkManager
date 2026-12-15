using ApkManager.Core;

namespace ApkManager.Windows {
    // Read-only GtkSourceView for decoded (or plain-text) APK entries: XML, smali, YAML.
    public class SourceViewWindow : Adw.Window {
        private GtkSource.View source_view;
        private GtkSource.Buffer source_buffer;
        private string file_path;

        public SourceViewWindow(Gtk.Window parent, string file_path, string title_text) {
            Object(
                transient_for: parent,
                modal: false,
                title: title_text,
                default_width: 780,
                default_height: 560
            );
            this.file_path = file_path;
            build_ui(title_text);
            load_file();
        }

        public static void present_file(Gtk.Window parent, string file_path, string? title_override = null) throws Error {
            if (!FileUtils.test(file_path, FileTest.IS_REGULAR)) {
                throw new IOError.NOT_FOUND("File not found: %s".printf(file_path));
            }
            var info = File.new_for_path(file_path).query_info(
                FileAttribute.STANDARD_SIZE,
                FileQueryInfoFlags.NONE
            );
            if (info.get_size() > MAX_PREVIEW_BYTES) {
                throw new IOError.FAILED(
                    "File is too large for the in-app viewer (limit %s)".printf(
                        "%.0f MiB".printf(MAX_PREVIEW_BYTES / (1024.0 * 1024.0))
                    )
                );
            }

            var title = title_override ?? Path.get_basename(file_path);
            var win = new SourceViewWindow(parent, file_path, title);
            win.present();
        }

        private void build_ui(string title_text) {
            var toolbar = new Adw.ToolbarView();
            var header = new Adw.HeaderBar();
            header.title_widget = new Adw.WindowTitle(title_text, file_path);
            toolbar.add_top_bar(header);

            source_buffer = new GtkSource.Buffer(null);
            source_buffer.language = language_for_path(file_path);

            var scheme_manager = GtkSource.StyleSchemeManager.get_default();
            var scheme = scheme_manager.get_scheme("Adwaita-dark")
                ?? scheme_manager.get_scheme("Adwaita")
                ?? scheme_manager.get_scheme("classic");
            if (scheme != null) {
                source_buffer.style_scheme = scheme;
            }

            source_view = new GtkSource.View.with_buffer(source_buffer);
            source_view.editable = false;
            source_view.cursor_visible = false;
            source_view.monospace = true;
            source_view.show_line_numbers = true;
            source_view.highlight_current_line = true;
            source_view.tab_width = 4;
            source_view.wrap_mode = Gtk.WrapMode.NONE;
            source_view.left_margin = 8;
            source_view.right_margin = 8;
            source_view.top_margin = 8;
            source_view.bottom_margin = 8;

            var scrolled = new Gtk.ScrolledWindow();
            scrolled.child = source_view;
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

        private void load_file() {
            try {
                string contents;
                FileUtils.get_contents(file_path, out contents);
                source_buffer.begin_irreversible_action();
                source_buffer.text = contents;
                source_buffer.end_irreversible_action();
                Gtk.TextIter start;
                source_buffer.get_start_iter(out start);
                source_buffer.place_cursor(start);
            } catch (Error e) {
                source_buffer.text = "Could not load file:\n%s".printf(e.message);
            }
        }

        private static GtkSource.Language? language_for_path(string path) {
            var lower = Path.get_basename(path).casefold();
            var manager = GtkSource.LanguageManager.get_default();
            if (lower.has_suffix(".xml") || lower == "androidmanifest.xml") {
                return manager.get_language("xml");
            }
            if (lower.has_suffix(".yml") || lower.has_suffix(".yaml")) {
                return manager.get_language("yaml");
            }
            if (lower.has_suffix(".smali")) {
                // No stock smali lang; Java highlighting is a readable stand-in for opcodes/types.
                return manager.get_language("java") ?? manager.get_language("def");
            }
            if (lower.has_suffix(".json")) {
                return manager.get_language("json");
            }
            if (lower.has_suffix(".txt") || lower.has_suffix(".properties") || lower.has_suffix(".mf")) {
                return manager.get_language("def");
            }
            return manager.guess_language(path, null);
        }
    }
}
