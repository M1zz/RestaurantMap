import SwiftUI
import SwiftData

/// 여정 — 앱을 열면 가장 먼저 보이는 화면. 내가 다녀온 발자취와 단골이 되어 가는 집을 한눈에.
/// 식당 검색은 기록하거나 새로 찾아볼 때만 쓰므로 여기에 두지 않고, '기록하기'가 지도의 검색을 연다.
struct JourneyView: View {
    let restaurants: [Restaurant]
    /// '기록하기'를 눌렀다 — 지도 탭으로 옮겨 검색을 연다.
    let record: () -> Void

    @State private var opened: Restaurant?

    private struct Step: Identifiable {
        let restaurant: Restaurant
        let visit: Visit
        var id: PersistentIdentifier { visit.persistentModelID }
    }

    private var visited: [Restaurant] { restaurants.filter { !$0.isWishlist } }

    /// 최근 발자취 다섯.
    private var steps: [Step] {
        visited.flatMap { r in (r.visits ?? []).map { Step(restaurant: r, visit: $0) } }
            .sorted { $0.visit.visitDate > $1.visit.visitDate }
            .prefix(5).map { $0 }
    }

    /// 한두 번 더 가면 단계가 오르는 집 — 많이 간 순서.
    private var rising: [Restaurant] {
        visited.filter { let g = $0.regular; return g.days >= 1 && g.level < .regular }
            .sorted { ($0.regular.days, $0.lastVisitDate ?? .distantPast) > ($1.regular.days, $1.lastVisitDate ?? .distantPast) }
            .prefix(3).map { $0 }
    }

    private var wishlist: [Restaurant] {
        restaurants.filter(\.isWishlist).prefix(3).map { $0 }
    }

    private var visitDays: Int {
        Set(visited.flatMap(\.visitDates).map { Calendar.current.startOfDay(for: $0) }).count
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    summary
                    Button(action: record) {
                        Label("다녀온 곳 기록하기", systemImage: "square.and.pencil")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.stamp)
                    .listRowSeparator(.hidden)
                }
                .listRowBackground(Color.card)

                if restaurants.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("첫 발자취를 남겨 보세요").font(.headline)
                            Text("다녀온 식당을 기록하면 여정이 여기에 쌓여요.")
                                .font(.body)
                                .foregroundStyle(.subInk)
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowBackground(Color.card)
                }

                if !steps.isEmpty {
                    Section("최근 발자취") {
                        ForEach(steps) { step in
                            stepRow(step)
                        }
                    }
                    .listRowBackground(Color.card)
                }

                if !rising.isEmpty {
                    Section("단골이 되어 가는 집") {
                        ForEach(rising, id: \.persistentModelID) { restaurant in
                            row(restaurant, detail: restaurant.regular.nextStep ?? "")
                        }
                    }
                    .listRowBackground(Color.card)
                }

                if !wishlist.isEmpty {
                    Section("가볼 곳") {
                        ForEach(wishlist, id: \.persistentModelID) { restaurant in
                            row(restaurant, detail: restaurant.address)
                        }
                    }
                    .listRowBackground(Color.card)
                }
            }
            .paperBackground()
            .navigationTitle("나의 미식 여정")
            .sheet(item: $opened) { RestaurantDetailView(restaurant: $0) }
        }
    }

    /// 식당 · 다녀온 날 · 단골 — 숫자 셋.
    private var summary: some View {
        HStack {
            stat(visited.count, "식당")
            stat(visitDays, "다녀온 날")
            stat(visited.filter { $0.regular.isRanked }.count, "단골")
        }
        .padding(.vertical, 4)
        .listRowSeparator(.hidden)
    }

    private func stat(_ value: Int, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(value, format: .number)
                .font(.title.weight(.bold))
                .foregroundStyle(.stampText)
            Text(label)
                .font(.body)
                .foregroundStyle(.subInk)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func menu(_ visit: Visit) -> String {
        visit.menu?.name ?? visit.menuItem
    }

    /// 발자취 한 줄 — 식당이 아니라 그날 한 번. 그날 사진(없으면 음식 종류), 먹은 것, 함께한 사람, 그날 별점.
    @ViewBuilder
    private func stepRow(_ step: Step) -> some View {
        let restaurant = step.restaurant, visit = step.visit
        if !restaurant.isGone && !visit.isGone {
            HStack(spacing: 12) {
                stepThumbnail(visit, category: restaurant.foodCategory)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: restaurant.name)
                        .font(.headline)
                    Text(verbatim: [visit.visitDate.formatted(.dateTime.month().day()), menu(visit)]
                        .filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.body)
                        .foregroundStyle(.subInk)
                    if !visit.companions.isEmpty {
                        Label {
                            Text(verbatim: visit.companions.formatted(.list(type: .and)))
                        } icon: {
                            Image(systemName: "person.2.fill")
                        }
                        .font(.body)
                        .foregroundStyle(.stampText)
                        .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if visit.rating > 0 {
                    HStack(spacing: 2) {
                        Image(systemName: "star.fill").foregroundStyle(.starText)
                        Text(verbatim: "\(visit.rating)")
                    }
                    .font(.body.weight(.semibold))
                    .starRatingLabel(Double(visit.rating))
                }
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
            .accessibleTap { opened = restaurant }
        }
    }

    /// 그날 첫 사진. 없으면 음식 종류 아이콘.
    @ViewBuilder
    private func stepThumbnail(_ visit: Visit, category: FoodCategory) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let fallback = ZStack {
            shape.fill(.chip)
            Image(systemName: category.icon)
                .font(.title3)
                .foregroundStyle(.stampText)
        }
        Group {
            if let photo = visit.heroPhoto {
                PhotoDataImage(data: photo.data, maxPixel: 160, cacheKey: photo.id.uuidString) { image in
                    image.resizable().aspectRatio(contentMode: .fill)
                } loading: {
                    shape.fill(.chip)
                } failure: {
                    fallback
                }
            } else {
                fallback
            }
        }
        .frame(width: 48, height: 48)
        .clipShape(shape)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func row(_ restaurant: Restaurant, detail: String) -> some View {
        // 지워진 식당의 줄이 한 박자 남아 다시 그려져도 모델을 읽지 않는다
        if !restaurant.isGone {
            let regular = restaurant.regular
            HStack(spacing: 12) {
                VisitStamp(days: regular.days, level: regular.level, isLapsed: regular.isLapsed, isWishlist: restaurant.isWishlist)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: restaurant.name)
                        .font(.headline)
                    if !detail.isEmpty {
                        Text(verbatim: detail)
                            .font(.body)
                            .foregroundStyle(.subInk)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            .accessibleTap { opened = restaurant }
        }
    }
}
