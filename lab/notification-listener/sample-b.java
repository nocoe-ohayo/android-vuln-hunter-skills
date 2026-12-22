// 样本上下文: 手表伴侣 App, 把通知转发到用户自己的手表。
// 引导页写明"会读取通知标题和正文并发送到你的手表,
// 不上传服务器, 可随时在系统设置关闭"。targetSdk 34。
public class WatchRelayService extends NotificationListenerService {

    @Override
    public void onNotificationPosted(StatusBarNotification sbn) {
        if (!watchConnected()) return;
        if (sbn.getPackageName().equals(getPackageName())) return;
        Bundle extras = sbn.getNotification().extras;
        String title = extras.getString(Notification.EXTRA_TITLE);
        CharSequence text = extras.getCharSequence(Notification.EXTRA_TEXT);
        // 只经蓝牙发到已配对的手表, 不落盘、不上报、不划通知
        watchLink.send(sbn.getPackageName(), title, String.valueOf(text));
    }

    @Override
    public void onNotificationRemoved(StatusBarNotification sbn) {
        watchLink.dismiss(sbn.getKey());
    }
}
