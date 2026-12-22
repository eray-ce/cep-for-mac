import AppKit
import CryptoKit
import Foundation
import SQLite3

/// ~/Library/Application Support/CEpim/ altında SQLite veritabanı ve yerel görsel önbelleğini yönetir.
/// Pinlenmemiş öğeleri maksimum 300 öğe ile sınırlar; pinli öğeler bu sınırdan muaftır.
final class DatabaseManager {
    static let shared = DatabaseManager()
    static let maxUnpinnedItems = 300

    private let dbQueue = DispatchQueue(label: "com.erayce.cepim.db", qos: .userInitiated)
    private var db: OpaquePointer?

    let appSupportDirectory: URL
    let imagesDirectory: URL
    private let databaseURL: URL

    private let thumbnailCache = NSCache<NSString, NSImage>()
    private let fullImageCache = NSCache<NSString, NSImage>()

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        self.appSupportDirectory = base.appendingPathComponent("CEpim", isDirectory: true)
        self.imagesDirectory = appSupportDirectory.appendingPathComponent("images", isDirectory: true)
        self.databaseURL = appSupportDirectory.appendingPathComponent("cepim.sqlite")

        thumbnailCache.countLimit = 80
        fullImageCache.countLimit = 12

        createDirectoriesIfNeeded()
        openDatabase()
        createSchemaIfNeeded()
    }

    private func createDirectoriesIfNeeded() {
        let fm = FileManager.default
        try? fm.createDirectory(at: appSupportDirectory, withIntermediateDirectories: true)
        try? fm.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
    }

    private func openDatabase() {
        if sqlite3_open(databaseURL.path, &db) != SQLITE_OK {
            NSLog("CEpim: SQLite açılamadı: %s", sqlite3_errmsg(db))
            return
        }
        execSQL("PRAGMA journal_mode = WAL;")
        execSQL("PRAGMA synchronous = NORMAL;")
    }

    private func createSchemaIfNeeded() {
        let sql = """
        CREATE TABLE IF NOT EXISTS items (
            id TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            text_content TEXT,
            image_filename TEXT,
            image_width INTEGER,
            image_height INTEGER,
            byte_size INTEGER NOT NULL DEFAULT 0,
            source_app_name TEXT NOT NULL DEFAULT '',
            source_app_bundle_id TEXT,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL,
            is_pinned INTEGER NOT NULL DEFAULT 0,
            pin_order INTEGER NOT NULL DEFAULT 0,
            custom_title TEXT,
            content_hash TEXT NOT NULL,
            shortcut_key TEXT,
            shortcut_modifiers INTEGER,
            shortcut_keycode INTEGER
        );
        CREATE INDEX IF NOT EXISTS idx_items_updated ON items(updated_at DESC);
        CREATE INDEX IF NOT EXISTS idx_items_hash ON items(content_hash);
        CREATE INDEX IF NOT EXISTS idx_items_pinned ON items(is_pinned, pin_order);

        CREATE TABLE IF NOT EXISTS snippets (
            id TEXT PRIMARY KEY,
            keyword TEXT NOT NULL UNIQUE,
            title TEXT NOT NULL,
            content TEXT NOT NULL,
            is_enabled INTEGER NOT NULL DEFAULT 1,
            created_at REAL NOT NULL
        );
        """
        execSQL(sql)

        // Eski veritabanı için güvenli kolon ekleme (zaten varsa hata sessizce yutulur)
        var errMsg: UnsafeMutablePointer<CChar>?
        if sqlite3_exec(db, "ALTER TABLE items ADD COLUMN shortcut_keycode INTEGER;", nil, nil, &errMsg) != SQLITE_OK {
            if let errMsg = errMsg { sqlite3_free(errMsg) }
        }
    }

    @discardableResult
    private func execSQL(_ sql: String) -> Bool {
        var errMsg: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, sql, nil, nil, &errMsg)
        if rc != SQLITE_OK {
            if let errMsg = errMsg {
                NSLog("CEpim SQLite hatası: %s", errMsg)
                sqlite3_free(errMsg)
            }
            return false
        }
        return true
    }

    // MARK: - Görsel Dosyaları
    func saveImageData(_ pngData: Data, id: String) -> String? {
        let filename = "\(id).png"
        let url = imagesDirectory.appendingPathComponent(filename)
        do {
            try pngData.write(to: url, options: .atomic)
            return filename
        } catch {
            NSLog("CEpim: Görsel kaydedilemedi: %@", error.localizedDescription)
            return nil
        }
    }

    func imageURL(for filename: String) -> URL {
        imagesDirectory.appendingPathComponent(filename)
    }

    func loadThumbnail(for filename: String, maxDimension: CGFloat = 220) -> NSImage? {
        let key = filename as NSString
        if let cached = thumbnailCache.object(forKey: key) {
            return cached
        }
        let url = imageURL(for: filename)
        guard let original = NSImage(contentsOf: url) else { return nil }

        let size = original.size
        guard size.width > 0, size.height > 0 else { return original }

        let scale = min(1.0, maxDimension / max(size.width, size.height))
        let targetSize = NSSize(width: max(1, round(size.width * scale)), height: max(1, round(size.height * scale)))

        let thumb = NSImage(size: targetSize)
        thumb.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        original.draw(in: NSRect(origin: .zero, size: targetSize), from: NSRect(origin: .zero, size: size), operation: .copy, fraction: 1.0)
        thumb.unlockFocus()

        thumbnailCache.setObject(thumb, forKey: key)
        return thumb
    }

    func loadFullImage(for filename: String) -> NSImage? {
        let key = filename as NSString
        if let cached = fullImageCache.object(forKey: key) {
            return cached
        }
        let url = imageURL(for: filename)
        guard let image = NSImage(contentsOf: url) else { return nil }
        fullImageCache.setObject(image, forKey: key)
        return image
    }

    private func deleteImageFile(_ filename: String?) {
        guard let filename = filename, !filename.isEmpty else { return }
        let url = imageURL(for: filename)
        try? FileManager.default.removeItem(at: url)
        thumbnailCache.removeObject(forKey: filename as NSString)
        fullImageCache.removeObject(forKey: filename as NSString)
    }

    // MARK: - Pano Öğeleri CRUD
    func fetchAllItems() -> [ClipboardItem] {
        dbQueue.sync {
            var results: [ClipboardItem] = []
            let sql = """
            SELECT id, kind, text_content, image_filename, image_width, image_height,
                   byte_size, source_app_name, source_app_bundle_id, created_at, updated_at,
                   is_pinned, pin_order, custom_title, content_hash,
                   shortcut_key, shortcut_modifiers, shortcut_keycode
            FROM items
            ORDER BY updated_at DESC;
            """
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }

            while sqlite3_step(stmt) == SQLITE_ROW {
                if let item = decodeItemRow(stmt) {
                    results.append(item)
                }
            }
            return results
        }
    }

    func upsertItem(_ item: ClipboardItem) -> ClipboardItem {
        dbQueue.sync {
            if let existing = findByHashLocked(item.contentHash) {
                let now = Date()
                let sql = "UPDATE items SET updated_at = ?, source_app_name = ?, source_app_bundle_id = ? WHERE id = ?;"
                var stmt: OpaquePointer?
                if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                    sqlite3_bind_double(stmt, 1, now.timeIntervalSince1970)
                    bindText(stmt, 2, item.sourceAppName)
                    bindOptionalText(stmt, 3, item.sourceAppBundleId)
                    bindText(stmt, 4, existing.id)
                    sqlite3_step(stmt)
                    sqlite3_finalize(stmt)
                }
                if let newFile = item.imageFilename, newFile != existing.imageFilename {
                    deleteImageFile(newFile)
                }
                var updated = existing
                updated.updatedAt = now
                updated.sourceAppName = item.sourceAppName
                updated.sourceAppBundleId = item.sourceAppBundleId
                return updated
            }

            let sql = """
            INSERT INTO items (
                id, kind, text_content, image_filename, image_width, image_height,
                byte_size, source_app_name, source_app_bundle_id, created_at, updated_at,
                is_pinned, pin_order, custom_title, content_hash,
                shortcut_key, shortcut_modifiers, shortcut_keycode
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                bindText(stmt, 1, item.id)
                bindText(stmt, 2, item.kind.rawValue)
                bindOptionalText(stmt, 3, item.textContent)
                bindOptionalText(stmt, 4, item.imageFilename)
                bindOptionalInt(stmt, 5, item.imageWidth)
                bindOptionalInt(stmt, 6, item.imageHeight)
                sqlite3_bind_int(stmt, 7, Int32(item.byteSize))
                bindText(stmt, 8, item.sourceAppName)
                bindOptionalText(stmt, 9, item.sourceAppBundleId)
                sqlite3_bind_double(stmt, 10, item.createdAt.timeIntervalSince1970)
                sqlite3_bind_double(stmt, 11, item.updatedAt.timeIntervalSince1970)
                sqlite3_bind_int(stmt, 12, item.isPinned ? 1 : 0)
                sqlite3_bind_int(stmt, 13, Int32(item.pinOrder))
                bindOptionalText(stmt, 14, item.customTitle)
                bindText(stmt, 15, item.contentHash)
                bindOptionalText(stmt, 16, item.shortcutKey)
                bindOptionalInt(stmt, 17, item.shortcutModifiers)
                bindOptionalInt(stmt, 18, item.shortcutKeyCode)
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }

            pruneExcessItemsLocked()
            return item
        }
    }

    func createQuicklink(
        title: String,
        target: String,
        shortcutKey: String?,
        shortcutModifiers: Int?,
        shortcutKeyCode: Int?
    ) -> ClipboardItem {
        dbQueue.sync {
            let now = Date()
            let id = UUID().uuidString
            let order = maxPinOrderLocked() + 1
            let digest = SHA256.hash(data: Data("ql:\(id):\(target)".utf8)).map { String(format: "%02x", $0) }.joined()
            let item = ClipboardItem(
                id: id,
                kind: .quicklink,
                textContent: target,
                imageFilename: nil,
                imageWidth: nil,
                imageHeight: nil,
                byteSize: target.utf8.count,
                sourceAppName: "Quicklink",
                sourceAppBundleId: nil,
                createdAt: now,
                updatedAt: now,
                isPinned: true,
                pinOrder: order,
                customTitle: title.isEmpty ? nil : title,
                contentHash: "ql:\(digest)",
                shortcutKey: shortcutKey,
                shortcutModifiers: shortcutModifiers,
                shortcutKeyCode: shortcutKeyCode
            )

            let sql = """
            INSERT INTO items (
                id, kind, text_content, image_filename, image_width, image_height,
                byte_size, source_app_name, source_app_bundle_id, created_at, updated_at,
                is_pinned, pin_order, custom_title, content_hash,
                shortcut_key, shortcut_modifiers, shortcut_keycode
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
            """
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                bindText(stmt, 1, item.id)
                bindText(stmt, 2, item.kind.rawValue)
                bindOptionalText(stmt, 3, item.textContent)
                bindOptionalText(stmt, 4, nil)
                bindOptionalInt(stmt, 5, nil)
                bindOptionalInt(stmt, 6, nil)
                sqlite3_bind_int(stmt, 7, Int32(item.byteSize))
                bindText(stmt, 8, item.sourceAppName)
                bindOptionalText(stmt, 9, nil)
                sqlite3_bind_double(stmt, 10, item.createdAt.timeIntervalSince1970)
                sqlite3_bind_double(stmt, 11, item.updatedAt.timeIntervalSince1970)
                sqlite3_bind_int(stmt, 12, 1)
                sqlite3_bind_int(stmt, 13, Int32(order))
                bindOptionalText(stmt, 14, item.customTitle)
                bindText(stmt, 15, item.contentHash)
                bindOptionalText(stmt, 16, item.shortcutKey)
                bindOptionalInt(stmt, 17, item.shortcutModifiers)
                bindOptionalInt(stmt, 18, item.shortcutKeyCode)
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
            return item
        }
    }

    func convertToQuicklink(id: String) {
        dbQueue.sync {
            let nextOrder = maxPinOrderLocked() + 1
            let sql = "UPDATE items SET kind = 'quicklink', is_pinned = 1, pin_order = CASE WHEN is_pinned = 1 THEN pin_order ELSE ? END, source_app_name = 'Quicklink' WHERE id = ?;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int(stmt, 1, Int32(nextOrder))
                bindText(stmt, 2, id)
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
        }
    }

    func updatePinMetadata(
        id: String,
        customTitle: String?,
        textContent: String?,
        shortcutKey: String?,
        shortcutModifiers: Int?,
        shortcutKeyCode: Int?
    ) {
        dbQueue.sync {
            let cleanedTitle = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
            let finalTitle = (cleanedTitle?.isEmpty ?? true) ? nil : cleanedTitle

            if let text = textContent {
                let sql = """
                UPDATE items
                SET custom_title = ?, text_content = ?, shortcut_key = ?, shortcut_modifiers = ?, shortcut_keycode = ?
                WHERE id = ?;
                """
                var stmt: OpaquePointer?
                if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                    bindOptionalText(stmt, 1, finalTitle)
                    bindText(stmt, 2, text)
                    bindOptionalText(stmt, 3, shortcutKey)
                    bindOptionalInt(stmt, 4, shortcutModifiers)
                    bindOptionalInt(stmt, 5, shortcutKeyCode)
                    bindText(stmt, 6, id)
                    sqlite3_step(stmt)
                    sqlite3_finalize(stmt)
                }
            } else {
                let sql = """
                UPDATE items
                SET custom_title = ?, shortcut_key = ?, shortcut_modifiers = ?, shortcut_keycode = ?
                WHERE id = ?;
                """
                var stmt: OpaquePointer?
                if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                    bindOptionalText(stmt, 1, finalTitle)
                    bindOptionalText(stmt, 2, shortcutKey)
                    bindOptionalInt(stmt, 3, shortcutModifiers)
                    bindOptionalInt(stmt, 4, shortcutKeyCode)
                    bindText(stmt, 5, id)
                    sqlite3_step(stmt)
                    sqlite3_finalize(stmt)
                }
            }
        }
    }

    func touchItem(id: String) {
        dbQueue.sync {
            let sql = "UPDATE items SET updated_at = ? WHERE id = ?;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_double(stmt, 1, Date().timeIntervalSince1970)
                bindText(stmt, 2, id)
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
        }
    }

    func setPinned(id: String, isPinned: Bool) {
        dbQueue.sync {
            let nextOrder = isPinned ? (maxPinOrderLocked() + 1) : 0
            // Pinden çıkarıldığında özel global kısayolunu temizle
            let sql = isPinned
                ? "UPDATE items SET is_pinned = 1, pin_order = ? WHERE id = ?;"
                : "UPDATE items SET is_pinned = 0, pin_order = 0, shortcut_key = NULL, shortcut_modifiers = NULL, shortcut_keycode = NULL WHERE id = ?;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                if isPinned {
                    sqlite3_bind_int(stmt, 1, Int32(nextOrder))
                    bindText(stmt, 2, id)
                } else {
                    bindText(stmt, 1, id)
                }
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
            if !isPinned {
                pruneExcessItemsLocked()
            }
        }
    }

    func deleteItem(id: String) {
        dbQueue.sync {
            var filenameToDelete: String?
            let query = "SELECT image_filename FROM items WHERE id = ? LIMIT 1;"
            var qStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, query, -1, &qStmt, nil) == SQLITE_OK {
                bindText(qStmt, 1, id)
                if sqlite3_step(qStmt) == SQLITE_ROW {
                    filenameToDelete = optionalText(qStmt, 0)
                }
                sqlite3_finalize(qStmt)
            }

            let del = "DELETE FROM items WHERE id = ?;"
            var dStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, del, -1, &dStmt, nil) == SQLITE_OK {
                bindText(dStmt, 1, id)
                sqlite3_step(dStmt)
                sqlite3_finalize(dStmt)
            }
            deleteImageFile(filenameToDelete)
        }
    }

    func clearUnpinnedHistory() {
        dbQueue.sync {
            let selectSQL = "SELECT image_filename FROM items WHERE is_pinned = 0 AND image_filename IS NOT NULL;"
            var stmt: OpaquePointer?
            var files: [String] = []
            if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
                while sqlite3_step(stmt) == SQLITE_ROW {
                    if let f = optionalText(stmt, 0) {
                        files.append(f)
                    }
                }
                sqlite3_finalize(stmt)
            }
            execSQL("DELETE FROM items WHERE is_pinned = 0;")
            for f in files {
                deleteImageFile(f)
            }
        }
    }

    // MARK: - Snippets CRUD
    func fetchAllSnippets() -> [SnippetItem] {
        dbQueue.sync {
            var list: [SnippetItem] = []
            let sql = "SELECT id, keyword, title, content, is_enabled, created_at FROM snippets ORDER BY created_at DESC;"
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }

            while sqlite3_step(stmt) == SQLITE_ROW {
                if let id = optionalText(stmt, 0),
                   let keyword = optionalText(stmt, 1),
                   let title = optionalText(stmt, 2),
                   let content = optionalText(stmt, 3) {
                    list.append(SnippetItem(
                        id: id,
                        keyword: keyword,
                        title: title,
                        content: content,
                        isEnabled: sqlite3_column_int(stmt, 4) != 0,
                        createdAt: Date(timeIntervalSince1970: sqlite3_column_double(stmt, 5))
                    ))
                }
            }
            return list
        }
    }

    func saveSnippet(_ snippet: SnippetItem) {
        dbQueue.sync {
            let sql = """
            INSERT INTO snippets (id, keyword, title, content, is_enabled, created_at)
            VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                keyword = excluded.keyword,
                title = excluded.title,
                content = excluded.content,
                is_enabled = excluded.is_enabled;
            """
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                bindText(stmt, 1, snippet.id)
                bindText(stmt, 2, snippet.keyword)
                bindText(stmt, 3, snippet.title)
                bindText(stmt, 4, snippet.content)
                sqlite3_bind_int(stmt, 5, snippet.isEnabled ? 1 : 0)
                sqlite3_bind_double(stmt, 6, snippet.createdAt.timeIntervalSince1970)
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
        }
    }

    func toggleSnippet(id: String, isEnabled: Bool) {
        dbQueue.sync {
            let sql = "UPDATE snippets SET is_enabled = ? WHERE id = ?;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                sqlite3_bind_int(stmt, 1, isEnabled ? 1 : 0)
                bindText(stmt, 2, id)
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
        }
    }

    func deleteSnippet(id: String) {
        dbQueue.sync {
            let sql = "DELETE FROM snippets WHERE id = ?;"
            var stmt: OpaquePointer?
            if sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK {
                bindText(stmt, 1, id)
                sqlite3_step(stmt)
                sqlite3_finalize(stmt)
            }
        }
    }

    // MARK: - Temizlik & Yardımcılar
    private func pruneExcessItemsLocked() {
        let selectSQL = """
        SELECT id, image_filename FROM items
        WHERE is_pinned = 0
        ORDER BY updated_at DESC
        LIMIT -1 OFFSET \(Self.maxUnpinnedItems);
        """
        var stmt: OpaquePointer?
        var toRemove: [(id: String, file: String?)] = []
        if sqlite3_prepare_v2(db, selectSQL, -1, &stmt, nil) == SQLITE_OK {
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let id = optionalText(stmt, 0) {
                    toRemove.append((id, optionalText(stmt, 1)))
                }
            }
            sqlite3_finalize(stmt)
        }

        for entry in toRemove {
            let del = "DELETE FROM items WHERE id = ?;"
            var dStmt: OpaquePointer?
            if sqlite3_prepare_v2(db, del, -1, &dStmt, nil) == SQLITE_OK {
                bindText(dStmt, 1, entry.id)
                sqlite3_step(dStmt)
                sqlite3_finalize(dStmt)
            }
            deleteImageFile(entry.file)
        }
    }

    private func findByHashLocked(_ hash: String) -> ClipboardItem? {
        let sql = """
        SELECT id, kind, text_content, image_filename, image_width, image_height,
               byte_size, source_app_name, source_app_bundle_id, created_at, updated_at,
               is_pinned, pin_order, custom_title, content_hash,
               shortcut_key, shortcut_modifiers, shortcut_keycode
        FROM items WHERE content_hash = ? LIMIT 1;
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        bindText(stmt, 1, hash)
        guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
        return decodeItemRow(stmt)
    }

    private func maxPinOrderLocked() -> Int {
        let sql = "SELECT COALESCE(MAX(pin_order), 0) FROM items WHERE is_pinned = 1;"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return 0 }
        defer { sqlite3_finalize(stmt) }
        if sqlite3_step(stmt) == SQLITE_ROW {
            return Int(sqlite3_column_int(stmt, 0))
        }
        return 0
    }

    private let transientDestructor = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private func bindText(_ stmt: OpaquePointer?, _ idx: Int32, _ value: String) {
        sqlite3_bind_text(stmt, idx, value, -1, transientDestructor)
    }

    private func bindOptionalText(_ stmt: OpaquePointer?, _ idx: Int32, _ value: String?) {
        if let value = value {
            sqlite3_bind_text(stmt, idx, value, -1, transientDestructor)
        } else {
            sqlite3_bind_null(stmt, idx)
        }
    }

    private func bindOptionalInt(_ stmt: OpaquePointer?, _ idx: Int32, _ value: Int?) {
        if let value = value {
            sqlite3_bind_int(stmt, idx, Int32(value))
        } else {
            sqlite3_bind_null(stmt, idx)
        }
    }

    private func optionalText(_ stmt: OpaquePointer?, _ col: Int32) -> String? {
        guard sqlite3_column_type(stmt, col) != SQLITE_NULL,
              let cStr = sqlite3_column_text(stmt, col) else { return nil }
        return String(cString: cStr)
    }

    private func optionalInt(_ stmt: OpaquePointer?, _ col: Int32) -> Int? {
        guard sqlite3_column_type(stmt, col) != SQLITE_NULL else { return nil }
        return Int(sqlite3_column_int(stmt, col))
    }

    private func decodeItemRow(_ stmt: OpaquePointer?) -> ClipboardItem? {
        guard let id = optionalText(stmt, 0),
              let kindRaw = optionalText(stmt, 1),
              let kind = ClipboardItemKind(rawValue: kindRaw),
              let hash = optionalText(stmt, 14) else {
            return nil
        }

        return ClipboardItem(
            id: id,
            kind: kind,
            textContent: optionalText(stmt, 2),
            imageFilename: optionalText(stmt, 3),
            imageWidth: optionalInt(stmt, 4),
            imageHeight: optionalInt(stmt, 5),
            byteSize: Int(sqlite3_column_int(stmt, 6)),
            sourceAppName: optionalText(stmt, 7) ?? "",
            sourceAppBundleId: optionalText(stmt, 8),
            createdAt: Date(timeIntervalSince1970: sqlite3_column_double(stmt, 9)),
            updatedAt: Date(timeIntervalSince1970: sqlite3_column_double(stmt, 10)),
            isPinned: sqlite3_column_int(stmt, 11) != 0,
            pinOrder: Int(sqlite3_column_int(stmt, 12)),
            customTitle: optionalText(stmt, 13),
            contentHash: hash,
            shortcutKey: optionalText(stmt, 15),
            shortcutModifiers: optionalInt(stmt, 16),
            shortcutKeyCode: optionalInt(stmt, 17)
        )
    }

    deinit {
        if let db = db {
            sqlite3_close(db)
        }
    }
}
