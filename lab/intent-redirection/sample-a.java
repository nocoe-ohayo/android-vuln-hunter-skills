// 样本上下文: manifest 里 ProxyActivity exported=true, 无权限保护。
// AccountActivity exported=false, 打开即是已登录账户页, 信 extras 里的 userId。
public class ProxyActivity extends Activity {
    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Intent next = getIntent().getParcelableExtra("next");
        if (next == null || next.getComponent() == null) { finish(); return; }
        // 只验目标是自家包名, 不限制具体是哪个类
        if (!next.getComponent().getPackageName().equals(getPackageName())) {
            finish(); return;
        }
        startActivity(next); // extras 和 flags 原样保留
        finish();
    }
}
