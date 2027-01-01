import SwiftUI
import StoreKit
#if os(macOS)
import AppKit
#endif

// 아이폰에만 있는 화면 설정 — 맥에서는 뜻이 없거나 다른 모양이다. 화면 코드는 이 이름만 쓴다.

enum PlatformKeyboard { case numberPad, phonePad, url }

extension View {
    /// 작은 제목. 맥은 창 제목이 하나라 고를 것이 없다.
    @ViewBuilder func inlineNavigationTitle() -> some View {
        #if os(macOS)
        self
        #else
        navigationBarTitleDisplayMode(.inline)
        #endif
    }

    @ViewBuilder func largeNavigationTitle() -> some View {
        #if os(macOS)
        self
        #else
        navigationBarTitleDisplayMode(.large)
        #endif
    }

    /// 화면 키보드 모양. 맥은 실제 키보드라 그대로.
    @ViewBuilder func keyboard(_ kind: PlatformKeyboard) -> some View {
        #if os(iOS)
        switch kind {
        case .numberPad: keyboardType(.numberPad)
        case .phonePad: keyboardType(.phonePad)
        case .url: keyboardType(.URL)
        }
        #else
        self
        #endif
    }

    @ViewBuilder func noAutocapitalization() -> some View {
        #if os(macOS)
        self
        #else
        textInputAutocapitalization(.never)
        #endif
    }

    /// 화면을 가득 덮는 창 — 맥에는 없어서 시트로 띄운다.
    @ViewBuilder func coverSheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>, @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        #if os(macOS)
        sheet(item: item, content: content)
        #else
        fullScreenCover(item: item, content: content)
        #endif
    }

    /// 옆으로 넘기는 장. 맥에는 넘기는 탭이 없어 기본 모양으로 둔다.
    @ViewBuilder func pagedTabs(showsIndex: Bool) -> some View {
        #if os(macOS)
        self
        #else
        if showsIndex {
            tabViewStyle(.page(indexDisplayMode: .always))
                .indexViewStyle(.page(backgroundDisplayMode: .always))
        } else {
            tabViewStyle(.page(indexDisplayMode: .never))
        }
        #endif
    }
}

extension View {
    /// 구독 관리. 맥은 시트가 없어 App Store 의 구독 화면을 연다.
    @ViewBuilder func manageSubscriptions(isPresented: Binding<Bool>) -> some View {
        #if os(macOS)
        onChange(of: isPresented.wrappedValue) { _, shown in
            guard shown else { return }
            isPresented.wrappedValue = false
            if let url = URL(string: "https://apps.apple.com/account/subscriptions") { NSWorkspace.shared.open(url) }
        }
        #else
        manageSubscriptionsSheet(isPresented: isPresented)
        #endif
    }
}

extension View {
    /// 시트로 뜨는 화면. 맥은 시트가 내용 크기를 따라가 창보다 길어지거나 너무 작아진다 —
    /// 표준 폼 크기로 띄우고, 입력 칸은 아이폰처럼 묶음 모양으로.
    @ViewBuilder func platformSheet() -> some View {
        #if os(macOS)
        formStyle(.grouped)
            .presentationSizing(.form)
        #else
        self
        #endif
    }
}

// 맥의 시트는 아래쪽 단추 줄에 주된 단추를 하나만 그린다. `.primaryAction` 을 둘 두면 뒤의 것이 사라지고,
// 닫기 없이 그것만 두면 단추 줄이 통째로 없다. 그래서 시트로 여는 화면은 아래 두 자리만 쓴다.
extension ToolbarItemPlacement {
    /// 시트의 주된 단추 하나 (저장 · 완료 · 편집).
    static var sheetAction: ToolbarItemPlacement {
        #if os(macOS)
        .confirmationAction
        #else
        .primaryAction
        #endif
    }

    /// 주된 단추 옆의 다른 단추 (공유 · 카드).
    static var sheetSecondaryAction: ToolbarItemPlacement {
        #if os(macOS)
        .automatic
        #else
        .primaryAction
        #endif
    }
}

extension Color {
    #if os(macOS)
    static let systemBackground = Color(nsColor: .windowBackgroundColor)
    static let secondaryBackground = Color(nsColor: .controlBackgroundColor)
    static let tertiaryBackground = Color(nsColor: .underPageBackgroundColor)
    #else
    static let systemBackground = Color(uiColor: .systemBackground)
    static let secondaryBackground = Color(uiColor: .secondarySystemBackground)
    static let tertiaryBackground = Color(uiColor: .tertiarySystemBackground)
    #endif
}

#if !os(macOS)
/// 시스템 공유 창. `ShareLink` 가 창을 띄우지 못하는 자리(식당 상세의 공유 메뉴)에서 `.sheet` 로 띄운다.
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
#endif
