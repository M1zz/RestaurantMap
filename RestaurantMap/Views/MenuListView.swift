import SwiftUI
import SwiftData
import LeeoKit

struct MenuListView: View {
    @Environment(\.modelContext) private var modelContext
    let restaurant: Restaurant

    @State private var showingAddMenu = false
    @State private var selectedMenu: MenuItem?

    var sortedMenus: [MenuItem] {
        // 지우기로 표시된 메뉴는 저장 전까지 관계에 남아 있을 수 있다 — 줄로 그리지 않는다
        (restaurant.menus ?? []).filter { !$0.isDeleted }.sorted { menu1, menu2 in
            // 대표 메뉴가 먼저
            if menu1.isSignature != menu2.isSignature {
                return menu1.isSignature
            }
            // 주문 횟수가 많은 순
            if menu1.orderCount != menu2.orderCount {
                return menu1.orderCount > menu2.orderCount
            }
            // 이름 순
            return menu1.name < menu2.name
        }
    }

    var body: some View {
        // 식당이 지워진 뒤에도 이 화면이 한 박자 남아 다시 그려질 수 있다
        if restaurant.isGone {
            Color.clear
        } else {
            content
        }
    }

    private var content: some View {
        List {
            if sortedMenus.isEmpty {
                Section {
                    VStack(spacing: 16) {
                        Image(systemName: "fork.knife.circle")
                            .font(.system(size: 60))
                            .foregroundStyle(.gray.opacity(0.5))

                        Text("등록된 메뉴가 없습니다")
                            .font(.headline)
                            .foregroundStyle(.secondary)

                        Button {
                            showingAddMenu = true
                        } label: {
                            HStack {
                                Image(systemName: "plus.circle.fill")
                                Text("첫 메뉴 추가하기")
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(.stamp)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                }
            } else {
                // 다음에 와서 고르기 좋게: 또 시킬 메뉴가 맨 위, 안 시킬 메뉴가 맨 아래
                menuSection("또 시킬래요", sortedMenus.filter { $0.wouldOrderAgain == true })
                menuSection("메뉴", sortedMenus.filter { $0.wouldOrderAgain == nil })
                menuSection("다음엔 안 시킬래요", sortedMenus.filter { $0.wouldOrderAgain == false })
            }

            let eaten = restaurant.eatenOffMenu
            if !eaten.isEmpty {
                Section("먹었지만 메뉴판에 없는 메뉴") {
                    ForEach(eaten, id: \.self) { name in
                        Button {
                            restaurant.addEatenMenu(name, in: modelContext)
                            modelContext.saveNow()
                        } label: {
                            HStack {
                                Text(verbatim: name).foregroundStyle(.ink)
                                Spacer()
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(.stampText)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityHint(Text("메뉴판에 넣기"))
                    }
                }
            }
        }
        // 피사계 심도: 메뉴 추가 · 메뉴 자세히 시트가 뜬 동안 메뉴판이 뒤로 물러난다
        .leeoDepth(showingAddMenu || selectedMenu != nil)
        .toolbar {
            if !sortedMenus.isEmpty {
                ToolbarItem(placement: .sheetAction) {
                    Button("메뉴 추가", systemImage: "plus") { showingAddMenu = true }
                }
            }
        }
        .paperBackground()
        .navigationTitle(String(localized: "\(restaurant.name)의 메뉴"))
        .inlineNavigationTitle()
        .sheet(isPresented: $showingAddMenu) {
            AddMenuView(restaurant: restaurant)
        }
        .sheet(item: $selectedMenu) { menu in
            MenuDetailView(menuItem: menu)
        }
    }

    @ViewBuilder
    private func menuSection(_ title: LocalizedStringKey, _ menus: [MenuItem]) -> some View {
        if !menus.isEmpty {
            Section(title) {
                ForEach(menus) { menu in
                    Button { selectedMenu = menu } label: { MenuRowView(menuItem: menu) }
                        .buttonStyle(.plain)
                }
                .onDelete { offsets in
                    for index in offsets where index < menus.count {
                        if selectedMenu === menus[index] { selectedMenu = nil }
                        modelContext.delete(menus[index])
                    }
                    modelContext.saveNow()
                }
            }
        }
    }
}

// MARK: - Menu Row View
struct MenuRowView: View {
    let menuItem: MenuItem

    var body: some View {
        // 지워진 메뉴의 줄이 한 박자 남아 다시 그려져도 모델을 읽지 않는다
        if !menuItem.isGone { row }
    }

    private var row: some View {
        HStack(alignment: .top, spacing: 12) {
            if let cover = menuItem.coverPhotoData {
                PhotoDataImage(data: cover, maxPixel: 240) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } loading: {
                    Color.gray.opacity(0.15)
                } failure: {
                    Color.gray.opacity(0.15)
                }
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(menuItem.name)
                        .font(.headline)

                    if menuItem.isSignature {
                        Image(systemName: "crown.fill")
                            .font(.body)
                            .foregroundStyle(.starText)
                    }

                    Spacer()

                    Text(menuItem.formattedPrice)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                if !menuItem.menuDescription.isEmpty {
                    Text(menuItem.menuDescription)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                AdaptiveStack(spacing: 12) {
                    // 내 점수, 없으면 방문 별점 평균
                    if menuItem.displayRating > 0 {
                        HStack(spacing: 2) {
                            Image(systemName: "star.fill")
                                .foregroundStyle(.starText)
                            Text(String(format: "%.1f", menuItem.displayRating))
                                .foregroundStyle(.secondary)
                        }
                        .starRatingLabel(menuItem.displayRating)
                    }

                    // 주문 횟수
                    HStack(spacing: 2) {
                        Image(systemName: "cart.fill")
                            .foregroundStyle(.stampText)
                        Text("\(menuItem.orderCount)회")
                            .foregroundStyle(.secondary)
                    }

                    // 최근 주문일
                    if let lastOrderDate = menuItem.lastOrderDate {
                        HStack(spacing: 2) {
                            Image(systemName: "clock.fill")
                                .foregroundStyle(.stampText)
                            Text(lastOrderDate, format: .dateTime.month().day())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .font(.body)

                if let again = menuItem.wouldOrderAgain {
                    ReorderLabel(again: again)
                        .foregroundStyle(again ? .stampText : .subInk)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: Restaurant.self, MenuItem.self, configurations: config)

    let restaurant = Restaurant(
        name: "테스트 식당",
        address: "서울시",
        latitude: 37.5,
        longitude: 127.0
    )
    container.mainContext.insert(restaurant)

    let menuItem1 = MenuItem(name: "불고기", price: 15000, menuDescription: "특제 양념에 재운 불고기", isSignature: true, restaurant: restaurant)
    let menuItem2 = MenuItem(name: "된장찌개", price: 8000, restaurant: restaurant)
    container.mainContext.insert(menuItem1)
    container.mainContext.insert(menuItem2)

    return NavigationStack {
        MenuListView(restaurant: restaurant)
            .modelContainer(container)
    }
}
