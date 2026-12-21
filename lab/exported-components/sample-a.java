// 样本上下文: AndroidManifest 里 SyncService exported=true, 无 permission。
// targetSdk 34, release 包。
public class SyncService extends Service {
    @Override public int onStartCommand(Intent intent, int flags, int startId) {
        // 外部 App 塞进来的 Intent, 直接拿去启动
        Intent next = intent.getParcelableExtra("next_intent");
        if (next != null) {
            next.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(next);   // 能打开本 App 未导出的内部页面
        }
        String url = intent.getStringExtra("download_url");
        if (url != null) Downloader.fetch(url, getFilesDir());
        return START_NOT_STICKY;
    }
}
