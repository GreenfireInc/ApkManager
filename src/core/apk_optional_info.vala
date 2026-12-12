namespace ApkManager.Core {
    // Optional Properties fields from the research note:
    // description, author, website, build language — only when evidence exists in the APK.
    public class ApkOptionalInfo : Object {
        public string description { get; set; default = ""; }
        public string author { get; set; default = ""; }
        public string website { get; set; default = ""; }
        public string build_language { get; set; default = ""; }

        public static ApkOptionalInfo collect(string? apk_path, string decode_dir) {
            var info = new ApkOptionalInfo();
            info.load_from_strings(decode_dir);
            info.load_from_manifest(decode_dir);
            if (apk_path != null && apk_path != "") {
                info.detect_build_language(apk_path);
            }
            return info;
        }

        private void load_from_strings(string decode_dir) {
            string[] candidates = {
                Path.build_filename(decode_dir, "res", "values", "strings.xml"),
                Path.build_filename(decode_dir, "res", "values-en", "strings.xml"),
                Path.build_filename(decode_dir, "res", "values-en-rUS", "strings.xml")
            };
            foreach (var path in candidates) {
                if (!FileUtils.test(path, FileTest.IS_REGULAR)) {
                    continue;
                }
                try {
                    parse_strings_file(path);
                } catch (Error e) {
                    warning("Could not parse %s: %s", path, e.message);
                }
            }
        }

        private void parse_strings_file(string path) throws Error {
            string contents;
            FileUtils.get_contents(path, out contents);
            // Match <string name="key">value</string> (simple, non-translatable forms).
            try {
                var regex = new Regex(
                    "<string\\s+name=\"([^\"]+)\"[^>]*>([^<]*)</string>",
                    RegexCompileFlags.CASELESS | RegexCompileFlags.DOTALL
                );
                MatchInfo match;
                if (regex.match(contents, 0, out match)) {
                    do {
                        var key = (match.fetch(1) ?? "").strip().casefold();
                        var value = unescape_xml((match.fetch(2) ?? "").strip());
                        if (value == "") {
                            continue;
                        }
                        assign_string_key(key, value);
                    } while (match.next());
                }
            } catch (RegexError e) {
                throw new IOError.FAILED(e.message);
            }
        }

        private void assign_string_key(string key, string value) {
            if (description == "" && is_description_key(key)) {
                description = value;
                return;
            }
            if (author == "" && is_author_key(key)) {
                author = value;
                return;
            }
            if (website == "" && is_website_key(key) && looks_like_url(value)) {
                website = value;
            }
        }

        private void load_from_manifest(string decode_dir) {
            var manifest = Path.build_filename(decode_dir, "AndroidManifest.xml");
            if (!FileUtils.test(manifest, FileTest.IS_REGULAR)) {
                return;
            }
            try {
                string contents;
                FileUtils.get_contents(manifest, out contents);
                MarkupParser parser = { start_element: on_manifest_element };
                var context = new MarkupParseContext(parser, 0, this, null);
                context.parse(contents, -1);
                context.end_parse();
            } catch (Error e) {
                warning("Could not scan manifest for optional info: %s", e.message);
            }
        }

        private void on_manifest_element(
            MarkupParseContext context,
            string element_name,
            string[] attr_names,
            string[] attr_values
        ) throws MarkupError {
            if (element_name == "meta-data") {
                var name = attr(attr_names, attr_values, "name") ?? "";
                var value = attr(attr_names, attr_values, "value") ?? "";
                if (value == "" || value.has_prefix("@")) {
                    return;
                }
                var key = name.casefold();
                if (author == "" && (key.contains("author") || key.contains("developer")
                    || key.contains("publisher") || key.contains("company"))) {
                    author = value;
                }
                if (website == "" && (key.contains("website") || key.contains("homepage")
                    || key.contains("home_page") || key.has_suffix(".url"))
                    && looks_like_url(value)) {
                    website = value;
                }
                return;
            }

            if (element_name == "data" && website == "") {
                var host = attr(attr_names, attr_values, "host");
                var scheme = attr(attr_names, attr_values, "scheme") ?? "";
                if (host != null && host != "" && !host.has_prefix("@")) {
                    if (scheme == "https" || scheme == "http" || scheme == "") {
                        website = (scheme == "http" ? "http://" : "https://") + host;
                    }
                }
            }
        }

        private void detect_build_language(string apk_path) {
            bool flutter = false;
            bool kotlin = false;
            bool react_native = false;
            bool cordova = false;

            try {
                var entries = ApkArchive.list_entries(apk_path);
                foreach (var entry in entries) {
                    var path = entry.path.casefold();
                    var leaf = Path.get_basename(path);

                    if (leaf == "libflutter.so" || leaf == "libapp.so"
                        || path.contains("/flutter_assets/") || path.has_prefix("assets/flutter_assets/")) {
                        flutter = true;
                    }
                    if (leaf.has_suffix(".kotlin_module")
                        || path.has_prefix("kotlin/")
                        || (path.has_prefix("meta-inf/") && (leaf.contains("kotlin") && leaf.has_suffix(".version")))) {
                        kotlin = true;
                    }
                    if (leaf.has_prefix("libreactnative") || leaf == "libhermes.so" || leaf == "libjsc.so"
                        || leaf == "index.android.bundle") {
                        react_native = true;
                    }
                    if (leaf == "cordova.js" || path.has_prefix("assets/www/")
                        || path.contains("/cordova")) {
                        cordova = true;
                    }
                }
            } catch (Error e) {
                warning("Could not scan APK for build language: %s", e.message);
                return;
            }

            if (flutter) {
                build_language = "Flutter / Dart";
            } else if (react_native) {
                build_language = "React Native";
            } else if (cordova) {
                build_language = "Cordova / WebView";
            } else if (kotlin) {
                build_language = "Kotlin";
            } else {
                // Residual DEX-based Android app (sources may be Java and/or stripped Kotlin).
                build_language = "Java / DEX";
            }
        }

        private static bool is_description_key(string key) {
            return key == "description"
                || key == "app_description"
                || key == "app_desc"
                || key == "short_description"
                || key == "about_text"
                || key == "about";
        }

        private static bool is_author_key(string key) {
            return key == "author"
                || key == "author_name"
                || key == "developer"
                || key == "developer_name"
                || key == "publisher"
                || key == "company"
                || key == "company_name";
        }

        private static bool is_website_key(string key) {
            return key == "website"
                || key == "homepage"
                || key == "home_page"
                || key == "developer_website"
                || key == "author_website"
                || key == "official_website"
                || key == "web_site";
        }

        private static bool looks_like_url(string value) {
            var v = value.casefold();
            return v.has_prefix("http://") || v.has_prefix("https://") || v.has_prefix("www.");
        }

        private static string unescape_xml(string raw) {
            return raw
                .replace("&lt;", "<")
                .replace("&gt;", ">")
                .replace("&amp;", "&")
                .replace("&quot;", "\"")
                .replace("&apos;", "'")
                .replace("\\n", " ")
                .strip();
        }

        private static string? attr(string[] names, string[] values, string key) {
            var suffix = ":" + key;
            for (int i = 0; names[i] != null; i++) {
                if (names[i] == key || names[i].has_suffix(suffix)) {
                    return values[i];
                }
            }
            return null;
        }
    }
}
