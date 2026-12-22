// 样本上下文: 密码保险箱 App, targetSdk 34。功能页写
// "指纹加密, 密钥存于硬件安全区"。vault_key 生成参数如下。
KeyGenParameterSpec spec = new KeyGenParameterSpec.Builder(
        "vault_key", KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
    .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
    .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
    .build();   // 没设 setUserAuthenticationRequired, 默认不要求认证
// 解锁流程只弹 BiometricPrompt 看结果, 之后 Cipher 直接用
// vault_key 解密; 不弹指纹框的代码路径调同一解密函数也能解。
