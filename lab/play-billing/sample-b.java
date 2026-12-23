// 样本上下文: 订阅制阅读 App, targetSdk 34, 有账号体系和自家服务端。
public class Billing implements PurchasesUpdatedListener {
    public void onPurchasesUpdated(BillingResult r, List<Purchase> purchases) {
        for (Purchase p : purchases) {
            if (p.getPurchaseState() == Purchase.PurchaseState.PURCHASED) {
                prefs.edit().putBoolean("isPremium", true).apply();
                // 只上报 productId 和 paid 标记, 服务端照单开通会员
                api.unlock(p.getProducts().get(0), true);
            }
        }
    }
    // 恢复购买: queryPurchasesAsync 查到任何购买记录就给当前登录账号开通,
    // 不带 purchaseToken 给服务端核对; 退款和订阅过期也没人收回权益。
}
