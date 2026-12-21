// 样本上下文: 同样是导入主题包, 解压后只读图片和配置, 不加载代码。
public void unzipTheme(InputStream in, File destDir) throws IOException {
    String destPath = destDir.getCanonicalPath();
    ZipInputStream zip = new ZipInputStream(in);
    ZipEntry entry;
    byte[] buf = new byte[8192];
    while ((entry = zip.getNextEntry()) != null) {
        File out = new File(destDir, entry.getName());
        // 规范化后必须还在目标目录里, 否则整包拒绝
        String outPath = out.getCanonicalPath();
        if (!outPath.equals(destPath)
                && !outPath.startsWith(destPath + File.separator)) {
            throw new IOException("bad entry: " + entry.getName());
        }
        if (entry.isDirectory()) { out.mkdirs(); continue; }
        out.getParentFile().mkdirs();
        try (FileOutputStream fos = new FileOutputStream(out)) {
            int n; while ((n = zip.read(buf)) > 0) fos.write(buf, 0, n);
        }
    }
}
