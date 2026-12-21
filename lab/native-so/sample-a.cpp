// 样本上下文: libparser.so 的 JNI 入口, 只处理本 App 私有目录里
// 自己生成的缓存文件。release 包, 开了 -D_FORTIFY_SOURCE=2 和 stack canary。
extern "C" JNIEXPORT jint JNICALL
Java_com_example_Parser_parse(JNIEnv* env, jobject thiz, jstring path) {
    const char* p = env->GetStringUTFChars(path, nullptr);
    FILE* f = fopen(p, "rb");
    if (!f) { env->ReleaseStringUTFChars(path, p); return -1; }
    char header[64];
    uint32_t len;
    if (fread(&len, 4, 1, f) != 1 || len == 0 || len > sizeof(header)) {
        fclose(f);
        env->ReleaseStringUTFChars(path, p);
        return -1;                   // 长度先验再读
    }
    size_t got = fread(header, 1, len, f);
    fclose(f);
    env->ReleaseStringUTFChars(path, p);
    return got == len ? header[0] : -1;
}
