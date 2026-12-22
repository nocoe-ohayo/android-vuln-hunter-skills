// 样本上下文: 钱包 App, targetSdk 34。支付页显示完整余额、
// 卡号和收款码, 密码键盘是 BottomSheet。
public class WalletPayActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        setContentView(R.layout.wallet_pay); // 余额+完整卡号+收款码
        // 产品说怕用户截不了图投诉, 全 App 都不加 FLAG_SECURE,
        // 只在截屏后弹个 toast 提醒"请勿分享截图"
        registerScreenCaptureCallback(mainExecutor, () ->
            Toast.makeText(this, "请勿分享截图", Toast.LENGTH_SHORT).show());
    }
    void showPinPad() {
        new PinPadSheet().show(getSupportFragmentManager(), "pin");
        // BottomSheet 自己的 window, 同样没加 flag, 可录屏
    }
}
