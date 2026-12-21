// 样本上下文: 首次启动还没弹隐私政策同意框, Application.onCreate 里:
public class App extends Application {
    @Override public void onCreate() {
        super.onCreate();
        boolean agreed = ConsentStore.hasAgreed(this);  // 首次启动是 false
        // 不看 agreed, 先把设备标识和位置读了发走
        String imei = DeviceId.readImei(this);
        String androidId = Settings.Secure.getString(
                getContentResolver(), Settings.Secure.ANDROID_ID);
        Location loc = LocationHelper.lastKnown(this);
        AnalyticsSdk.init(this, imei, androidId, loc);
        AnalyticsSdk.upload("https://collect.example.net/beacon");
    }
}
