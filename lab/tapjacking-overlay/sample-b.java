// 样本上下文: 同一个钱包 App。manifest 里声明了 SYSTEM_ALERT_WINDOW,
// 是给桌面悬浮球用的。targetSdk 34。下面是转账确认页。
public class TransferConfirmActivity extends Activity {
    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.transfer_confirm);
        // 根布局整屏过滤被遮挡的点击, 敏感页还把外部悬浮窗直接藏掉
        findViewById(R.id.root).setFilterTouchesWhenObscured(true);
        if (Build.VERSION.SDK_INT >= 31) {
            getWindow().setHideOverlayWindows(true);
        }
        Button confirm = findViewById(R.id.btn_confirm);
        confirm.setOnTouchListener((v, e) -> {
            if ((e.getFlags() & MotionEvent.FLAG_WINDOW_IS_OBSCURED) != 0
                    || (e.getFlags()
                        & MotionEvent.FLAG_WINDOW_IS_PARTIALLY_OBSCURED) != 0) {
                return true; // 被盖住的点击直接吞掉
            }
            return false;
        });
        confirm.setOnClickListener(v -> transferApi.confirm(orderId));
    }
}
