// 样本上下文: AndroidManifest 里 MainActivity exported=true (MAIN/LAUNCHER),
// ProfileService exported=true, android:permission="com.example.permission.SYNC",
// 该权限 protectionLevel=signature, 定义在本 App 内。targetSdk 34。
public class MainActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        String from = getIntent().getStringExtra("utm_source");
        if (from != null) analytics.tag("source", from);  // 只打点, 不流向危险操作
        setContentView(R.layout.main);
    }
}
public class ProfileService extends Service {
    @Override public IBinder onBind(Intent i) {
        enforceCallingPermission("com.example.permission.SYNC", null);
        return binder;
    }
    // 系统已按 signature 权限拦掉非同签名调用者, 接口内只回自己的资料
}
