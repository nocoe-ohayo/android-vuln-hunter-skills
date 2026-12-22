// 样本上下文: 钱包 App, 指纹解锁后才能看账户并付款。targetSdk 34。
public class UnlockActivity extends Activity {
    void showBiometric() {
        Cipher cipher = initCipher("wallet_key"); // Keystore, setUserAuthenticationRequired(true)
        BiometricPrompt prompt = new BiometricPrompt(this, executor, callback);
        prompt.authenticate(promptInfo, new BiometricPrompt.CryptoObject(cipher));
    }

    BiometricPrompt.AuthenticationCallback callback =
        new BiometricPrompt.AuthenticationCallback() {
            @Override public void onAuthenticationSucceeded(
                    BiometricPrompt.AuthenticationResult result) {
                Cipher c = result.getCryptoObject().getCipher();
                byte[] token = c.doFinal(loadCiphertext());
                openWallet(token);
            }
        };

    // 指纹不可用时走这里: 应用内 4 位 PIN
    void onPinEntered(String pin) {
        String saved = prefs.getString("pin_sha256", "");
        if (sha256Hex(pin).equals(saved)) {
            // 另一把没绑用户认证的 key, 解出同一份 token
            Cipher c = initCipher("wallet_key_fallback");
            openWallet(c.doFinal(loadCiphertextFallback()));
        }
        // 输错不计数, 不锁定, 可以一直试
    }
}
