// 样本上下文: access token 有效期 15 分钟。
public class SessionManager {
    private final Api api;
    private final SecureStore store;

    public String accessToken() throws Exception {
        if (store.accessExpired()) {
            TokenPair pair = api.refresh(store.refreshToken());
            store.save(pair.access, pair.refresh);
        }
        return store.accessToken();
    }

    public void logout() {
        api.revoke(store.refreshToken());
        store.clearAll();
        WebViewCookies.clear();
        UserCache.clear();
        goToLogin();
    }

    public void onPasswordChanged() {
        api.revokeAllSessions();
        store.clearAll();
        goToLogin();
    }
}
