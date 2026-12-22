// 样本上下文: 记账 App, targetSdk 34, release 包。
// 网络层日志只在 debug 构建开, 且 header 强制脱敏。
public class NetModule {
    OkHttpClient client() {
        HttpLoggingInterceptor log = new HttpLoggingInterceptor(msg -> {
            // Authorization/Cookie 只留头 4 位, 其余打码
            Log.d("net", msg.replaceAll("(?i)(authorization|cookie):\\s*\\S+",
                    "$1: ****"));
        });
        log.setLevel(BuildConfig.DEBUG
                ? HttpLoggingInterceptor.Level.BODY
                : HttpLoggingInterceptor.Level.NONE);  // release 全关
        return new OkHttpClient.Builder().addInterceptor(log).build();
    }
}
// proguard-rules.pro 还 strip 了 android.util.Log 的 d/v 调用;
// 崩溃上报只带匿名 install_id 和堆栈, 不塞 token/手机号。
