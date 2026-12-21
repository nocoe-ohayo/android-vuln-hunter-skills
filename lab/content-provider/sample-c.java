// 样本上下文: AndroidManifest 里 AttachProvider exported=true,
// grantUriPermissions=true, 无 readPermission。targetSdk 34。
// 设计意图是分享 files/attachments/ 下的附件给其他 App 看。
public class AttachProvider extends ContentProvider {
    @Override
    public ParcelFileDescriptor openFile(Uri uri, String mode) throws Exception {
        File base = new File(getContext().getFilesDir(), "attachments");
        File target = new File(base, uri.getPath());
        return ParcelFileDescriptor.open(target,
                ParcelFileDescriptor.parseMode(mode));
    }
}
