import SwiftUI

struct CatalogView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(CatalogData.openSource) { item in
                        CatalogRow(item: item)
                    }
                } header: {
                    Text("مشاريع مفتوحة المصدر")
                } footer: {
                    Text("روابط رسمية لصفحات المشاريع. احترم رخصة كل مشروع.")
                }

                Section {
                    ForEach(CatalogData.official) { item in
                        CatalogRow(item: item)
                    }
                } header: {
                    Text("تطبيقات التواصل — الروابط الرسمية")
                } footer: {
                    Text("هذه روابط لصفحات App Store الرسمية فقط. لا يوزّع التطبيق أي نسخ معدّلة من تطبيقات الغير.")
                }
            }
            .navigationTitle("المتجر")
        }
    }
}

private struct CatalogRow: View {
    let item: CatalogItem

    var body: some View {
        Link(destination: item.url) {
            HStack(spacing: 12) {
                Image(systemName: item.symbol)
                    .font(.title3)
                    .frame(width: 36, height: 36)
                    .background(Color.accentColor.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(item.name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        if let license = item.license {
                            Text(license)
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Image(systemName: "arrow.up.forward.app")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)
        }
    }
}
