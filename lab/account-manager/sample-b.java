// 样本上下文: 工具 App, targetSdk 34。账号页里有它一条,
// 号称方便自家插件免登。
public class ToolAuthenticator extends AbstractAccountAuthenticator {
    @Override public Bundle getAuthToken(AccountAuthenticatorResponse r,
            Account account, String authTokenType, Bundle options) {
        // 不看调用方是谁, 报个账号名就给长期 token
        String token = store.longLivedToken(account.name);
        return tokenBundle(account, token);
    }
    @Override public Bundle addAccount(AccountAuthenticatorResponse r,
            String type, String tokenType, String[] features, Bundle options) {
        Account a = new Account(options.getString("name"), type);
        am.addAccountExplicitly(a, options.getString("password"), null);
        am.setUserData(a, "password", options.getString("password")); // 明文密码
        return bundle(a);
    }
}
// peekAuthToken 同样不设防; 改密/登出不吊销已发 token。
