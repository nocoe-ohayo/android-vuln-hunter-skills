// 样本上下文: 离线文档预览 App, targetSdk 34。点开文档时
// 起本地服务给 WebView 渲染, 关文档就停。
public class PreviewServer extends NanoHTTPD {
    private final String token = new SecureRandomToken().hex(32); // 每次随机
    public PreviewServer() {
        super("127.0.0.1", 0);                    // 只绑 loopback, 随机端口
    }
    @Override public Response serve(IHTTPSession s) {
        if (!token.equals(s.getHeaders().get("x-preview-token")))
            return forbidden();                   // 无 token 不给
        if (!"127.0.0.1".equals(s.getHeaders().get("host")))
            return forbidden();                   // Host 校验防 rebinding
        File f = safeJoin(previewDir, s.getUri()); // canonical 校验锁目录内
        return fileResponse(f);                   // 只回当前预览的文档
    }
}
// token 只经 App 内部传给自家 WebView, 服务随文档关闭停止。
