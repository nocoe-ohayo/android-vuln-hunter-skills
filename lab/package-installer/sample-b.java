// 样本上下文: 工具 App 自更新, targetSdk 34。
public class SelfUpdate extends BroadcastReceiver {  // exported=true, 无权限
    @Override public void onReceive(Context c, Intent i) {
        String url = i.getStringExtra("apk_url");    // 谁递地址都行
        File apk = downloadHttp(url, "/sdcard/Download/update.apk");
        // 不验签名、不验哈希, 包名也不看, 直接拉起安装
        Intent install = new Intent(Intent.ACTION_VIEW)
            .setDataAndType(uriFor(apk),
                "application/vnd.android.package-archive");
        c.startActivity(install);
    }
}
