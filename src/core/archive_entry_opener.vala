namespace ApkManager.Core {
    // Extract (or reuse a decoded file) and open with the desktop's default app for that MIME type.
    public class ArchiveEntryOpener : Object {
        public static bool is_source_view_candidate(string entry_path) {
            var lower = Path.get_basename(entry_path).casefold();
            return lower.has_suffix(".xml")
                || lower.has_suffix(".smali")
                || lower.has_suffix(".yml")
                || lower.has_suffix(".yaml");
        }

        public static bool is_image_candidate(string entry_path) {
            return ApkArchive.entry_type_label(entry_path, false) == "image";
        }

        // Binary / opaque types shown in the bounded hex viewer (not images or source text).
        public static bool is_hex_view_candidate(string entry_path) {
            var kind = ApkArchive.entry_type_label(entry_path, false);
            switch (kind) {
                case "dex":
                case "native":
                case "resource":
                case "binary":
                case "font":
                case "archive":
                case "signature":
                case "asset":
                    return true;
                default:
                    return false;
            }
        }

        // Prefer a decoded on-disk twin; otherwise extract the ZIP member to the open cache.
        public static string materialize_entry(
            string apk_path,
            string entry_path,
            string? decoded_cache_dir
        ) throws Error {
            validate_entry_path(entry_path);
            string? on_disk = resolve_decoded_file(decoded_cache_dir, entry_path);
            if (on_disk != null) {
                return on_disk;
            }
            return export_raw_entry(apk_path, entry_path);
        }

        public static string? resolve_decoded_file(string? decoded_cache_dir, string entry_path) {
            if (decoded_cache_dir == null || decoded_cache_dir.strip() == "") {
                return null;
            }
            if (!FileUtils.test(decoded_cache_dir, FileTest.IS_DIR)) {
                return null;
            }

            var candidate = Path.build_filename(decoded_cache_dir, entry_path);
            if (FileUtils.test(candidate, FileTest.IS_REGULAR)) {
                return candidate;
            }

            // Apktool keeps some raw members under original/.
            var original = Path.build_filename(decoded_cache_dir, "original", entry_path);
            if (FileUtils.test(original, FileTest.IS_REGULAR)) {
                return original;
            }

            // Decoded project root files that are not ZIP members (e.g. apktool.yml).
            var leaf = Path.get_basename(entry_path);
            if (leaf != entry_path) {
                return null;
            }
            var root_file = Path.build_filename(decoded_cache_dir, leaf);
            if (FileUtils.test(root_file, FileTest.IS_REGULAR)) {
                return root_file;
            }

            return null;
        }

        // True when the file looks like UTF-8 text (not binary AXML / dex).
        public static bool looks_like_text_file(string path) {
            try {
                var file = File.new_for_path(path);
                var stream = file.read(null);
                uint8[] buf = new uint8[4096];
                ssize_t n = stream.read(buf);
                stream.close(null);
                if (n <= 0) {
                    return false;
                }
                for (ssize_t i = 0; i < n; i++) {
                    if (buf[i] == 0) {
                        return false;
                    }
                }
                // Android binary XML magic: 0x0008 0x0003 (little-endian) often starts AXML.
                if (n >= 4 && buf[0] == 0x03 && buf[1] == 0x00 && buf[2] == 0x08 && buf[3] == 0x00) {
                    return false;
                }
                return true;
            } catch (Error e) {
                return false;
            }
        }

        public static void open_with_default_app(
            string apk_path,
            string entry_path,
            string? decoded_cache_dir
        ) throws Error {
            var on_disk = materialize_entry(apk_path, entry_path, decoded_cache_dir);
            var file = File.new_for_path(on_disk);
            if (!AppInfo.launch_default_for_uri(file.get_uri(), null)) {
                throw new IOError.FAILED(
                    "No default application is assigned for \"%s\"".printf(Path.get_basename(entry_path))
                );
            }
        }

        private static void validate_entry_path(string entry_path) throws Error {
            if (entry_path == null || entry_path.strip() == "") {
                throw new IOError.INVALID_ARGUMENT("No archive entry selected");
            }
            if (!ApkArchive.is_safe_archive_path(entry_path)) {
                throw new IOError.INVALID_ARGUMENT("Unsafe archive path");
            }
            if (entry_path.has_suffix("/")) {
                throw new IOError.IS_DIRECTORY("\"%s\" is a directory".printf(entry_path));
            }
            if (ApkArchive.entry_type_label(entry_path, false) == "directory") {
                throw new IOError.IS_DIRECTORY("\"%s\" is a directory".printf(entry_path));
            }
        }

        private static string export_raw_entry(string apk_path, string entry_path) throws Error {
            var bytes = ApkArchive.read_entry(apk_path, entry_path);
            if (bytes == null) {
                throw new IOError.FAILED(
                    "Could not read \"%s\" from the APK (missing, empty, or larger than 64 MiB)".printf(entry_path)
                );
            }
            if (bytes.get_size() > MAX_OPEN_EXPORT_BYTES) {
                throw new IOError.FAILED(
                    "\"%s\" is too large to open here (limit %s)".printf(
                        entry_path,
                        format_mib(MAX_OPEN_EXPORT_BYTES)
                    )
                );
            }

            var base_name = sanitize_basename(Path.get_basename(entry_path));
            if (base_name == "") {
                base_name = "entry.bin";
            }

            var unique = "%ld-%u-%s".printf(
                (long) new DateTime.now_utc().to_unix(),
                Random.next_int(),
                base_name
            );
            var out_path = Path.build_filename(AppPaths.open_exports_dir, unique);

            var out_file = File.new_for_path(out_path);
            var stream = out_file.replace(null, false, FileCreateFlags.PRIVATE);
            size_t written;
            stream.write_all(bytes.get_data(), out written, null);
            stream.close(null);

            return out_path;
        }

        private static string sanitize_basename(string name) {
            var builder = new StringBuilder();
            unichar c;
            int i = 0;
            while (name.get_next_char(ref i, out c)) {
                if (c == '/' || c == '\\' || c == '\0') {
                    continue;
                }
                if (c < 32) {
                    continue;
                }
                builder.append_unichar(c);
            }
            var result = builder.str;
            if (result == "." || result == "..") {
                return "entry.bin";
            }
            return result;
        }

        private static string format_mib(int64 bytes) {
            return "%.0f MiB".printf(bytes / (1024.0 * 1024.0));
        }
    }
}
