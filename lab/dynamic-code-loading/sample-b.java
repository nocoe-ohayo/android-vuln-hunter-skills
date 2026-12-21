// 样本上下文: release 包, 插件更新走 https, 包内预置公钥。
public void loadPlugin() throws Exception {
    File dex = new File(getFilesDir(), "plugin.dex");  // 私有目录
    byte[] bytes = Http.downloadBytes("https://cdn.example.com/plugin.dex");
    byte[] sig = Http.downloadBytes("https://cdn.example.com/plugin.dex.sig");
    if (!Ed25519.verify(PINNED_PUBLIC_KEY, bytes, sig)) {
        throw new SecurityException("bad signature");   // 验签不过不落盘不加载
    }
    // 签名对了还要防回滚:旧版本也是真签名,服务端/CDN 被换回
    // 带已知漏洞的旧 dex 时,版本号不比已装的新就拒绝。
    if (PluginMeta.versionOf(bytes) <= PluginMeta.installedVersion()) {
        throw new SecurityException("rollback");
    }
    Files.write(dex.toPath(), bytes);
    dex.setReadOnly();
    DexClassLoader loader = new DexClassLoader(
            dex.getAbsolutePath(), getCodeCacheDir().getAbsolutePath(),
            null, getClassLoader());
    loader.loadClass("com.example.plugin.Entry");
}
