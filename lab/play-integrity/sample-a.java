// 样本上下文: 提现功能, targetSdk 34。服务端接口 /withdraw
// 只校验登录态, 完整性判定全在客户端做。
public class WithdrawGuard {
    void checkThenWithdraw() {
        IntegrityTokenRequest req = IntegrityTokenRequest.builder()
                .setNonce("fixed-nonce-123")   // 写死的 nonce
                .build();
        manager.requestIntegrityToken(req).addOnSuccessListener(resp -> {
            // 本地解析 verdict, token 不发服务端
            if (resp.token().contains("MEETS_BASIC_INTEGRITY")) {
                Api.withdraw(amount);  // 改包删掉这个 if 就绕过
            }
        }).addOnFailureListener(e -> Api.withdraw(amount)); // 请求失败直接放行
    }
}
