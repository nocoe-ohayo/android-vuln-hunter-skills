// 样本上下文: HelpActivity exported=true, deep link example://help?url= 可达。
public class HelpActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        WebView web = new WebView(this);
        web.getSettings().setJavaScriptEnabled(true);
        web.addJavascriptInterface(new Bridge(), "AndroidBridge");
        String url = getIntent().getData().getQueryParameter("url");
        web.loadUrl(url);   // 谁给的链接就加载谁的页面
    }
    class Bridge {
        @JavascriptInterface public String getToken() {
            return sessionStore.currentToken();
        }
        @JavascriptInterface public void openNative(String page) {
            Navigator.open(HelpActivity.this, page);
        }
    }
}
