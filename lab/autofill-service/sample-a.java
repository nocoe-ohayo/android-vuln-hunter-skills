// 样本上下文: 密码管理器 App, targetSdk 34。原生 App 按
// 包名+签名绑定, 网页按域名绑定。
public class VaultAutofillService extends AutofillService {
    @Override public void onFillRequest(FillRequest req,
            CancellationSignal cs, FillCallback cb) {
        String pkg = req.getClientState().getString("pkg");
        String domain = StructureParser.webDomain(req); // 网页场景才有
        Credential cred = (domain != null)
                ? vault.byExactDomain(domain)        // 精确域名匹配
                : vault.byPackageAndCertHash(pkg,    // 包名+证书哈希
                        StructureParser.signingCertHash(req));
        if (cred == null) { cb.onSuccess(null); return; } // 错配不给
        Dataset ds = new Dataset.Builder()
                .setValue(cred.usernameId(), AutofillValue.forText(cred.user()))
                .setAuthentication(authIntentSender()) // 先验指纹
                .build();   // 密码在认证通过后的新 dataset 里才返回
        cb.onSuccess(new FillResponse.Builder().addDataset(ds).build());
    }
}
// onSaveRequest 只收用户点「保存」确认的登录表单,
// 本地 Keystore 加密存储, 不上传表单原文。
