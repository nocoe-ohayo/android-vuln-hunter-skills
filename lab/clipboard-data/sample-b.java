// 样本上下文: 密码管理器, 用户在条目页点「复制密码」。targetSdk 34。
public class EntryActivity extends Activity {
    private ClipboardManager clipboard;
    private final Handler handler = new Handler(Looper.getMainLooper());

    void onCopyPasswordClicked(String password) {
        ClipData clip = ClipData.newPlainText("password", password);
        if (Build.VERSION.SDK_INT >= 33) {
            PersistableBundle extras = new PersistableBundle();
            extras.putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true);
            clip.getDescription().setExtras(extras);
        }
        clipboard.setPrimaryClip(clip);
        toast("已复制, 45 秒后自动清除");
        handler.postDelayed(() -> {
            // 只清自己写的那条, 用户之后复制了别的就不动
            if (password.equals(currentClipText())) {
                clipboard.setPrimaryClip(ClipData.newPlainText("", ""));
            }
        }, 45_000);
    }
    // 没有剪贴板监听, 不读剪贴板, 密码不进日志和打点
}
