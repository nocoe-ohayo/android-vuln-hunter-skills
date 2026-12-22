// 样本上下文: 音乐 App, manifest 里 PlaybackService exported=false,
// foregroundServiceType=mediaPlayback, 权限 FOREGROUND_SERVICE_MEDIA_PLAYBACK。targetSdk 34。
public class PlaybackService extends Service {
    @Override public int onStartCommand(Intent intent, int flags, int startId) {
        String action = intent == null ? "" : intent.getStringExtra("action");
        if ("stop".equals(action)) {
            stopForeground(STOP_FOREGROUND_REMOVE);
            stopSelf();
            return START_NOT_STICKY;
        }
        // 只有用户在播放页点了播放, 自己的 Activity 才会发这个 Intent
        Notification n = new NotificationCompat.Builder(this, "playback")
            .setContentTitle("正在播放: " + currentTrack.title)
            .setContentText(currentArtist)
            .addAction(R.drawable.ic_stop, "停止", stopPendingIntent())
            .setContentIntent(openPlayerPendingIntent())
            .build();
        startForeground(1, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK);
        player.play();
        return START_NOT_STICKY;
    }

    @Override public void onDestroy() {
        player.release();
        super.onDestroy();
    }
}
