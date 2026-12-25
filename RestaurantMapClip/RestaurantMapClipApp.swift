//
//  RestaurantMapClipApp.swift
//  RestaurantMapClip
//
//  친구가 보낸 링크를 누르면 앱 없이 열린다. 친구의 내 이름을 건 맛집을 지도에서 보고, 한 곳씩 Apple 지도로 연다.
//  받은 목록은 담아 두었다가 앱을 받으면 그대로 뜬다 (→ ClipInvite.swift).
//

import StoreKit
import SwiftUI

@main
struct RestaurantMapClipApp: App {
    @State private var invite: ClipInvite?

    var body: some Scene {
        WindowGroup {
            ClipView(invite: invite)
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { open($0.webpageURL) }
                .onOpenURL { open($0) }
                #if DEBUG
                // 시뮬레이터 확인용: simctl 로 띄우면 링크가 활동으로 오지 않아 환경 변수에서 읽는다.
                .task { if invite == nil { open(ProcessInfo.processInfo.environment["_XCAppClipURL"].flatMap(URL.init(string:))) } }
                #endif
        }
    }

    private func open(_ url: URL?) {
        guard let found = ClipInvite(url: url) else { return }
        invite = found
        found.keepForApp()
    }
}

struct ClipView: View {
    let invite: ClipInvite?
    @State private var showsStore = false

    var body: some View {
        NavigationStack {
            if let invite {
                // 담은 곳은 앱 그룹에 남아, 앱을 받아 처음 열면 '가볼 곳' 에 들어가 있다.
                FriendPicksView(invite: invite, onSave: { showsStore = true })
            } else {
                ContentUnavailableView {
                    Label("친구의 맛집", systemImage: "fork.knife")
                } description: {
                    Text("친구가 보낸 링크로 열면 맛집이 여기 보여요")
                }
            }
        }
        .tint(Color.stamp)
        .safeAreaInset(edge: .bottom) {
            Button { showsStore = true } label: {
                Label("전체 앱 받기", systemImage: "arrow.down.circle.fill").fontWeight(.semibold).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
        .appStoreOverlay(isPresented: $showsStore) { SKOverlay.AppClipConfiguration(position: .bottom) }
    }
}
