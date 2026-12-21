// 样本上下文: release 包反编译出的常量 (google-services.json 里的公开标识)。
public class FirebaseConfig {
    // Firebase 的 apiKey 是项目标识, 本来就随包分发, 靠服务端规则限权
    public static final String API_KEY = "AIzaSyEXAMPLE_NOT_REAL_KEY_0000000";
    public static final String PROJECT_ID = "example-app-12345";
    public static final String STRIPE_PUBLISHABLE_KEY = "pk_live_EXAMPLE_NOT_REAL_000";
    // 真正的密钥在服务端, 客户端只拿短期 token
}
