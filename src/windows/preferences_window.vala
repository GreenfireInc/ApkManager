using ApkManager.Core;

namespace ApkManager.Windows {
    public class PreferencesWindow : Adw.PreferencesWindow {
        private const int RUNTIME_ICON_PX = 20;

        private AppSettings settings;
        private Adw.EntryRow install_path_row;
        private Adw.SwitchRow remove_original_row;
        private Adw.ComboRow file_manager_icon_row;
        private Adw.ComboRow runtime_engine_row;
        private Adw.ComboRow preferred_repository_row;
        private Adw.SwitchRow update_checks_row;
        private bool loading;

        public PreferencesWindow(Gtk.Window parent) {
            Object(
                transient_for: parent,
                modal: true,
                title: "Preferences",
                default_width: 560,
                default_height: 520,
                destroy_with_parent: true
            );
            settings = AppSettings.get_default();
            build_ui();
            load_from_settings();
        }

        private void build_ui() {
            var page = new Adw.PreferencesPage();
            page.title = "General";
            page.icon_name = "preferences-system-symbolic";

            var install_group = new Adw.PreferencesGroup();
            install_group.title = "Installation";
            install_group.description = "Where APK packages are installed on your system.";

            install_path_row = new Adw.EntryRow();
            install_path_row.title = "Install path";
            install_path_row.changed.connect(on_install_path_changed);

            var browse_button = new Gtk.Button.from_icon_name("folder-open-symbolic");
            browse_button.tooltip_text = "Choose folder";
            browse_button.add_css_class("flat");
            browse_button.clicked.connect(on_browse_install_path);
            install_path_row.add_suffix(browse_button);
            install_group.add(install_path_row);

            remove_original_row = new Adw.SwitchRow();
            remove_original_row.title = "Remove original after install";
            remove_original_row.subtitle = "Move the APK into the install folder instead of leaving a copy";
            remove_original_row.notify["active"].connect(on_remove_original_changed);
            install_group.add(remove_original_row);

            file_manager_icon_row = new Adw.ComboRow();
            file_manager_icon_row.title = "File manager icons";
            file_manager_icon_row.subtitle = "Use ApkManager's APK package icon or extract each app's icon from its APK";
            file_manager_icon_row.model = new Gtk.StringList(new string[] {
                "APK package icon",
                "Extract from APK"
            });
            file_manager_icon_row.notify["selected"].connect(on_file_manager_icon_changed);
            install_group.add(file_manager_icon_row);
            page.add(install_group);

            var runtime_group = new Adw.PreferencesGroup();
            runtime_group.title = "Runtime";
            runtime_group.description = "Android container used to run installed apps.";

            runtime_engine_row = new Adw.ComboRow();
            runtime_engine_row.title = "Runtime engine";
            // Alphabetical. Order must match the RuntimeEngine enum values.
            runtime_engine_row.model = new Gtk.StringList(new string[] {
                "Android Translation Layer",
                "DroidSim",
                "Lepton",
                "Waydroid"
            });
            runtime_engine_row.factory = build_runtime_engine_factory();
            runtime_engine_row.notify["selected"].connect(on_runtime_engine_changed);

            var runtime_help_button = new Gtk.Button.from_icon_name("help-about-symbolic");
            runtime_help_button.tooltip_text = "How to install each runtime";
            runtime_help_button.valign = Gtk.Align.CENTER;
            runtime_help_button.add_css_class("flat");
            runtime_help_button.clicked.connect(() => {
                var dialog = new RuntimeInstallDialog((RuntimeEngine) runtime_engine_row.selected);
                dialog.closed.connect(() => {
                    runtime_engine_row.factory = build_runtime_engine_factory();
                });
                dialog.present(this);
            });
            runtime_engine_row.add_prefix(runtime_help_button);
            runtime_group.add(runtime_engine_row);
            page.add(runtime_group);

            var store_group = new Adw.PreferencesGroup();
            store_group.title = "Stores";
            store_group.description = "Default source when searching for APKs.";

            preferred_repository_row = new Adw.ComboRow();
            preferred_repository_row.title = "Preferred repository";
            preferred_repository_row.model = new Gtk.StringList(new string[] {
                "F-Droid",
                "Aptoide"
            });
            preferred_repository_row.notify["selected"].connect(on_preferred_repository_changed);
            store_group.add(preferred_repository_row);

            var clear_store_row = new Adw.ActionRow();
            clear_store_row.title = "Clear store";
            clear_store_row.subtitle =
                "Reset settings, forget store installs, and clear the download cache";
            var clear_store_button = new Gtk.Button.with_label("Clear Store");
            clear_store_button.valign = Gtk.Align.CENTER;
            clear_store_button.add_css_class("destructive-action");
            clear_store_button.clicked.connect(on_clear_store_clicked);
            clear_store_row.add_suffix(clear_store_button);
            store_group.add(clear_store_row);
            page.add(store_group);

            var updates_group = new Adw.PreferencesGroup();
            updates_group.title = "Updates";

            update_checks_row = new Adw.SwitchRow();
            update_checks_row.title = "Update checks";
            update_checks_row.subtitle = "Periodically check for ApkManager updates";
            update_checks_row.notify["active"].connect(on_update_checks_changed);
            updates_group.add(update_checks_row);
            page.add(updates_group);

            add(page);
        }

        private void load_from_settings() {
            loading = true;

            install_path_row.text = settings.get_install_path();
            remove_original_row.active = settings.get_remove_original_on_install();

            switch (settings.get_file_manager_icon_mode()) {
            case FileManagerIconMode.EXTRACT_APK:
                file_manager_icon_row.selected = 1;
                break;
            default:
                file_manager_icon_row.selected = 0;
                break;
            }

            runtime_engine_row.selected = (uint) settings.get_runtime_engine();

            switch (settings.get_preferred_repository()) {
            case PreferredRepository.APTOIDE:
                preferred_repository_row.selected = 1;
                break;
            default:
                preferred_repository_row.selected = 0;
                break;
            }

            update_checks_row.active = settings.get_check_for_updates();

            loading = false;
        }

        private void on_install_path_changed() {
            if (loading) {
                return;
            }
            settings.set_install_path(install_path_row.text);
        }

        private void on_remove_original_changed() {
            if (loading) {
                return;
            }
            settings.set_remove_original_on_install(remove_original_row.active);
        }

        private void on_browse_install_path() {
            browse_install_path_async.begin();
        }

        private async void browse_install_path_async() {
            var dialog = new Gtk.FileDialog();
            dialog.title = "Choose install folder";

            var current = settings.get_install_path();
            if (current != "") {
                var folder = File.new_for_path(current);
                if (folder.query_exists()) {
                    dialog.set_initial_folder(folder);
                }
            }

            try {
                var folder = yield dialog.select_folder(this, null);
                var path = folder.get_path();
                if (path == null) {
                    return;
                }
                loading = true;
                install_path_row.text = path;
                settings.set_install_path(path);
                loading = false;
            } catch (Error e) {
                // User cancelled or the folder could not be opened.
            }
        }

        private void on_file_manager_icon_changed() {
            if (loading) {
                return;
            }

            if (file_manager_icon_row.selected == 1) {
                if (settings.get_file_manager_icon_mode() == FileManagerIconMode.EXTRACT_APK) {
                    return;
                }
                show_extract_apk_icons_dialog();
                return;
            }

            settings.set_file_manager_icon_mode(FileManagerIconMode.ANDROID_LOGO);
            FileManagerIcons.sync_from_settings();
        }

        private void show_extract_apk_icons_dialog() {
            var dialog = new ExtractApkIconsInfoDialog();
            dialog.confirmed.connect(() => {
                settings.set_file_manager_icon_mode(FileManagerIconMode.EXTRACT_APK);
                FileManagerIcons.sync_from_settings();
                add_toast(new Adw.Toast("File manager APK icon extraction enabled"));
            });
            dialog.cancelled.connect(() => {
                loading = true;
                file_manager_icon_row.selected = 0;
                loading = false;
            });
            dialog.present(this);
        }

        private void on_runtime_engine_changed() {
            if (loading) {
                return;
            }
            settings.set_runtime_engine((RuntimeEngine) runtime_engine_row.selected);
        }

        private Gtk.ListItemFactory build_runtime_engine_factory() {
            var factory = new Gtk.SignalListItemFactory();
            factory.setup.connect((object) => {
                var list_item = (Gtk.ListItem) object;
                var box = new Gtk.Box(Gtk.Orientation.HORIZONTAL, 8);
                var presence = new Gtk.Label("●");
                presence.valign = Gtk.Align.CENTER;
                presence.add_css_class("title-4");
                box.append(presence);
                var icon = new Gtk.Image();
                icon.pixel_size = RUNTIME_ICON_PX;
                box.append(icon);
                var label = new Gtk.Label(null);
                label.xalign = 0;
                box.append(label);
                list_item.child = box;
            });
            factory.bind.connect((object) => {
                var list_item = (Gtk.ListItem) object;
                var box = (Gtk.Box) list_item.child;
                var presence = (Gtk.Label) box.get_first_child();
                var icon = (Gtk.Image) presence.get_next_sibling();
                var label = (Gtk.Label) icon.get_next_sibling();
                var engine = (RuntimeEngine) runtime_engine_index(list_item.item);
                var installed = runtime_engine_installed(engine);
                label.label = ((Gtk.StringObject) list_item.item).string;
                presence.remove_css_class("success");
                presence.remove_css_class("error");
                presence.add_css_class(installed ? "success" : "error");
                presence.tooltip_text = installed ? "Installed" : "Not installed";
                apply_runtime_engine_icon(icon, engine);
            });
            return factory;
        }

        // The combo's selected-value widget does not get a model position, so match by item.
        private uint runtime_engine_index(Object? item) {
            var model = runtime_engine_row.model;
            for (uint i = 0; i < model.get_n_items(); i++) {
                if (model.get_item(i) == item) {
                    return i;
                }
            }
            return 0;
        }

        // Installed means the program is on the system. See
        // docs/research/20261121.research.apkmanager.android-runtime.detect-installed.grok-4.7.md.
        internal static bool runtime_engine_installed(RuntimeEngine engine) {
            switch (engine) {
            case RuntimeEngine.WAYDROID:
                return program_present("waydroid")
                    || program_present("waydroid-launcher");
            case RuntimeEngine.ANDROID_TRANSLATION_LAYER:
                return program_present("android-translation-layer")
                    || atl_appimage_in_home();
            case RuntimeEngine.DROIDSIM:
                return RuntimeRunner.droidsim_program() != null;
            case RuntimeEngine.LEPTON:
                return lepton_installed();
            default:
                return false;
            }
        }

        private static bool program_present(string name) {
            if (Environment.find_program_in_path(name) != null) {
                return true;
            }
            return FileUtils.test("/usr/bin/%s".printf(name), FileTest.IS_EXECUTABLE)
                || FileUtils.test("/run/host/usr/bin/%s".printf(name), FileTest.IS_EXECUTABLE);
        }

        private static bool atl_appimage_in_home() {
            var home = Environment.get_home_dir();
            string[] dirs = {
                Path.build_filename(home, "Applications"),
                Path.build_filename(home, ".local", "bin"),
                Path.build_filename(home, "Downloads")
            };
            foreach (var dir in dirs) {
                Dir handle;
                try {
                    handle = Dir.open(dir);
                } catch (FileError e) {
                    continue;
                }
                unowned string? name = null;
                while ((name = handle.read_name()) != null) {
                    var folded = name.down();
                    if (folded.contains("android_translation_layer")
                        || folded.contains("android translation layer")) {
                        return true;
                    }
                }
            }
            return false;
        }

        private static bool lepton_installed() {
            var home = Environment.get_home_dir();
            string[] roots = {
                Path.build_filename(home, ".local", "share", "Steam"),
                Path.build_filename(home, ".steam", "steam"),
                Path.build_filename(home, "snap", "steam", "common", ".local", "share", "Steam"),
                Path.build_filename(home, ".snap", "data", "steam", "common", ".local", "share", "Steam"),
                Path.build_filename(home, ".var", "app", "com.valvesoftware.Steam", ".local", "share", "Steam"),
                Path.build_filename(home, ".var", "app", "com.valvesoftware.Steam", "data", "Steam")
            };
            foreach (var root in roots) {
                if (lepton_in_steam_root(root)) {
                    return true;
                }
            }
            if (lepton_in_steam_root("/usr/share/steam/compatibilitytools.d")
                || lepton_in_steam_root("/usr/local/share/steam/compatibilitytools.d")) {
                return true;
            }
            foreach (var root in roots) {
                if (lepton_in_extra_libraries(Path.build_filename(root, "steamapps", "libraryfolders.vdf"))) {
                    return true;
                }
            }
            return false;
        }

        private static bool lepton_in_steam_root(string root) {
            return FileUtils.test(
                    Path.build_filename(root, "steamapps", "appmanifest_3029110.acf"),
                    FileTest.EXISTS
                )
                || FileUtils.test(
                    Path.build_filename(root, "compatibilitytools.d", "lepton-x86_64", "compatibilitytool.vdf"),
                    FileTest.EXISTS
                )
                || FileUtils.test(
                    Path.build_filename(root, "lepton-x86_64", "compatibilitytool.vdf"),
                    FileTest.EXISTS
                );
        }

        private static bool lepton_in_extra_libraries(string vdf_path) {
            string contents;
            try {
                if (!FileUtils.get_contents(vdf_path, out contents)) {
                    return false;
                }
            } catch (FileError e) {
                return false;
            }
            int cursor = 0;
            while (true) {
                var at = contents.index_of("\"path\"", cursor);
                if (at < 0) {
                    return false;
                }
                cursor = at + 6;
                var library = next_quoted(contents, ref cursor);
                if (library != null && lepton_in_steam_root(library)) {
                    return true;
                }
            }
        }

        private static string? next_quoted(string text, ref int cursor) {
            var start = text.index_of_char('"', cursor);
            if (start < 0) {
                return null;
            }
            var end = text.index_of_char('"', start + 1);
            if (end < 0) {
                return null;
            }
            cursor = end + 1;
            return text.substring(start + 1, end - start - 1);
        }

        internal static void apply_runtime_engine_icon(Gtk.Image icon, RuntimeEngine engine) {
            string filename;
            switch (engine) {
            case RuntimeEngine.LEPTON:
                // Dark-on-transparent symbolic mark from runtime.lepton.symbolic.svg so GTK
                // tints it to the theme foreground (visible on light and dark themes).
                icon.paintable = null;
                icon.icon_name = "runtime-lepton-symbolic";
                var display = icon.get_display();
                if (display != null
                    && Gtk.IconTheme.get_for_display(display).has_icon("runtime-lepton-symbolic")) {
                    return;
                }
                if (load_runtime_svg_paintable(
                        icon,
                        "/com/github/ApkManager/icons/scalable/actions/runtime-lepton-symbolic.svg",
                        AppPaths.runtime_icon("runtime.lepton.symbolic.svg"))) {
                    return;
                }
                icon.icon_name = "application-x-executable-symbolic";
                return;
            case RuntimeEngine.ANDROID_TRANSLATION_LAYER:
                filename = "runtime.androidTranslationLayer.svg";
                break;
            case RuntimeEngine.DROIDSIM:
                filename = "runtime.droidsim.svg";
                break;
            default:
                filename = "runtime.waydroid.svg";
                break;
            }

            icon.icon_name = null;
            var resource = AppPaths.runtime_icon_resource(filename);
            if (resource != null
                && load_runtime_svg_paintable(icon, resource, null)) {
                return;
            }

            var path = AppPaths.runtime_icon(filename);
            if (load_runtime_svg_paintable(icon, null, path)) {
                return;
            }
            icon.icon_name = "application-x-executable-symbolic";
        }

        private static bool load_runtime_svg_paintable(Gtk.Image icon, string? resource, string? path) {
            try {
                Bytes? bytes = null;
                if (resource != null) {
                    bytes = GLib.resources_lookup_data(resource, ResourceLookupFlags.NONE);
                } else if (path != null && FileUtils.test(path, FileTest.EXISTS)) {
                    uint8[] data;
                    FileUtils.get_data(path, out data);
                    bytes = new Bytes(data);
                }
                if (bytes == null) {
                    return false;
                }
                var stream = new MemoryInputStream.from_bytes(bytes);
                var pixbuf = new Gdk.Pixbuf.from_stream_at_scale(stream, 64, 64, true);
                icon.paintable = Gdk.Texture.for_pixbuf(pixbuf);
                return true;
            } catch (Error e) {
                warning("Could not load runtime icon: %s", e.message);
                return false;
            }
        }

        private void on_preferred_repository_changed() {
            if (loading) {
                return;
            }
            var repository = preferred_repository_row.selected == 1
                ? PreferredRepository.APTOIDE
                : PreferredRepository.FDROID;
            settings.set_preferred_repository(repository);
        }

        private void on_update_checks_changed() {
            if (loading) {
                return;
            }
            settings.set_check_for_updates(update_checks_row.active);
        }

        private void on_clear_store_clicked() {
            var dialog = new ClearStoreConfirmDialog();
            dialog.confirmed.connect(() => {
                finish_clear_store(false);
            });
            dialog.delete_confirmed.connect(() => {
                finish_clear_store(true);
            });
            dialog.present(this);
        }

        private void finish_clear_store(bool delete_from_disk) {
            var result = StoreClearer.clear(delete_from_disk);
            load_from_settings();
            FileManagerIcons.sync_from_settings();

            string message;
            if (delete_from_disk) {
                if (result.apk_files_failed > 0) {
                    message = "Store cleared. Deleted %d APKs; %d could not be deleted.".printf(
                        result.apk_files_deleted,
                        result.apk_files_failed
                    );
                } else if (result.apk_files_deleted > 0) {
                    message = "Store cleared and %d installed APKs deleted from disk.".printf(
                        result.apk_files_deleted
                    );
                } else {
                    message = "Store cleared. No installed store APK files were found on disk.";
                }
            } else {
                message = "Store data and settings were reset.";
            }
            add_toast(new Adw.Toast(message));
        }
    }
}
