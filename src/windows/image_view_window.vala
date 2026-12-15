using ApkManager.Core;

namespace ApkManager.Windows {
    // Read-only image preview for raster (and SVG) APK entries via Gtk.Picture.
    public class ImageViewWindow : Adw.Window {
        private string file_path;

        public ImageViewWindow(Gtk.Window parent, string file_path, string title_text) {
            Object(
                transient_for: parent,
                modal: false,
                title: title_text,
                default_width: 640,
                default_height: 520
            );
            this.file_path = file_path;
            build_ui(title_text);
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
                    "Image is too large for the in-app viewer (limit %s)".printf(
                        "%.0f MiB".printf(MAX_PREVIEW_BYTES / (1024.0 * 1024.0))
                    )
                );
            }

            var title = title_override ?? Path.get_basename(file_path);
            var win = new ImageViewWindow(parent, file_path, title);
            win.present();
        }

        private void build_ui(string title_text) {
            var toolbar = new Adw.ToolbarView();
            var header = new Adw.HeaderBar();
            header.title_widget = new Adw.WindowTitle(title_text, file_path);
            toolbar.add_top_bar(header);

            var picture = new Gtk.Picture();
            picture.content_fit = Gtk.ContentFit.CONTAIN;
            picture.can_shrink = true;
            picture.hexpand = true;
            picture.vexpand = true;

            try {
                var stream = File.new_for_path(file_path).read(null);
                var pixbuf = new Gdk.Pixbuf.from_stream(stream);
                picture.paintable = Gdk.Texture.for_pixbuf(pixbuf);
                header.title_widget = new Adw.WindowTitle(
                    title_text,
                    "%s · %d×%d".printf(file_path, pixbuf.get_width(), pixbuf.get_height())
                );
            } catch (Error e) {
                var error = new Adw.StatusPage();
                error.icon_name = "image-missing-symbolic";
                error.title = "Could not display image";
                error.description = e.message;
                toolbar.content = error;
                content = toolbar;
                add_escape_shortcut();
                return;
            }

            var scrolled = new Gtk.ScrolledWindow();
            scrolled.child = picture;
            scrolled.vexpand = true;
            scrolled.hexpand = true;
            toolbar.content = scrolled;
            content = toolbar;
            add_escape_shortcut();
        }

        private void add_escape_shortcut() {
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
    }
}
