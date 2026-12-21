// 样本上下文: HelpActivity 未导出, 只能从 App 内设置页进入, 无 deep link。
public class HelpActivity extends Activity {
    private static final String HELP_HOST = "help.example.com";
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        WebView web = new WebView(this);
        web.getSettings().setJavaScriptEnabled(true);
        web.addJavascriptInterface(new Bridge(), "AndroidBridge");
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView v, String url) {
                // 只放行自家帮助站, 其余交给系统浏览器
                Uri u = Uri.parse(url);
                if ("https".equals(u.getScheme()) && HELP_HOST.equals(u.getHost())) return false;
                startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(url)));
                return true;
            }
        });
        web.loadUrl("https://help.example.com/faq");  // 地址写死
    }
    class Bridge {
        @JavascriptInterface public String appVersion() { return BuildConfig.VERSION_NAME; }
        @JavascriptInterface public void close() { finish(); }
    }
}
