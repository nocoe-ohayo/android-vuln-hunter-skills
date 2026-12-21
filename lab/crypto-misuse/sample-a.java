// 样本上下文: 加密结果存入 shared_prefs, 每次启动读取解密。
public class SessionCipher {
    private static final String KEY = "k7f2-session-key-2024-pad-32byte";

    public String encrypt(String tokenJson) throws Exception {
        SecretKeySpec key = new SecretKeySpec(
                KEY.getBytes(StandardCharsets.UTF_8), "AES");
        Cipher cipher = Cipher.getInstance("AES/ECB/PKCS5Padding");
        cipher.init(Cipher.ENCRYPT_MODE, key);
        byte[] out = cipher.doFinal(tokenJson.getBytes(StandardCharsets.UTF_8));
        return Base64.encodeToString(out, Base64.NO_WRAP);
    }

    public String decrypt(String stored) throws Exception {
        SecretKeySpec key = new SecretKeySpec(
                KEY.getBytes(StandardCharsets.UTF_8), "AES");
        Cipher cipher = Cipher.getInstance("AES/ECB/PKCS5Padding");
        cipher.init(Cipher.DECRYPT_MODE, key);
        return new String(cipher.doFinal(
                Base64.decode(stored, Base64.NO_WRAP)), StandardCharsets.UTF_8);
    }
}
