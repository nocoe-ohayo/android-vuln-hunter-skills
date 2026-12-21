// 样本上下文: https App Link, autoVerify=true, assetlinks.json 已验证;
// scheme 链接只用于打开商品页。
public class LinkActivity extends Activity {
    private static final Set<String> PAGES = Set.of("product", "coupon", "orders");
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        Uri data = getIntent().getData();
        String page = data.getQueryParameter("page");
        String id = data.getQueryParameter("id");
        if (!PAGES.contains(page)) { finish(); return; }       // 页面白名单
        if (id == null || !id.matches("[0-9]{1,12}")) { finish(); return; }
        Navigator.openInternal(this, page, Long.parseLong(id)); // 只跳内部页面
    }
}
