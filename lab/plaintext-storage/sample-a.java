// 样本上下文: AndroidManifest allowBackup=true, 无 backup 排除规则。
public class SessionStore {
    private final SharedPreferences prefs;
    public void saveLogin(String refreshToken, String passwordHint) {
        prefs.edit()
             .putString("refresh_token", refreshToken)  // 长期有效, 明文落盘
             .putString("last_password", passwordHint)
             .apply();
    }
}
