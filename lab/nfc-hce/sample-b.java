// 样本上下文: 门禁卡模拟 App, targetSdk 34。apduservice xml
// 未设 requireDeviceUnlock。
public class DoorHce extends HostApduService {
    @Override public byte[] processCommandApdu(byte[] apdu, Bundle extras) {
        // 锁屏也应答, 且应答是固定卡号 + 静态校验值, 每次一模一样
        return concat(CARD_ID, STATIC_CHECK);
    }
}
// 贴一次录下应答, 之后用别的设备重放即可冒充, 手机不用在场。
