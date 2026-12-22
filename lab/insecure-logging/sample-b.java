// 样本上下文: 钱包 App, targetSdk 34, release 包。之前排查线上
// 问题临时开了全量日志, 一直没关。
public class NetModule {
    OkHttpClient client() {
        HttpLoggingInterceptor log = new HttpLoggingInterceptor(msg -> {
            Log.i("net", msg);                          // 进 logcat
            FirebaseCrashlytics.getInstance().log(msg); // 同步进崩溃报告
        });
        log.setLevel(HttpLoggingInterceptor.Level.BODY); // 无 DEBUG 守卫
        return new OkHttpClient.Builder().addInterceptor(log).build();
    }
    void onLogin(String phone, String otp, String token) {
        Log.i("auth", "login phone=" + phone + " otp=" + otp
                + " token=" + token);   // 手机号+验证码+token 明文
    }
}
// 请求头 Authorization: Bearer <token> 也在 BODY 日志里,
// 随崩溃报告上传到第三方平台, 后台能看的人都能复用。
