import SwiftUI

struct RootView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        TabView {
            SignView()
                .tabItem { Label("التوقيع", systemImage: "signature") }

            LibraryView()
                .tabItem { Label("المكتبة", systemImage: "square.stack.3d.up") }

            CertificatesView()
                .tabItem { Label("الشهادات", systemImage: "checkmark.seal") }

            CatalogView()
                .tabItem { Label("المتجر", systemImage: "bag") }
        }
        .task { await state.bootstrap() }
        .alert("خطأ", isPresented: errorBinding) {
            Button("حسنًا", role: .cancel) {}
        } message: {
            Text(state.errorMessage ?? "")
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { state.errorMessage != nil },
            set: { presented in
                if !presented { state.errorMessage = nil }
            }
        )
    }
}
