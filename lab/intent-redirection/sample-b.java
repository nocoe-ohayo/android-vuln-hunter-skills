// 样本上下文: manifest 里 ShareRouterActivity exported=true, 给同门 App 跳转用。
public class ShareRouterActivity extends Activity {
    private static final Set<String> ALLOWED = Set.of(
        "com.example.app.PublicShareActivity",
        "com.example.app.PublicProfileActivity");

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Intent next = getIntent().getParcelableExtra("next");
        if (next == null || next.getComponent() == null) { finish(); return; }
        String cls = next.getComponent().getClassName();
        if (!ALLOWED.contains(cls)) { finish(); return; }
        // 不转发外部 Intent: 新建一个, extras/flags/data 全不带
        Intent clean = new Intent();
        clean.setClassName(getPackageName(), cls);
        startActivity(clean);
        finish();
    }
}
