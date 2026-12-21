// 样本上下文: release 包, 支付接口的 OkHttpClient 用下面这套配置。
CertificatePinner pinner = new CertificatePinner.Builder()
    .add("pay.example.com", "sha256/AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=")
    .add("pay.example.com", "sha256/BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=") // 备用 pin
    .build();
OkHttpClient client = new OkHttpClient.Builder()
    .certificatePinner(pinner)   // 系统默认 TrustManager + 域名校验 + pinning
    .build();
