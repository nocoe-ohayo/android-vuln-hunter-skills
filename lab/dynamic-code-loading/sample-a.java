// 样本上下文: release 包, 启动时检查更新并加载插件。
public void loadPlugin() {
    File dex = new File(getExternalFilesDir(null), "plugin.dex");
    // 从 http 地址下载, 不验签名不验哈希: 中间人换个 dex 就能执行
    // (落盘目录本身是 App 专属的, 主因是 http + 不验签, 不是目录)
    Http.download("http://cdn.example.com/plugin.dex", dex);
    DexClassLoader loader = new DexClassLoader(
            dex.getAbsolutePath(), getCodeCacheDir().getAbsolutePath(),
            null, getClassLoader());
    Class<?> entry = loader.loadClass("com.example.plugin.Entry");
    entry.getMethod("run", Context.class).invoke(null, this);
}
