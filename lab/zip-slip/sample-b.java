// 样本上下文: 导入功能解压用户从聊天里收到的主题包 theme.zip,
// 解压目录之后会被 DexClassLoader 加载里面的插件 dex。
public void unzipTheme(InputStream in, File destDir) throws IOException {
    ZipInputStream zip = new ZipInputStream(in);
    ZipEntry entry;
    byte[] buf = new byte[8192];
    while ((entry = zip.getNextEntry()) != null) {
        File out = new File(destDir, entry.getName());  // 名字里带 ../ 就出去了
        out.getParentFile().mkdirs();
        try (FileOutputStream fos = new FileOutputStream(out)) {
            int n; while ((n = zip.read(buf)) > 0) fos.write(buf, 0, n);
        }
    }
}
