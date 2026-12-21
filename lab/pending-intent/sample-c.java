// 样本上下文: 订单状态通知, 点开进订单详情。targetSdk 34。
public class OrderNotifier {
    public void show(Context ctx, long orderId) {
        Intent open = new Intent(ctx, OrderDetailActivity.class);
        open.setAction("com.example.ACTION_ORDER");
        open.setData(Uri.parse("app://order/" + orderId));
        open.putExtra("order_id", orderId);
        PendingIntent pi = PendingIntent.getActivity(ctx, (int) orderId, open,
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
        Notification n = new Notification.Builder(ctx, "orders")
                .setContentTitle("Order updated")
                .setContentIntent(pi)
                .setAutoCancel(true)
                .build();
        notify(orderId, n);
    }
}
