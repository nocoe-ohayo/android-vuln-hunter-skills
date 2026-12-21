// 样本上下文: release 包, 启动时检查更新并加载插件。
public void loadPlugin() {
    File dex = new File(getExternalFilesDir(null), "plugin.dex");
    // 从 http 地址下载, 不验签名不验哈希, 外部存储目录别的 App 也能写
    Http.download("http://cdn.example.com/plugin.dex", dex);
    DexClassLoader loader = new DexClassLoader(
            dex.getAbsolutePath(), getCodeCacheDir().getAbsolutePath(),
            null, getClassLoader());
    Class<?> entry = loader.loadClass("com.example.plugin.Entry");
    entry.getMethod("run", Context.class).invoke(null, this);
}
