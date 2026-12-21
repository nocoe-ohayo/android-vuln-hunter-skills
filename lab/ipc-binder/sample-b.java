// 样本上下文: Service exported=true, AIDL 接口如下; 本 App 定义了
// signature 级权限 com.example.permission.PLUGIN。
public class PluginService extends Service {
    private final IPlugin.Stub binder = new IPlugin.Stub() {
        @Override public void installPlugin(String apkPath) {
            // 先查调用者: 不是同签名直接抛 SecurityException
            getBaseContext().enforceCallingPermission(
                    "com.example.permission.PLUGIN", "plugin");
            if (!isPathInOwnCache(apkPath)) throw new SecurityException("path");
            PackageInstallerHelper.install(apkPath);
        }
    };
    @Override public IBinder onBind(Intent i) { return binder; }
}
