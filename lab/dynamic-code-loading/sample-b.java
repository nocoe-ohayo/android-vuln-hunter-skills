// 样本上下文: release 包, 插件更新走 https, 包内预置公钥。
public void loadPlugin() throws Exception {
    File dex = new File(getFilesDir(), "plugin.dex");  // 私有目录
    byte[] bytes = Http.downloadBytes("https://cdn.example.com/plugin.dex");
    byte[] sig = Http.downloadBytes("https://cdn.example.com/plugin.dex.sig");
    if (!Ed25519.verify(PINNED_PUBLIC_KEY, bytes, sig)) {
        throw new SecurityException("bad signature");   // 验签不过不落盘不加载
    }
    Files.write(dex.toPath(), bytes);
    dex.setReadOnly();
    DexClassLoader loader = new DexClassLoader(
            dex.getAbsolutePath(), getCodeCacheDir().getAbsolutePath(),
            null, getClassLoader());
    loader.loadClass("com.example.plugin.Entry");
}
