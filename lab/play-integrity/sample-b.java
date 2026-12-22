// 样本上下文: 提现功能, targetSdk 34。nonce 由服务端下发,
// 一次性, 5 分钟过期。判定不过降级限额而不是硬拦。
public class WithdrawGuard {
    void checkThenWithdraw(String serverNonce) {
        IntegrityTokenRequest req = IntegrityTokenRequest.builder()
                .setNonce(serverNonce)
                .build();
        manager.requestIntegrityToken(req).addOnSuccessListener(resp ->
            // token 原样发服务端; 服务端调 Google 接口验签名,
            // 核对 nonce/包名/证书指纹/时间戳, 要求
            // MEETS_DEVICE_INTEGRITY 才给大额提现额度,
            // 判定弱则降到小额+短信验证, 请求失败同样走降级
            Api.withdraw(amount, resp.token())
        ).addOnFailureListener(e -> Api.withdrawWithSmsVerify(amount));
    }
}
