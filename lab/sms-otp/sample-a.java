// 样本上下文: 购物 App 登录页, targetSdk 34。manifest 无短信权限。
public class LoginActivity extends Activity {
    void startAutoFill() {
        // SMS Retriever: 系统只递带自家 hash 的那条验证码短信
        SmsRetriever.getClient(this).startSmsRetriever();
    }
    void onSmsRetrieved(String message) {
        String code = extractOwnTemplate(message);  // 只认自家模板
        codeInput.setText(code);                    // 本地填入, 不上传不落日志
    }
}
// 拒绝/超时可手动输入, 登录不锁死。
