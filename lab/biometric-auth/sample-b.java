// 样本上下文: 银行 App 首页, 指纹通过后显示余额尾号。targetSdk 34。
public class HomeActivity extends Activity {
    void showBalance() {
        BiometricPrompt.PromptInfo info = new BiometricPrompt.PromptInfo.Builder()
            .setTitle("验证身份")
            .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_WEAK)
            .setNegativeButtonText("取消")
            .build();
        // 没带 CryptoObject, 通过后只把界面上打码的余额显示出来
        new BiometricPrompt(this, executor, callback).authenticate(info);
    }

    BiometricPrompt.AuthenticationCallback callback =
        new BiometricPrompt.AuthenticationCallback() {
            @Override public void onAuthenticationSucceeded(
                    BiometricPrompt.AuthenticationResult result) {
                balanceView.setText("¥ ****" + account.last4);
            }
        };

    // 转账不走上面这道门: 服务端短信 OTP + 交易密码, 服务端校验
    void transfer() {
        startActivity(new Intent(this, TransferActivity.class));
    }
}
