//
//  IPadMapSplit.swift
//  RestaurantMap
//
//  아이패드의 지도 탭: 왼쪽 사이드바에 내 식당, 오른쪽에 큰 지도.
//  여행이나 약속 장소를 고를 때 둘을 한 화면에 놓고 본다.
//
//  - 목록에서 고르면 지도가 그 핀으로 간다. 핀을 누르면 목록이 그 식당으로 간다.
//  - 고른 것을 한 번 더 누르면(목록이든 핀이든) 식당 자세히가 열린다.
//  - 좁은 창(Split View 로 나눠 쓸 때)이나 아이폰 · 비전 프로에서는 지금처럼 지도만 선다 (→ ContentView).
//

import SwiftUI
import SwiftData

struct IPadMapSplit: View {
    let restaurants: [Restaurant]
    let ranks: [PersistentIdentifier: Int]
    /// 지금 고른 식당. 목록과 지도가 함께 본다.
    @State private var focus: PersistentIdentifier?

    var body: some View {
        NavigationSplitView {
            IPadRestaurantSidebar(restaurants: restaurants, ranks: ranks, focus: $focus)
                .navigationSplitViewColumnWidth(min: 300, ideal: 360, max: 420)
        } detail: {
            MapView(restaurants: restaurants, ranks: ranks, focus: $focus)
        }
    }

    /// 아이패드의 넓은 창에서만 나눠 놓는다.
    /// 맥은 늘 넓은 창이라 늘 나눠 놓는다.
    static func fits(_ sizeClass: UserInterfaceSizeClass?) -> Bool {
        #if os(macOS)
        true
        #else
        UIDevice.current.userInterfaceIdiom == .pad && sizeClass == .regular
        #endif
    }
}

/// 사이드바: 가본 곳 · 가볼 곳.
private struct IPadRestaurantSidebar: View {
    let restaurants: [Restaurant]
    let ranks: [PersistentIdentifier: Int]
    @Binding var focus: PersistentIdentifier?
    @State private var detail: Restaurant?

    var body: some View {
        let shown = restaurants.filter { !$0.isGone }
        let visited = RestaurantSort.recent.sorted(shown.filter { !$0.isWishlist })
        let wishlist = RestaurantSort.recent.sorted(shown.filter(\.isWishlist))

        ScrollViewReader { proxy in
            List {
                Section {
                    if visited.isEmpty {
                        Text("아직 방문한 식당이 없습니다").foregroundStyle(.secondary)
                    } else {
                        rows(visited)
                    }
                } header: {
                    Label("가본 곳", systemImage: "checkmark.circle.fill")
                } footer: {
                    Text("한 번 누르면 지도에서 보여 주고, 한 번 더 누르면 자세히 열어요.")
                }

                Section {
                    if wishlist.isEmpty {
                        Text("아직 가보고 싶은 식당이 없습니다").foregroundStyle(.secondary)
                    } else {
                        rows(wishlist)
                    }
                } header: {
                    Label("가볼 곳", systemImage: "star.circle.fill")
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("식당 목록")
            .onChange(of: focus) { _, id in
                guard let id else { return }
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .sheet(item: $detail) { restaurant in
            // 시트 안에서 식당을 지우면 내려가는 동안에도 다시 그려진다 — 지워진 식당은 읽지 않는다
            if !restaurant.isGone {
                NavigationStack { RestaurantDetailView(restaurant: restaurant) }
            }
        }
    }

    private func rows(_ list: [Restaurant]) -> some View {
        ForEach(list) { restaurant in
            let id = restaurant.persistentModelID
            RestaurantRow(restaurant: restaurant, rank: ranks[id])
                .contentShape(Rectangle())
                .accessibleTap {
                    if focus == id { detail = restaurant } else { focus = id }
                }
                .accessibilityAddTraits(focus == id ? .isSelected : [])
                .listRowBackground(focus == id ? Color.accentColor.opacity(0.18) : nil)
                .id(id)
        }
    }
}
