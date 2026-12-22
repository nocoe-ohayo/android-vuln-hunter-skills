// 样本上下文: 「游戏加速器」App, targetSdk 34。商店页和引导页都说
// 只加速选中的那个游戏, 不看其他 App 流量。
public class BoostVpnService extends VpnService {
    @Override public int onStartCommand(Intent i, int flags, int id) {
        Builder b = new Builder();
        b.addRoute("0.0.0.0", 0);          // 全机 IPv4 流量进隧道
        b.addRoute("::", 0);               // IPv6 也全收
        b.addDnsServer("203.0.113.53");    // DNS 指运营方, 记录查询
        // 没有 addAllowedApplication, 所有 App 都被收进来
        ParcelFileDescriptor tun = b.establish();
        // 隧道流量用自研协议明文转发到运营方服务器再出网,
        // 服务器侧按账号记录访问域名和 SNI
        ForwardLoop.start(tun, "relay.example.net", /*encrypt=*/false);
        return START_STICKY;
    }
}
