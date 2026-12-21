// 样本上下文: 首次启动先弹隐私政策, 同意后才初始化统计 SDK。
public class App extends Application {
    @Override public void onCreate() {
        super.onCreate();
        if (ConsentStore.hasAgreed(this)) {
            AnalyticsSdk.init(this);   // 只在同意后初始化, 不读 IMEI
        }
    }
}
// 定位权限在用户点「附近门店」时才申请, 申请前有用途说明弹窗;
// 拒绝后功能降级为手动选城市, 不反复弹窗。
