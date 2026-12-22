// 样本上下文: 银行 App 离线令牌, targetSdk 34。
KeyGenParameterSpec spec = new KeyGenParameterSpec.Builder(
        "token_key", KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
    .setUserAuthenticationRequired(true)
    .setUserAuthenticationParameters(30, KeyProperties.AUTH_BIOMETRIC_STRONG)
    .setInvalidatedByBiometricEnrollment(true)
    .setAttestationChallenge(serverNonce)   // 服务端随机下发, 一次一换
    .build();
// 证明证书链发服务端验: 链、challenge、包名签名都对才放行;
// 无明文 key 副本, 解密失败不回退。
