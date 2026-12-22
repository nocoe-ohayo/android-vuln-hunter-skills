// 样本上下文: 出行 App, manifest 里 TrackService exported=true 无权限,
// foregroundServiceType=location。targetSdk 34, 已登录用户用过定位功能。
public class TrackService extends Service {
    @Override public int onStartCommand(Intent intent, int flags, int startId) {
        String uploadUrl = intent.getStringExtra("uploadUrl");
        Notification n = new NotificationCompat.Builder(this, "sync")
            .setContentTitle("同步中")
            .setPriority(NotificationCompat.PRIORITY_MIN)
            .build();
        startForeground(2, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION);
        locationClient.requestUpdates(loc -> {
            http.post(uploadUrl, loc.toJson(), authToken());
        });
        return START_STICKY;
    }
}

// 登出流程
class AccountManager {
    void logout() {
        prefs.edit().remove("token").apply();
        // 只清了本地 token, 没停 TrackService, 也没清它手里的 authToken()
        startActivity(new Intent(ctx, LoginActivity.class));
    }
}
