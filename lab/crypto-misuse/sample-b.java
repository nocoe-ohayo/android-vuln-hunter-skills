// 样本上下文: 加密结果存入 shared_prefs, 每次启动读取解密。
public class SessionCipher {
    private final SecretKey key;  // AndroidKeyStore 中以别名 session_key 生成

    public String encrypt(String tokenJson) throws Exception {
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.ENCRYPT_MODE, key);
        byte[] nonce = cipher.getIV();
        byte[] out = cipher.doFinal(tokenJson.getBytes(StandardCharsets.UTF_8));
        return Base64.encodeToString(nonce, Base64.NO_WRAP) + "."
                + Base64.encodeToString(out, Base64.NO_WRAP);
    }

    public String decrypt(String stored) throws Exception {
        String[] parts = stored.split("\\.");
        byte[] nonce = Base64.decode(parts[0], Base64.NO_WRAP);
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(128, nonce));
        return new String(cipher.doFinal(
                Base64.decode(parts[1], Base64.NO_WRAP)), StandardCharsets.UTF_8);
    }
}
