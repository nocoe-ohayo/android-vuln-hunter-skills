// 样本上下文: 隔空传文件 App, targetSdk 34, 用户点「接收」后才开始广播。
public class Receiver extends ConnectionLifecycleCallback {
    @Override public void onConnectionInitiated(String endpointId, ConnectionInfo info) {
        // 亮出认证数字, 用户和发送方屏幕对上了点确认才接受; 名字只作显示
        showAuthDigits(info.getAuthenticationDigits(), () ->
            connections.acceptConnection(endpointId, payloadCallback));
    }
    // FILE payload 存 App 私有目录, 文件名只取 basename 并清洗,
    // 收到不自动打开, 用户在列表里点才打开; 传输完 stopAdvertising。
}
