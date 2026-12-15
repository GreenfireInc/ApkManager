using ApkManager.Core;

namespace ApkManager.Windows {
    public class GetApkConfirmDialog : Adw.Dialog {
        public signal void confirmed();

        public GetApkConfirmDialog(
            string app_name,
            string install_path,
            Gdk.Paintable? icon,
            bool browser_download,
            bool replace_existing = false,
            string? existing_install_path = null,
            string? existing_version_label = null,
            string? new_version_label = null,
            bool same_version = false,
            string version_name = "",
            string version_date = "",
            string description = "",
            string website = "",
            string author_website = ""
        ) {
            title = dialog_title(
                app_name,
                browser_download,
                replace_existing,
                same_version
            );
            content_width = 440;
            content_height = -1;
            follows_content_size = true;
            presentation_mode = Adw.DialogPresentationMode.FLOATING;
            build_ui(
                app_name,
                install_path,
                icon,
                browser_download,
                replace_existing,
                existing_install_path,
                existing_version_label,
                new_version_label,
                same_version,
                version_name,
                version_date,
                description,
                website,
                author_website
            );
        }

        private static string dialog_title(
            string app_name,
            bool browser_download,
            bool replace_existing,
            bool same_version
        ) {
            if (browser_download) {
                return "Open %s?".printf(app_name);
            }
            if (replace_existing) {
                return same_version
                    ? "Replace %s?".printf(app_name)
                    : "Update %s?".printf(app_name);
            }
            return "Download %s?".printf(app_name);
        }

        private void build_ui(
            string app_name,
            string install_path,
            Gdk.Paintable? icon,
            bool browser_download,
            bool replace_existing,
            string? existing_install_path,
            string? existing_version_label,
            string? new_version_label,
            bool same_version,
            string version_name,
            string version_date,
            string description,
            string website,
            string author_website
        ) {
            var box = new Gtk.Box(Gtk.Orientation.VERTICAL, 12);
            box.margin_top = 20;
            box.margin_bottom = 20;
            box.margin_start = 18;
            box.margin_end = 18;

            var heading = new Gtk.Label(
                dialog_title(app_name, browser_download, replace_existing, same_version)
            );
            heading.add_css_class("title-2");
            heading.wrap = true;
            heading.justify = Gtk.Justification.CENTER;
            heading.halign = Gtk.Align.CENTER;
            box.append(heading);

            var app_icon = new Gtk.Image();
            app_icon.pixel_size = 72;
            app_icon.halign = Gtk.Align.CENTER;
            if (icon != null) {
                app_icon.set_from_paintable(icon);
            } else {
                app_icon.icon_name = "application-x-android-package";
            }
            app_icon.margin_top = 4;
            app_icon.margin_bottom = 4;
            box.append(app_icon);

            var details = new Gtk.Box(Gtk.Orientation.VERTICAL, 10);
            details.append(detail_block("Version", version_line(version_name, version_date)));
            details.append(detail_block("Description", listed_or_missing(description)));
            details.append(website_block(website, author_website));
            box.append(details);

            if (replace_existing && existing_install_path != null && existing_install_path != "") {
                var notice = new Gtk.Label(build_replace_notice(
                    existing_install_path,
                    existing_version_label,
                    new_version_label,
                    same_version
                ));
                notice.wrap = true;
                notice.max_width_chars = 36;
                notice.width_request = 320;
                notice.justify = Gtk.Justification.CENTER;
                notice.halign = Gtk.Align.CENTER;
                notice.add_css_class("warning");
                box.append(notice);
            }

            var shown_path = display_install_path(install_path);
            var question = new Gtk.Label(
                browser_download
                    ? "Uptodown opens in the browser. Save the APK, then install it to"
                    : replace_existing
                        ? "Confirm to download and overwrite the installed APK at"
                        : "Download this APK and install it to"
            );
            question.wrap = true;
            question.max_width_chars = 36;
            question.width_request = 320;
            question.justify = Gtk.Justification.CENTER;
            question.halign = Gtk.Align.CENTER;
            question.add_css_class("heading");
            box.append(question);

            var path_label = new Gtk.Label(
                browser_download ? "%s.".printf(shown_path) : "%s?".printf(shown_path)
            );
            path_label.wrap = true;
            path_label.max_width_chars = 36;
            path_label.width_request = 320;
            path_label.justify = Gtk.Justification.CENTER;
            path_label.halign = Gtk.Align.CENTER;
            path_label.add_css_class("heading");
            box.append(path_label);

            var actions = new Gtk.Box(Gtk.Orientation.VERTICAL, 8);
            actions.margin_top = 8;

            var confirm_button = new Gtk.Button.with_label(
                confirm_button_label(browser_download, replace_existing, same_version)
            );
            confirm_button.hexpand = true;
            confirm_button.add_css_class("suggested-action");
            confirm_button.clicked.connect(() => {
                confirmed();
                close();
            });
            actions.append(confirm_button);

            var cancel_button = new Gtk.Button.with_label("Cancel");
            cancel_button.hexpand = true;
            cancel_button.clicked.connect(() => {
                close();
            });
            actions.append(cancel_button);
            box.append(actions);

            child = box;
            default_widget = cancel_button;
        }

        private static Gtk.Widget detail_block(string title, string value) {
            var block = new Gtk.Box(Gtk.Orientation.VERTICAL, 2);
            var heading = new Gtk.Label(title);
            heading.xalign = 0;
            heading.add_css_class("caption");
            heading.add_css_class("dim-label");
            var body = new Gtk.Label(value);
            body.xalign = 0;
            body.wrap = true;
            body.wrap_mode = Pango.WrapMode.WORD_CHAR;
            body.max_width_chars = 42;
            body.selectable = true;
            block.append(heading);
            block.append(body);
            return block;
        }

        private static Gtk.Widget website_block(string website, string author_website) {
            var block = new Gtk.Box(Gtk.Orientation.VERTICAL, 8);
            var heading = new Gtk.Label("Website");
            heading.xalign = 0;
            heading.add_css_class("caption");
            heading.add_css_class("dim-label");
            block.append(heading);
            block.append(website_link("Store page", website));
            block.append(website_link("Author", author_website));
            return block;
        }

        private static Gtk.Widget website_link(string caption, string url) {
            var row = new Gtk.Box(Gtk.Orientation.VERTICAL, 2);
            var heading = new Gtk.Label(caption);
            heading.xalign = 0;
            heading.add_css_class("caption");
            var site = url.strip();
            if (site == "") {
                var missing = new Gtk.Label("Not listed by this store");
                missing.xalign = 0;
                missing.wrap = true;
                row.append(heading);
                row.append(missing);
                return row;
            }

            var link = new Gtk.LinkButton.with_label(site, site);
            link.halign = Gtk.Align.START;
            var label = link.child as Gtk.Label;
            if (label != null) {
                label.wrap = true;
                label.wrap_mode = Pango.WrapMode.WORD_CHAR;
                label.max_width_chars = 42;
                label.xalign = 0;
            }
            row.append(heading);
            row.append(link);
            return row;
        }

        private static string version_line(string version_name, string version_date) {
            var version = version_name.strip();
            var date = display_version_date(version_date);
            if (version != "" && date != "") {
                return "%s · %s".printf(version, date);
            }
            if (version != "") {
                return version;
            }
            if (date != "") {
                return date;
            }
            return "Not listed by this store";
        }

        private static string display_version_date(string version_date) {
            var date = version_date.strip();
            if (date.length == 8) {
                bool digits = true;
                for (int i = 0; i < date.length; i++) {
                    if (!date.get_char(i).isdigit()) {
                        digits = false;
                        break;
                    }
                }
                if (digits) {
                    return "%s-%s-%s".printf(date.substring(0, 4), date.substring(4, 2), date.substring(6, 2));
                }
            }
            return date;
        }

        private static string listed_or_missing(string value) {
            var text = value.strip();
            return text != "" ? text : "Not listed by this store";
        }

        private static string confirm_button_label(
            bool browser_download,
            bool replace_existing,
            bool same_version
        ) {
            if (browser_download) {
                return "Open in browser";
            }
            if (replace_existing) {
                return same_version ? "Replace and install" : "Update and install";
            }
            return "Download and install";
        }

        private static string build_replace_notice(
            string existing_install_path,
            string? existing_version_label,
            string? new_version_label,
            bool same_version
        ) {
            var shown_path = display_install_path(existing_install_path);
            if (same_version) {
                return "This version is already installed at %s. Downloading again will replace that copy.".printf(
                    shown_path
                );
            }

            var existing_version = existing_version_label != null && existing_version_label.strip() != ""
                ? existing_version_label.strip()
                : "unknown version";
            var new_version = new_version_label != null && new_version_label.strip() != ""
                ? new_version_label.strip()
                : "the selected version";
            return "Installed copy: %s (v%s). Downloading v%s will replace it.".printf(
                shown_path,
                existing_version,
                new_version
            );
        }

        private static string display_install_path(string path) {
            var home = Environment.get_home_dir();
            if (home != "" && (path == home || path.has_prefix(home + "/"))) {
                return "~" + path.substring(home.length);
            }
            return path;
        }
    }
}
