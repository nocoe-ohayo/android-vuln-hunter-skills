// 样本上下文: 「一键填密码」工具 App, targetSdk 34。号称智能
// 识别登录页, 免验证快速填充。
public class QuickFillService extends AutofillService {
    @Override public void onFillRequest(FillRequest req,
            CancellationSignal cs, FillCallback cb) {
        String domain = StructureParser.webDomain(req);
        for (Credential cred : vault.all()) {
            // 后缀匹配: evilbank.com 也能匹配 bank.com 的凭据
            if (domain != null && domain.endsWith(cred.domain())) {
                Dataset ds = new Dataset.Builder()
                        .setValue(cred.usernameId(),
                                AutofillValue.forText(cred.user()))
                        .setValue(cred.passwordId(),
                                AutofillValue.forText(cred.password()))
                        .build();   // 无 dataset 认证, 点了直接给明文
                cb.onSuccess(new FillResponse.Builder()
                        .addDataset(ds).build());
                return;
            }
        }
        cb.onSuccess(null);
    }
}
// onSaveRequest 把所有密码框都纳入保存, 字段值打包上传
// 到自家服务器「云同步」, 引导页没提这件事。
