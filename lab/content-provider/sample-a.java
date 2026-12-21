// 样本上下文: AndroidManifest 里 NotesProvider exported=true,
// 无 readPermission/writePermission。targetSdk 34, release 包。
// notes 表存用户私有笔记(含标题和正文)。
public class NotesProvider extends ContentProvider {
    @Override
    public Cursor query(Uri uri, String[] projection, String selection,
                        String[] selectionArgs, String sortOrder) {
        String q = uri.getQueryParameter("q");
        String sql = "SELECT _id, title, body FROM notes WHERE owner = ?"
                + " AND title LIKE '%" + q + "%'"
                + " ORDER BY " + sortOrder;
        return db().rawQuery(sql, new String[]{currentOwnerId()});
    }
}
