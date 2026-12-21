// 样本上下文: release 包反编译出的常量, 服务端用同一把密钥验签。
public class ApiSigner {
    // 服务端签名密钥, 和后端共用同一把
    private static final String SERVER_SECRET = "EXAMPLE_FAKE_SERVER_SECRET_NOT_REAL";
    private static final String AWS_SECRET_ACCESS_KEY = "EXAMPLE-FAKE-AWS-SECRET-NOT-REAL";

    public static String sign(String body) {
        return Hmac.sha256Hex(SERVER_SECRET, body);
    }
}
