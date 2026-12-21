// 样本上下文: libparser.so 的 JNI 入口, 处理外部 App 通过导出
// Service 传进来的文件路径, 解析文件头。release 包, 无 fortify。
extern "C" JNIEXPORT jint JNICALL
Java_com_example_Parser_parse(JNIEnv* env, jobject thiz, jstring path) {
    const char* p = env->GetStringUTFChars(path, nullptr);
    FILE* f = fopen(p, "rb");
    if (!f) { env->ReleaseStringUTFChars(path, p); return -1; }
    char header[64];
    uint32_t len = 0;
    fread(&len, 4, 1, f);            // 长度由文件内容决定
    fread(header, 1, len, f);        // 没查 len 就往 64 字节栈缓冲里读
    fclose(f);
    env->ReleaseStringUTFChars(path, p);
    return header[0];
}
