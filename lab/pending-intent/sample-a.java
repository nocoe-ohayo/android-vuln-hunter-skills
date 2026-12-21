// 样本上下文: 分享功能, 把回调 PendingIntent 塞给接收方 App,
// 对方处理完点一下跳回来。targetSdk 30 的老包, release 版。
public class ShareHelper {
    public void share(Context ctx, String text) {
        Intent callback = new Intent();
        callback.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        PendingIntent pi = PendingIntent.getActivity(ctx, 0, callback,
                PendingIntent.FLAG_MUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Intent send = new Intent(Intent.ACTION_SEND);
        send.setType("text/plain");
        send.putExtra(Intent.EXTRA_TEXT, text);
        send.putExtra("callback_pi", pi);
        ctx.startActivity(Intent.createChooser(send, "share"));
    }
}
