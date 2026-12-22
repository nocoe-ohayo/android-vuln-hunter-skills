// 样本上下文: 投屏 App, targetSdk 34。把屏幕投到用户
// 自己选的电视, 会话结束就停。
public class CastActivity extends Activity {
    void startCast() {
        // 每次会话重新走系统同意弹窗, 令牌不落盘
        startActivityForResult(
            projectionManager.createScreenCaptureIntent(), REQ);
    }
    @Override protected void onActivityResult(int req, int code, Intent data) {
        if (code != RESULT_OK) return;
        MediaProjection p = projectionManager.getMediaProjection(code, data);
        display = p.createVirtualDisplay("cast", w, h, dpi, 0,
                encoderSurface, null, null); // 只投到用户选的设备
        startForegroundWithStopButton();     // 通知写明投屏中, 可停
    }
    void stopCast() { display.release(); projection.stop(); }
}
// 画面不上传不落盘, 功能关即停, 外部组件触发不了捕获。
