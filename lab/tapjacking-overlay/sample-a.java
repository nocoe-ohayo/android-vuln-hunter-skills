// 样本上下文: 钱包 App 的付款确认页, 点确认直接扣款。targetSdk 30。
// 布局 pay_confirm.xml 根布局和确认按钮都没写 filterTouchesWhenObscured。
public class PayConfirmActivity extends Activity {
    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.pay_confirm);
        Button confirm = findViewById(R.id.btn_confirm);
        confirm.setOnClickListener(v -> {
            // 一击定局: 直接提交付款, 没有二次确认, 也不查点击是不是被盖住的
            payApi.confirmPayment(orderId, amount);
            finish();
        });
    }
}
