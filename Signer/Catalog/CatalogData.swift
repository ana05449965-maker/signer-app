import Foundation

/// Curated catalog shown in the "المتجر" tab.
///
/// Policy: only open-source projects (linked to their official pages) and official
/// App Store listings. No modified / repackaged builds of third-party apps.
enum CatalogData {

    static let openSource: [CatalogItem] = [
        CatalogItem(
            id: "sidestore",
            name: "SideStore",
            subtitle: "متجر جانبي مفتوح المصدر مع تحديث على الجهاز",
            kind: .openSource,
            license: "AGPL-3.0",
            url: URL(string: "https://github.com/SideStore/SideStore")!,
            symbol: "arrow.triangle.2.circlepath"
        ),
        CatalogItem(
            id: "feather",
            name: "Feather",
            subtitle: "مدير وتوقيع تطبيقات على الجهاز",
            kind: .openSource,
            license: "GPL-3.0",
            url: URL(string: "https://github.com/claration/feather")!,
            symbol: "wind"
        ),
        CatalogItem(
            id: "zsign",
            name: "zsign",
            subtitle: "محرك التوقيع المستخدم في هذا التطبيق",
            kind: .openSource,
            license: "MIT",
            url: URL(string: "https://github.com/zhlynn/zsign")!,
            symbol: "signature"
        ),
        CatalogItem(
            id: "kodi",
            name: "Kodi",
            subtitle: "مركز وسائط مفتوح المصدر",
            kind: .openSource,
            license: "GPL-2.0",
            url: URL(string: "https://kodi.tv/download/ios")!,
            symbol: "play.tv"
        ),
        CatalogItem(
            id: "vlc",
            name: "VLC",
            subtitle: "مشغّل وسائط مفتوح المصدر",
            kind: .openSource,
            license: "GPL-2.0",
            url: URL(string: "https://www.videolan.org/vlc/download-ios.html")!,
            symbol: "play.circle"
        ),
        CatalogItem(
            id: "retroarch",
            name: "RetroArch",
            subtitle: "واجهة محاكيات الألعاب",
            kind: .openSource,
            license: "GPL-3.0",
            url: URL(string: "https://www.retroarch.com/index.php?page=platforms")!,
            symbol: "gamecontroller"
        )
    ]

    static let official: [CatalogItem] = [
        CatalogItem(
            id: "whatsapp",
            name: "WhatsApp",
            subtitle: "النسخة الرسمية من App Store",
            kind: .official,
            license: nil,
            url: URL(string: "https://apps.apple.com/app/id310633997")!,
            symbol: "message"
        ),
        CatalogItem(
            id: "instagram",
            name: "Instagram",
            subtitle: "النسخة الرسمية من App Store",
            kind: .official,
            license: nil,
            url: URL(string: "https://apps.apple.com/app/id389801252")!,
            symbol: "camera"
        ),
        CatalogItem(
            id: "snapchat",
            name: "Snapchat",
            subtitle: "النسخة الرسمية من App Store",
            kind: .official,
            license: nil,
            url: URL(string: "https://apps.apple.com/app/id447188370")!,
            symbol: "bolt.fill"
        ),
        CatalogItem(
            id: "tiktok",
            name: "TikTok",
            subtitle: "النسخة الرسمية من App Store",
            kind: .official,
            license: nil,
            url: URL(string: "https://apps.apple.com/app/id835599320")!,
            symbol: "music.note"
        ),
        CatalogItem(
            id: "x",
            name: "X",
            subtitle: "النسخة الرسمية من App Store",
            kind: .official,
            license: nil,
            url: URL(string: "https://apps.apple.com/app/id333903271")!,
            symbol: "at"
        )
    ]
}
