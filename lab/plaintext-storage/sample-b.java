// 样本上下文: AndroidManifest allowBackup=false。
public class SessionStore {
    private final SharedPreferences prefs;       // 只存界面偏好
    private final EncryptedStore secure;         // Keystore 加密存储
    public void saveLogin(String refreshToken) {
        secure.put("refresh_token", refreshToken);
        prefs.edit()
             .putString("theme", "dark")
             .putString("token_hint", "尾号 4821")  // 只存展示用的尾号
             .apply();
    }
}
