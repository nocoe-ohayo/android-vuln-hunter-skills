// 样本上下文: 隔空传文件 App, targetSdk 34, 后台常驻广播等接收。
public class Receiver extends ConnectionLifecycleCallback {
    @Override public void onConnectionInitiated(String endpointId, ConnectionInfo info) {
        // 不弹确认、不看认证数字, 半径内谁连都接受; 名字写什么都行
        connections.acceptConnection(endpointId, payloadCallback);
    }
    // FILE payload 按发送方给的文件名直接拼进下载目录路径,
    // 传输完成就自动打开文件; BYTES payload 里的 url 直接拉起浏览器。
}
