// 样本上下文: AndroidManifest 里有 intent-filter scheme=example host=open,
// autoVerify 未设置; 另有 https App Link 未做域名验证。
public class LinkActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        Uri data = getIntent().getData();
        String target = data.getQueryParameter("target");
        String token = sessionStore.currentToken();
        // 把登录 token 拼到外部给的地址上打开
        Intent i = new Intent(Intent.ACTION_VIEW,
                Uri.parse(target + "?token=" + token));
        startActivity(i);
    }
}
