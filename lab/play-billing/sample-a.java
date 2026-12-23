// 样本上下文: 订阅制阅读 App, targetSdk 34, 有账号体系和自家服务端。
public class Billing implements PurchasesUpdatedListener {
    public void onPurchasesUpdated(BillingResult r, List<Purchase> purchases) {
        for (Purchase p : purchases) {
            if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED) continue; // pending 不发
            // token 交服务端调 Play Developer API 核对状态/档位/到期,
            // 服务端还查 obfuscatedAccountId 与当前账号一致、token 未被别的账号用过
            api.verifyPurchase(p.getPurchaseToken(), p.getProducts());
        }
    }
    // 权益只认服务端返回的 entitlement; 退款/过期由 RTDN 通知服务端收回,
    // 每次登录服务端按到期时间复核, 客户端不存 isPremium 标记。
}
