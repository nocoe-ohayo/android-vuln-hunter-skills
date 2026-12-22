// 样本上下文: 银行 App, targetSdk 34。主 App 和同签名子 App 之间
// 用广播同步登录状态, 子 App 包名 com.bank.sub。
public class SessionSync {
    void notifyLogin(Context c, String maskedAccount) {
        Intent i = new Intent("com.bank.SESSION_CHANGED");
        i.setPackage("com.bank.sub");            // 只发给自家子 App
        i.putExtra("account_tail", maskedAccount); // 只带尾号, 无 token
        // 接收方还得持有 signature 级权限才收得到
        c.sendBroadcast(i, "com.bank.permission.SESSION_SYNC");
    }
}
// Manifest: <receiver android:name=".SessionReceiver"
//   android:exported="true"
//   android:permission="com.bank.permission.SESSION_SYNC">
//   protectionLevel="signature", 收到后只刷新界面显示,
//   真正的登录态每次都回服务端校验。
