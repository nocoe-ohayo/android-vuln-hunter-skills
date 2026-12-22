// 样本上下文: 视障辅助 App, 帮用户朗读自己 App 里的按钮。
// config: packageNames 只写了自家包名, canRetrieveWindowContent=true,
// 只订阅 typeViewFocused。引导页写明"会读取本 App 界面文字并朗读,
// 不读取其他 App, 可随时在系统设置关闭"。targetSdk 34。
public class ReaderService extends AccessibilityService {

    @Override
    public void onAccessibilityEvent(AccessibilityEvent event) {
        if (event.getEventType() != AccessibilityEvent.TYPE_VIEW_FOCUSED) return;
        AccessibilityNodeInfo node = event.getSource();
        if (node == null) return;
        CharSequence label = node.getContentDescription();
        if (label == null) label = node.getText();
        if (label != null && !node.isPassword()) {
            tts.speak(label.toString());   // 本地朗读, 不上传不落盘
        }
    }
    // 没有 performAction / dispatchGesture, 不替用户点击
}
