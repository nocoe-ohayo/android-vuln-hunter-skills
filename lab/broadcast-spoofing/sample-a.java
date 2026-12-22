// 样本上下文: 电商 App, targetSdk 34。支付 SDK 回调走广播,
// 订单页靠这个广播刷新状态。
public class PayResultReceiver extends BroadcastReceiver {
    @Override public void onReceive(Context c, Intent i) {
        // Manifest 里 exported=true, 没写 android:permission
        if ("com.shop.PAY_RESULT".equals(i.getAction())) {
            String orderId = i.getStringExtra("order_id");
            if ("success".equals(i.getStringExtra("pay_result"))) {
                OrderDb.markPaid(orderId);   // 直接发货, 不回服务端核对
                ShipService.start(c, orderId);
            }
        }
    }
}
// 发送端 (支付完成时):
// Intent i = new Intent("com.shop.PAY_RESULT");
// i.putExtra("order_id", oid); i.putExtra("pay_result", "success");
// sendBroadcast(i);   // 没 setPackage, 全机可听也可仿冒
