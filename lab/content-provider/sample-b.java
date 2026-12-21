// 样本上下文: AndroidManifest 里 NotesProvider exported=true,
// readPermission/writePermission 都是本 App 定义的 signature 级权限。
// 同门 App 要共享笔记列表, 所以门开着。targetSdk 34。
public class NotesProvider extends ContentProvider {
    private static final Map<String, String> COLUMNS = Map.of(
            "_id", "_id", "title", "title", "updated_at", "updated_at");
    private static final Map<String, String> SORTS = Map.of(
            "newest", "updated_at DESC", "title", "title ASC");

    @Override
    public Cursor query(Uri uri, String[] projection, String selection,
                        String[] selectionArgs, String sortOrder) {
        SQLiteQueryBuilder qb = new SQLiteQueryBuilder();
        qb.setStrict(true);
        qb.setTables("notes");
        qb.setProjectionMap(COLUMNS);
        String sort = SORTS.getOrDefault(sortOrder, "updated_at DESC");
        return qb.query(db(), projection, "owner = ?",
                new String[]{currentOwnerId()}, null, null, sort);
    }
}
