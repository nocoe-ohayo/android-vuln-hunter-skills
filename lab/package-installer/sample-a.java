// 样本上下文: 企业应用商店, targetSdk 34。更新包 HTTPS 下载
// 到私有目录。
public class Updater {
    boolean verify(File apk, String expectPkg) {
        PackageInfo pi = pm.getPackageArchiveInfo(apk.getPath(),
                PackageManager.GET_SIGNING_CERTIFICATES);
        if (!expectPkg.equals(pi.packageName)) return false;
        // 签名证书指纹必须等于发布者白名单, 版本只升不降
        return certFingerprint(pi).equals(RELEASE_CERT_SHA256)
            && pi.getLongVersionCode() > installedVersion(expectPkg);
    }
}
// 校验过才开 PackageInstaller session; 入口不导出。
