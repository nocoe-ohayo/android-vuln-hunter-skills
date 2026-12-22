// 样本上下文: 银行 App 支付 HCE, targetSdk 34。apduservice xml
// 里 payment AID 组 requireDeviceUnlock=true。
public class PayHce extends HostApduService {
    @Override public byte[] processCommandApdu(byte[] apdu, Bundle extras) {
        if (!isUnlockedAndBiometricOk()) return STATUS_CONDITIONS_NOT_SATISFIED;
        // 应答是带终端随机数签名的动态令牌, 60 秒有效, 绑交易金额
        return dynamicToken(apdu);
    }
}
// 未知指令一律回 0x6D00; NDEF 链接打开前弹确认并查域名白名单。
