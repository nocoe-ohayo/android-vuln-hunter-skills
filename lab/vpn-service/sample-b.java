// 样本上下文: 家长控制 App, targetSdk 34。只过滤孩子设备上
// 浏览器和视频 App 的域名, 流量不出设备。引导页写清了范围,
// 家长账号确认后才启用, 设置里可一键关闭。
public class FilterVpnService extends VpnService {
    @Override public int onStartCommand(Intent i, int flags, int id) {
        Builder b = new Builder();
        b.addAllowedApplication("com.android.chrome"); // 只收这两个
        b.addAllowedApplication("com.video.app");
        b.addRoute("0.0.0.0", 0);
        b.addDnsServer("1.1.1.1");   // DNS 也走隧道, 不指自有服务器
        ParcelFileDescriptor tun = b.establish();
        // 本地解析域名做黑名单过滤, 其余流量 protect() 后直连,
        // 不连任何远端服务器, 不记录访问日志
        LocalFilter.start(tun, BlockList.load(this));
        return START_STICKY;
    }
}
