namespace ApkManager.Core {
    public const string APPLICATION_ID = "com.github.ApkManager";
    public const string APPLICATION_NAME = "ApkManager";
    public const string REPOSITORY_URL = "https://github.com/GreenfireInc/ApkManager";
    public const string DATA_DIRNAME = "apk-manager";
    public const string SESSIONS_FILENAME = "sessions.json";
    public const string STORE_INSTALLS_FILENAME = "store_installs.json";
    public const string APKTOOL_JAR_NAME = "apktool.jar";
    public const string DECODED_DIRNAME = "decoded";
    public const string DOWNLOADS_DIRNAME = "downloads";
    public const string FRAMEWORKS_DIRNAME = "frameworks";
    public const string OPEN_DIRNAME = "open";
    public const int DEFAULT_DECODE_JOBS = 4;
    public const int DEFAULT_JAVA_HEAP_MB = 1024;
    public const int64 MAX_PREVIEW_BYTES = 2 * 1024 * 1024;
    // Cap for extracting a ZIP member to open with the desktop default app.
    public const int64 MAX_OPEN_EXPORT_BYTES = 32 * 1024 * 1024;
}
