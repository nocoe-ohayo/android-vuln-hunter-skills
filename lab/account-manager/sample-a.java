// 样本上下文: 自家账号体系 App, targetSdk 34。同公司
// 三个 App 免登共用账号。
public class OurAuthenticator extends AbstractAccountAuthenticator {
    @Override public Bundle getAuthToken(AccountAuthenticatorResponse r,
            Account account, String authTokenType, Bundle options) {
        // 先验来要 token 的是谁: 包名+签名证书哈希都对才给
        if (!CallerCheck.isOurApp(Binder.getCallingUid()))
            return errorBundle(AccountManager.ERROR_CODE_INVALID_RESPONSE);
        String token = server.issueShortLived(account, authTokenType); // 分范围短命
        return tokenBundle(account, token);
    }
}
// userdata 只存非敏感标记, 不存密码; 移除账号时服务端吊销 token。
