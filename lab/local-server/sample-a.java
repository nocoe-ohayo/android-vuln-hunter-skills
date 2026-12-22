// 样本上下文: 投屏助手 App, targetSdk 34。号称"本地服务,
// 只有自己能连", 功能开启后常驻, 关掉投屏也不停。
public class CastServer extends NanoHTTPD {
    public CastServer() { super(8765); }          // 端口写死
    @Override public Response serve(IHTTPSession s) {
        String uri = s.getUri();
        if (uri.equals("/api/session")) {
            // 无 token 校验, 任何能连上端口的都给
            return json("{\"token\":\"" + AuthStore.sessionToken() + "\"}");
        }
        if (uri.startsWith("/files/")) {
            File f = new File("/sdcard/", uri.substring(7)); // ../ 不拦
            return fileResponse(f);
        }
        return notFound();
    }
}
// 监听绑的是默认通配地址, 同一 Wi-Fi 也能连。
