namespace ApkManager.Core {
    public class FileManagerIcons : Object {
        private const string MIME_TYPE = "application/vnd.android.package-archive";
        private const string MIME_ICON_NAME = "application-vnd.android.package-archive";
        private const string THUMBNAILER_BASENAME = "com.github.ApkManager.thumbnailer";

        public static int? handle_thumbnail_cli(string[] args) {
            for (int i = 1; i < args.length; i++) {
                if (args[i] != "--generate-thumbnail") {
                    continue;
                }
                if (i + 3 >= args.length) {
                    warning("Thumbnailer usage: --generate-thumbnail INPUT OUTPUT SIZE");
                    return 1;
                }

                var input = args[i + 1];
                var output = args[i + 2];
                int size = 128;
                if (!int.try_parse(args[i + 3], out size) || size <= 0) {
                    warning("Invalid thumbnail size: %s", args[i + 3]);
                    return 1;
                }

                var path = path_from_thumbnail_arg(input);
                if (path == null) {
                    return 1;
                }

                return generate_thumbnail(path, output, size) ? 0 : 1;
            }
            return null;
        }

        public static void sync_from_settings() {
            ensure_user_mime_registration();
            ensure_hicolor_index_theme();
            install_user_mime_icon();
            install_user_thumbnailer();
            run_update_mime_database();
        }

        public static void notify_apk_changed(string apk_path) {
            if (!FileUtils.test(apk_path, FileTest.IS_REGULAR)) {
                return;
            }
            // Touch mtime so file managers regenerate cached thumbnails.
            try {
                var file = File.new_for_path(apk_path);
                var now = new DateTime.now_utc();
                file.set_attribute_uint64(
                    FileAttribute.TIME_MODIFIED,
                    now.to_unix(),
                    FileQueryInfoFlags.NONE,
                    null
                );
            } catch (Error e) {
                warning("Could not refresh APK thumbnail cache hint for %s: %s", apk_path, e.message);
            }
        }

        public static bool generate_thumbnail(string apk_path, string output_path, int size) {
            if (!FileUtils.test(apk_path, FileTest.IS_REGULAR)) {
                warning("Thumbnail input missing: %s", apk_path);
                return false;
            }

            try {
                DirUtils.create_with_parents(Path.get_dirname(output_path), 0755);
            } catch (FileError e) {
                warning("Could not create thumbnail output directory: %s", e.message);
                return false;
            }

            if (AppSettings.get_default().get_file_manager_icon_mode() == FileManagerIconMode.EXTRACT_APK) {
                var icon_ref = ApkDisplayName.application_icon_ref(apk_path);
                if (icon_ref != null) {
                    var icon_bytes = ApkIcon.load(apk_path, icon_ref);
                    if (icon_bytes != null && write_scaled_image(icon_bytes, output_path, size)) {
                        return true;
                    }
                }
            }

            return write_mime_fallback_png(output_path, size);
        }

        private static string? path_from_thumbnail_arg(string arg) {
            if (arg.has_prefix("file://")) {
                try {
                    return File.new_for_uri(arg).get_path();
                } catch (Error e) {
                    warning("Invalid thumbnail URI %s: %s", arg, e.message);
                    return null;
                }
            }
            return arg;
        }

        // Decode PNG/WebP/JPEG bytes from the APK, then scale. from_bytes() needs
        // raw pixel dimensions and must not be used for encoded image files.
        private static bool write_scaled_image(Bytes image_bytes, string output_path, int size) {
            try {
                var stream = new MemoryInputStream.from_bytes(image_bytes);
                var pixbuf = new Gdk.Pixbuf.from_stream(stream, null);
                if (pixbuf == null) {
                    warning("Could not decode APK icon image for %s", output_path);
                    return false;
                }
                Gdk.Pixbuf scaled = pixbuf;
                if (pixbuf.width != size || pixbuf.height != size) {
                    scaled = pixbuf.scale_simple(size, size, Gdk.InterpType.BILINEAR);
                }
                if (scaled == null) {
                    warning("Could not scale APK icon for %s", output_path);
                    return false;
                }
                scaled.save(output_path, "png");
                return FileUtils.test(output_path, FileTest.IS_REGULAR);
            } catch (Error e) {
                warning("Failed to write APK thumbnail %s: %s", output_path, e.message);
                return false;
            }
        }

        private static bool write_mime_fallback_png(string output_path, int size) {
            var logo_path = AppPaths.apk_mime_icon_svg();
            if (!FileUtils.test(logo_path, FileTest.IS_REGULAR)) {
                warning("APK MIME icon SVG missing: %s", logo_path);
                return false;
            }

            try {
                var pixbuf = new Gdk.Pixbuf.from_file_at_scale(logo_path, size, size, true);
                if (pixbuf == null) {
                    return false;
                }
                pixbuf.save(output_path, "png");
                return FileUtils.test(output_path, FileTest.IS_REGULAR);
            } catch (Error e) {
                warning("Failed to write APK MIME thumbnail %s: %s", output_path, e.message);
                return false;
            }
        }

        // XDG shared-mime-info looks under $XDG_DATA_HOME/mime, not under apk-manager/.
        private static void ensure_user_mime_registration() {
            var mime_dir = Path.build_filename(xdg_data_home(), "mime", "packages");
            DirUtils.create_with_parents(mime_dir, 0755);
            var dest = Path.build_filename(mime_dir, "%s.xml".printf(MIME_ICON_NAME));
            var xml = """<?xml version="1.0" encoding="UTF-8"?>
<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
  <mime-type type="%s">
    <comment>Android application package</comment>
    <glob pattern="*.apk"/>
    <sub-class-of type="application/zip"/>
  </mime-type>
</mime-info>
""".printf(MIME_TYPE);

            try {
                if (FileUtils.test(dest, FileTest.IS_REGULAR)) {
                    string existing;
                    FileUtils.get_contents(dest, out existing);
                    if (existing == xml) {
                        return;
                    }
                }
                FileUtils.set_contents(dest, xml);
            } catch (FileError e) {
                warning("Could not write MIME package %s: %s", dest, e.message);
            }
        }

        // Without index.theme, some file managers skip ~/.local/share/icons/hicolor.
        private static void ensure_hicolor_index_theme() {
            var theme_dir = Path.build_filename(xdg_data_home(), "icons", "hicolor");
            DirUtils.create_with_parents(theme_dir, 0755);
            var dest = Path.build_filename(theme_dir, "index.theme");
            if (FileUtils.test(dest, FileTest.IS_REGULAR)) {
                return;
            }

            var system = "/usr/share/icons/hicolor/index.theme";
            if (FileUtils.test(system, FileTest.IS_REGULAR)) {
                copy_if_changed(system, dest);
                return;
            }

            var minimal = """[Icon Theme]
Name=Hicolor
Comment=Fallback icon theme
Hidden=true
Directories=scalable/apps,scalable/mimetypes

[scalable/apps]
Size=48
Type=Scalable
MinSize=1
MaxSize=256
Context=Applications

[scalable/mimetypes]
Size=48
Type=Scalable
MinSize=1
MaxSize=256
Context=MimeTypes
""";
            try {
                FileUtils.set_contents(dest, minimal);
            } catch (FileError e) {
                warning("Could not write hicolor index.theme: %s", e.message);
            }
        }

        private static void install_user_mime_icon() {
            var logo_path = AppPaths.apk_mime_icon_svg();
            if (!FileUtils.test(logo_path, FileTest.IS_REGULAR)) {
                warning("Cannot install MIME icon; missing %s", logo_path);
                return;
            }

            var dest_dir = Path.build_filename(
                xdg_data_home(),
                "icons",
                "hicolor",
                "scalable",
                "mimetypes"
            );
            DirUtils.create_with_parents(dest_dir, 0755);
            var dest = Path.build_filename(dest_dir, "%s.svg".printf(MIME_ICON_NAME));
            copy_if_changed(logo_path, dest);
        }

        private static void install_user_thumbnailer() {
            var bindir = AppPaths.apk_manager_executable();
            if (bindir == "") {
                warning("Cannot install thumbnailer; apk-manager executable not found");
                return;
            }

            // Tumbler only reads $XDG_DATA_HOME/thumbnailers and /usr/share/thumbnailers.
            var dest_dir = Path.build_filename(xdg_data_home(), "thumbnailers");
            DirUtils.create_with_parents(dest_dir, 0755);
            var dest = Path.build_filename(dest_dir, THUMBNAILER_BASENAME);
            var contents = """[Thumbnailer Entry]
TryExec=%s
Exec=%s --generate-thumbnail %%i %%o %%s
MimeType=%s;

""".printf(bindir, bindir, MIME_TYPE);

            try {
                FileUtils.set_contents(dest, contents);
            } catch (FileError e) {
                warning("Could not write thumbnailer entry %s: %s", dest, e.message);
            }
        }

        private static void run_update_mime_database() {
            var mime_dir = Path.build_filename(xdg_data_home(), "mime");
            if (!FileUtils.test(mime_dir, FileTest.IS_DIR)) {
                return;
            }

            try {
                var spawn = new Subprocess.newv(
                    { "update-mime-database", mime_dir },
                    SubprocessFlags.STDERR_SILENCE
                );
                spawn.wait_check(null);
            } catch (Error e) {
                warning(
                    "Could not run update-mime-database on %s: %s",
                    mime_dir,
                    e.message
                );
            }
        }

        private static void copy_if_changed(string source, string dest) {
            try {
                var src = File.new_for_path(source);
                var dst = File.new_for_path(dest);
                if (dst.query_exists()) {
                    uint8[] src_data;
                    uint8[] dst_data;
                    string src_etag;
                    string dst_etag;
                    src.load_contents(null, out src_data, out src_etag);
                    dst.load_contents(null, out dst_data, out dst_etag);
                    if (src_data.length == dst_data.length
                        && Memory.cmp(src_data, dst_data, src_data.length) == 0) {
                        return;
                    }
                }
                src.copy(dst, FileCopyFlags.OVERWRITE, null, null);
            } catch (Error e) {
                warning("Could not copy %s to %s: %s", source, dest, e.message);
            }
        }

        private static string xdg_data_home() {
            return Environment.get_user_data_dir();
        }
    }
}
