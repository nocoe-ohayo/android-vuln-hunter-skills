// 样本上下文: refresh token 有效期 180 天。
public class SessionManager {
    private final Api api;
    private final SecureStore store;

    public void onLogin(TokenPair pair) {
        store.put("refresh_token", pair.refresh);
        store.putFlag("logged_in", true);
    }

    public boolean tryAutoLogin() throws Exception {
        String refresh = store.get("refresh_token");
        if (refresh == null) return false;
        TokenPair pair = api.refresh(refresh);
        store.put("access_token", pair.access);
        return true;
    }

    public void logout() {
        store.putFlag("logged_in", false);
        goToLogin();
    }
}
