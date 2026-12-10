import Foundation
import SwiftData

/// 备忘（对齐 Android MemoEntity：title/content/imagePaths/createdAt/updatedAt）
@Model
final class Memo {
    var title: String = ""
    var content: String = ""
    @Attribute(.externalStorage) var imageData: Data?
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    /// V6 Phase 5 多标签（逗号分隔，加法字段，旧数据默认空）
    var tagsRaw: String = ""

    init(title: String, content: String, imageData: Data? = nil, createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.title = title
        self.content = content
        self.imageData = imageData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
