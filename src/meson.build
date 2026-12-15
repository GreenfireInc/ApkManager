app_sources = files(
  'main.vala',
  'application.vala',
  'windows/main_window.vala',
  'windows/open_window.vala',
  'windows/verify_apk_window.vala',
  'windows/install_confirm_dialog.vala',
  'windows/remove_session_confirm_dialog.vala',
  'windows/preferences_window.vala',
  'windows/keyboard_shortcuts_window.vala',
  'windows/about_window.vala',
  'windows/donations_dialog.vala',
  'windows/clear_store_confirm_dialog.vala',
  'windows/extract_apk_icons_info_dialog.vala',
  'windows/runtime_install_dialog.vala',
  'windows/get_apks_window.vala',
  'windows/get_apk_confirm_dialog.vala',
  'windows/manifest_popup.vala',
  'windows/source_view_window.vala',
  'windows/image_view_window.vala',
  'windows/hex_view_window.vala'
)

executable('apk-manager',
  core_sources + app_sources + apk_resources,
  dependencies: [
    adw_dep,
    gtk_dep,
    gio_dep,
    glib_dep,
    json_glib_dep,
    gee_dep,
    archive_dep,
    cairo_dep,
    gtksourceview_dep
  ],
  install: true
)
