// 样本上下文: 消息通知的快捷回复, ReplyReceiver exported=false。targetSdk 34。
// RemoteInput 需要 mutable, 系统把用户输入的文字填进结果 Intent。
public class ReplyNotifier {
    public void show(Context ctx, long msgId) {
        Intent reply = new Intent(ctx, ReplyReceiver.class);
        reply.setAction("com.example.ACTION_REPLY");
        reply.setData(Uri.parse("app://msg/" + msgId));
        PendingIntent pi = PendingIntent.getBroadcast(ctx, (int) msgId, reply,
                PendingIntent.FLAG_MUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        RemoteInput input = new RemoteInput.Builder("reply_text").build();
        Notification.Action action = new Notification.Action.Builder(
                R.drawable.ic_reply, "Reply", pi)
                .addRemoteInput(input).build();
        notifyWith(action);
    }
}

class ReplyReceiver extends BroadcastReceiver {
    @Override public void onReceive(Context ctx, Intent intent) {
        Bundle results = RemoteInput.getResultsFromIntent(intent);
        CharSequence text = results == null ? null
                : results.getCharSequence("reply_text");
        if (text == null || text.length() == 0 || text.length() > 500) return;
        long msgId = Long.parseLong(intent.getData().getLastPathSegment());
        sendReply(msgId, text.toString());
    }
}
