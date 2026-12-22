// 样本上下文: 本地输入法 App, targetSdk 34。离线组词,
// 云候选默认关, 引导页写明能看到全部输入。
public class LocalIme extends InputMethodService {
    @Override public void onStartInput(EditorInfo info, boolean restarting) {
        int type = info.inputType & InputType.TYPE_MASK_VARIATION;
        sensitive = type == InputType.TYPE_TEXT_VARIATION_PASSWORD
                || type == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD
                || (info.imeOptions & EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING) != 0;
    }
    void onCommit(String text) {
        commitToEditor(text);
        if (!sensitive) dictionary.learn(text);   // 密码框不学
        // 不上传输入内容; 云候选用户手动开才发组词上下文, 不带包名
    }
}
// 词库本地 Keystore 加密, 不随备份走, 设置里可一键清空。
