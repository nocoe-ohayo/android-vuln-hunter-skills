// 样本上下文: 银行 App, targetSdk 34。设置/商品页能截屏是故意的,
// 客服让用户截图报障。敏感页单独处理。
public class PayConfirmActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        // setContentView 之前加, 缩略图也不留原图
        getWindow().setFlags(WindowManager.LayoutParams.FLAG_SECURE,
                WindowManager.LayoutParams.FLAG_SECURE);
        setContentView(R.layout.pay_confirm);
    }
    void showPinPad() {
        Dialog d = new Dialog(this);
        d.getWindow().setFlags(WindowManager.LayoutParams.FLAG_SECURE,
                WindowManager.LayoutParams.FLAG_SECURE);
        d.setContentView(R.layout.pin_pad);
        d.show();
    }
}
