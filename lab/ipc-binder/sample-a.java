// 样本上下文: Service exported=true, 无 permission; AIDL 接口如下。
public class PluginService extends Service {
    private final IPlugin.Stub binder = new IPlugin.Stub() {
        @Override public void installPlugin(String apkPath) {
            // 借本 App 身份装包, 不查调用者是谁
            PackageInstallerHelper.install(apkPath);
        }
        @Override public String readPrivateFile(String name) {
            return Files.read(new File(getFilesDir(), name));
        }
    };
    @Override public IBinder onBind(Intent i) { return binder; }
}
