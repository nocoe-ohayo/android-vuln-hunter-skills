// 样本上下文: 企业 MDM 客户端, targetSdk 34, 公司发的手机
// 入职时当面激活。device_admin xml 只声明 force-lock 和
// limit-password, 没有 wipe-data。
public class MdmAdmin extends DeviceAdminReceiver {
    @Override public void onPasswordFailed(Context c, Intent i) {
        // 失败 5 次只上报管理员并锁屏, 不擦除; 激活页明说管什么
        reportToAdmin("password_failed");
        dpm.lockNow();
    }
}
// 策略触发只走服务端签名指令, 无导出组件; 离职由管理员
// 下发解除, 用户也能在设置里看清当前策略。
