//
//  FamousPlacesViews.swift
//  인생 맛집
//
//  입맛이 비슷한 검증된 식당 — 취향 탭에서 내 입맛 점과 가까운 집부터 (→ Models/FamousPlace.swift).
//  눌러서 맛의 특징 · 출처를 보고, 마음에 들면 '가볼 곳'에 담는다.
//

import SwiftUI
import SwiftData
import MapKit
import LeeoKit

/// 취향 탭의 한 칸: 불러온 도시에서 가까운 다섯 곳 · '모두 보기' · '도시 고르기'.
///
/// 시트는 이 칸이 아니라 바깥 `List` 에 단다(`opened` · `tipping` 을 넘겨받는 까닭).
/// `List` 안의 `Section` 에 붙인 `.sheet` 는 줄마다 나뉘어 붙어, 눌러도 열리지 않는 때가 있다.
struct FamousPlacesSection: View {
    /// 나의 입맛. 모르면 맛을 적는 법을 한 줄로 말한다.
    let me: TastePoint?
    @Binding var opened: FamousPlace?
    @Binding var tipping: Bool
    @Query private var restaurants: [Restaurant]
    @State private var store = FamousStore.shared

    var body: some View {
        Section {
            if let me {
                if store.places.isEmpty {
                    Text("지도를 옮기거나 도시를 고르면 그곳의 검증된 식당을 불러와요.", comment: "Famous restaurants: nothing loaded yet")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.nearest(to: me, skipping: restaurants.avoidedNames).prefix(5)) { place in
                        Button { opened = place } label: { FamousPlaceRow(place: place) }
                            .buttonStyle(.plain)
                    }
                    NavigationLink("모두 보기") { FamousPlacesList(me: me) }
                }
            } else {
                Text("방문할 때 진하기와 자극을 적거나 '내가 생각하는 나'를 찍으면, 입맛이 비슷한 검증된 식당을 보여 줘요.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            NavigationLink { FamousCitiesList() } label: {
                Text("도시 고르기", comment: "Famous restaurants: choose which cities to load")
            }
            Button("식당 제보하기") { tipping = true }
        } header: {
            Text("입맛이 비슷한 검증된 식당", comment: "Section: famous restaurants whose taste is close to mine")
        } footer: {
            Text("오래 인정받고, 광고가 아닌 평이 두 곳 넘게 있고, 지금 문을 연 집만 골랐어요. 맛 설명은 그 평에 나온 말로만 새로 썼어요.", comment: "Footer: how famous restaurant notes were made")
        }
        .task { await store.refreshIndex() }
    }
}

/// 취향 탭의 한 칸: 나의 미식 한 줄 + 나라별로 가볼 만한 곳(Pro).
/// 사람과 식당을 같은 세 면(맛 · 계열 · 보는 눈)으로 그려 견준다 (→ Taste.swift `Gourmand`).
struct CountryPicksSection: View {
    let me: Gourmand
    @Binding var paywallFeature: RestaurantFeature?
    @State private var purchases = Purchases.shared

    var body: some View {
        Section {
            if me.isEmpty {
                Text("방문할 때 맛과 미식 기준을 적으면, 나의 미식에 맞는 곳을 나라마다 골라 드려요.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                LabeledContent {
                    Text(verbatim: me.line).multilineTextAlignment(.trailing)
                } label: {
                    Text("나의 미식")
                }
                if purchases.allows(.countryPicks) {
                    NavigationLink { CountryPicksList(me: me) } label: {
                        Label("나라별로 가볼 만한 곳", systemImage: "globe.asia.australia")
                    }
                } else {
                    Button { paywallFeature = .countryPicks } label: {
                        LockedLabel(title: "나라별로 가볼 만한 곳", systemImage: "globe.asia.australia", feature: .countryPicks)
                    }
                }
            }
        } footer: {
            Text("맛, 즐겨 먹는 음식, 별을 많이 주는 기준을 함께 보고 나라마다 가장 가까운 세 곳을 골라요.")
        }
    }
}

/// 나라마다 나와 가장 맞는 세 곳. 누르면 그 도시를 받아 자세히 연다.
struct CountryPicksList: View {
    let me: Gourmand
    @Query private var restaurants: [Restaurant]
    @State private var store = FamousStore.shared
    @State private var opened: FamousPlace?
    @State private var opening: FamousPick?
    @State private var failed = false

    var body: some View {
        List {
            ForEach(store.countryPicks(for: me, skipping: restaurants.avoidedNames)) { country in
                Section(country.title) {
                    ForEach(country.picks) { pick in
                        Button { open(pick) } label: { row(pick) }
                            .buttonStyle(.plain)
                            .disabled(opening != nil)
                    }
                }
            }
        }
        .overlay {
            if store.picks.isEmpty {
                ContentUnavailableView {
                    Label { Text("도시 목록을 불러오지 못했어요", comment: "Famous cities list failed to load") } icon: { Image(systemName: "wifi.slash") }
                } actions: {
                    Button("다시 시도") { Task { await store.refreshIndex(force: true) } }
                }
            }
        }
        .navigationTitle(Text("나라별로 가볼 만한 곳"))
        .task { await store.refreshIndex() }
        .refreshable { await store.refreshIndex(force: true) }
        .sheet(item: $opened) { FamousPlaceSheet(place: $0) }
        .alert(Text("불러오지 못했어요. 연결을 확인해 주세요.", comment: "Alert: famous city download failed"), isPresented: $failed) {
            Button("확인", role: .cancel) {}
        }
    }

    private func row(_ pick: FamousPick) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: pick.displayName).font(.subheadline.weight(.semibold))
                Text(verbatim: [store.cities.first { $0.slug == pick.city }?.displayName ?? "", pick.gourmand.line]
                    .filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if opening == pick { ProgressView() }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func open(_ pick: FamousPick) {
        opening = pick
        Task {
            defer { opening = nil }
            if let place = await store.place(for: pick) { opened = place } else { failed = true }
        }
    }
}

/// 가까운 순서의 전체 목록 — 불러온 도시 안에서.
struct FamousPlacesList: View {
    let me: TastePoint
    @Query private var restaurants: [Restaurant]
    @State private var opened: FamousPlace?
    @State private var store = FamousStore.shared

    var body: some View {
        List(store.nearest(to: me, skipping: restaurants.avoidedNames)) { place in
            Button { opened = place } label: { FamousPlaceRow(place: place) }
                .buttonStyle(.plain)
        }
        .navigationTitle(Text("입맛이 비슷한 검증된 식당"))
        .sheet(item: $opened) { FamousPlaceSheet(place: $0) }
    }
}

/// 자료가 있는 도시들 — 눌러서 불러오거나 기기에서 지운다.
struct FamousCitiesList: View {
    @State private var store = FamousStore.shared
    @State private var failed = false
    @State private var tipping = false

    private var cities: [FamousCity] {
        store.cities.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    var body: some View {
        List {
            Section {
                ForEach(cities) { city in
                    Button { toggle(city) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: city.displayName).foregroundStyle(.primary)
                                Text("\(city.count)곳").foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                            if store.loading.contains(city.slug) {
                                ProgressView()
                            } else if store.isLoaded(city) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                                    .accessibilityLabel(Text("불러옴", comment: "Accessibility: this city's famous restaurants are loaded"))
                            } else {
                                Image(systemName: "arrow.down.circle").foregroundStyle(.secondary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("모든 도시의 검증된 식당이 앱에 들어 있어요. 눌러서 도시를 끄고 켤 수 있어요.",
                     comment: "Footer: every city is in the app; tap to turn a city off or on")
            }
            Section {
                Button("식당 제보하기") { tipping = true }
            }
        }
        .sheet(isPresented: $tipping) { FamousTipView() }
        .overlay {
            if store.cities.isEmpty {
                ContentUnavailableView {
                    Label { Text("도시 목록을 불러오지 못했어요", comment: "Famous cities list failed to load") } icon: { Image(systemName: "wifi.slash") }
                } actions: {
                    Button("다시 시도") { Task { await store.refreshIndex(force: true) } }
                }
            }
        }
        .navigationTitle(Text("도시 고르기", comment: "Famous restaurants: choose which cities to load"))
        .task { await store.refreshIndex() }
        .refreshable { await store.refreshIndex(force: true) }
        .alert(Text("불러오지 못했어요. 연결을 확인해 주세요.", comment: "Alert: famous city download failed"), isPresented: $failed) {
            Button("확인", role: .cancel) {}
        }
    }

    private func toggle(_ city: FamousCity) {
        if store.isLoaded(city) {
            store.unload(city)
        } else {
            Task { if await !store.load(city) { failed = true } }
        }
    }
}

/// 지도 위의 검증된 식당 핀 — 저장한 식당(도장)과 구별되는 작은 리본.
struct FamousPinView: View {
    let place: FamousPlace
    let onTap: () -> Void

    var body: some View {
        ZStack {
            Circle().fill(.white).frame(width: 30, height: 30)
            Image(systemName: "rosette")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.orange)
        }
        .shadow(radius: 2)
        .accessibleTap(onTap)
        .accessibilityLabel(Text(verbatim: place.displayName))
    }
}

struct FamousPlaceRow: View {
    let place: FamousPlace

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: place.symbol)
                .font(.title3)
                .foregroundStyle(.stampText)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: place.displayName).font(.subheadline.weight(.semibold))
                Text(verbatim: [place.cuisine.localized, place.cityName].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                if let first = place.localizedNotes.first {
                    Text(verbatim: first).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// 한 곳 — 맛의 특징 · 축 · 출처 · 가볼 곳에 담기.
struct FamousPlaceSheet: View {
    let place: FamousPlace
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var restaurants: [Restaurant]
    @State private var purchases = Purchases.shared
    @State private var paywallFeature: RestaurantFeature?
    @State private var notice: String?
    @State private var isSaving = false
    @State private var reporting = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label { Text(verbatim: place.cuisine.localized) } icon: { Image(systemName: place.symbol) }
                    if let signature = place.signature {
                        LabeledContent("대표 메뉴") { Text(verbatim: signature.localized) }
                    }
                    Text(verbatim: place.address).font(.subheadline).foregroundStyle(.secondary)
                }

                // 이 집이 맞는 미식가 — 나의 미식과 같은 말로 (→ Taste.swift `Gourmand`)
                if !place.gourmand.line.isEmpty {
                    Section("이런 분께") {
                        Text(verbatim: place.gourmand.line)
                    }
                }

                Section("맛의 특징") {
                    ForEach(place.localizedNotes, id: \.self) { Text(verbatim: $0) }
                }

                Section("맛 지도") {
                    LabeledContent(TasteAxis.depth.title, value: TasteAxis.depth.describe(place.depth))
                    LabeledContent(TasteAxis.kick.title, value: TasteAxis.kick.describe(place.kick))
                    ForEach(place.familyAxes, id: \.axis) { item in
                        LabeledContent(item.axis.title, value: item.axis.describe(item.value))
                    }
                }

                Section {
                    ForEach(place.sourceURLs, id: \.self) { url in
                        Link(destination: url) { Text(verbatim: url.host() ?? url.absoluteString) }
                    }
                } header: {
                    Text("출처")
                } footer: {
                    Text("오래 인정받고, 광고가 아닌 평이 두 곳 넘게 있고, 지금 문을 연 집만 골랐어요. 맛 설명은 그 평에 나온 말로만 새로 썼어요.", comment: "Footer: how famous restaurant notes were made")
                }

                Section {
                    // 가지 않을 집 — 담아 두면 지도 · 추천에 다시 나오지 않는다
                    Button {
                        Task { await save(avoid: true) }
                    } label: {
                        if purchases.allows(.avoid) {
                            Label("안 갈 곳으로", systemImage: "hand.thumbsdown")
                        } else {
                            LockedLabel(title: "안 갈 곳으로", systemImage: "hand.thumbsdown", feature: .avoid)
                        }
                    }
                    .disabled(isSaving)
                    Button("정보가 틀렸어요") { reporting = true }
                }
            }
            .sheet(isPresented: $reporting) { FamousTipView(about: place) }
            .navigationTitle(Text(verbatim: place.displayName))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("가볼 곳에 담기") { Task { await save(avoid: false) } }
                        .disabled(isSaving)
                }
            }
            .alert(Text(verbatim: notice ?? ""), isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                Button("확인", role: .cancel) {}
            }
            .paywall(for: $paywallFeature)
        }
    }

    /// 가볼 곳(또는 안 갈 곳)으로 담는다.
    /// 자료에 좌표가 없으면 이름과 주소로 지도에서 찾아 담는다. 못 찾으면 담지 않는다(0,0 에 찍히면 안 된다).
    private func save(avoid: Bool) async {
        let name = place.displayName
        if avoid, !purchases.allows(.avoid) {
            paywallFeature = .avoid
            return
        }
        // 이미 있으면 안 갈 곳 표시만 바꾼다
        if let saved = restaurants.first(where: { !$0.isGone && $0.name == name }) {
            if avoid, !saved.isAvoided {
                saved.isAvoided = true
                modelContext.saveNow()
                notice = String(localized: "안 갈 곳에 넣었어요. 다시 추천하지 않아요.")
            } else {
                notice = String(localized: "이미 내 목록에 있는 가게예요.")
            }
            return
        }
        guard purchases.canAddRestaurant(having: restaurants.filter { !$0.isGone }.count) else {
            paywallFeature = .restaurants
            return
        }
        isSaving = true
        defer { isSaving = false }
        guard let coordinate = await coordinate() else {
            notice = String(localized: "지도에서 이 가게를 찾지 못했어요.")
            return
        }
        let restaurant = Restaurant(name: name, address: place.address,
                                    latitude: coordinate.latitude, longitude: coordinate.longitude,
                                    categoryIcon: place.symbol, listType: .wishlist)
        restaurant.isAvoided = avoid
        modelContext.insert(restaurant)
        // 가볼 곳이면 자료의 대표 메뉴를 메뉴판에 먼저 하나 — 가서 무엇을 시킬지 바로 보이게
        if !avoid, let signature = place.signatureMenu {
            let menu = MenuItem(name: signature.name, menuDescription: signature.description,
                                isSignature: true, restaurant: restaurant)
            modelContext.insert(menu)
        }
        do {
            try modelContext.save()
            if avoid {
                notice = String(localized: "안 갈 곳에 넣었어요. 다시 추천하지 않아요.")
            } else {
                RestaurantEvents.saved(from: .famous)
                notice = String(localized: "가볼 곳에 담았어요.")
            }
        } catch {
            modelContext.delete(restaurant)
            notice = String(localized: "저장하지 못했어요")
        }
    }

    private func coordinate() async -> CLLocationCoordinate2D? {
        if let latitude = place.latitude, let longitude = place.longitude {
            let known = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
            if known.isMappable { return known }
        }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "\(place.name.values[place.language ?? "en"] ?? place.displayName) \(place.address)"
        let item = try? await MKLocalSearch(request: request).start().mapItems.first
        return item?.placemark.coordinate
    }
}

/// 식당 제보 — 실리지 않은 집을 알려 주거나, 실린 집의 틀린 정보를 알려 준다.
/// 개발자의 피드백 창구(LeeoKit 허브)로 간다. 받은 제보도 같은 검증 기준(GUIDE.md)을 거쳐야 실린다.
/// 요금제로 막지 않는다 — 쓰는 사람이 자료를 함께 채우는 길이라 누구나 보낼 수 있어야 한다.
struct FamousTipView: View {
    /// 고칠 집. 없으면 새 집 제보.
    var about: FamousPlace? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var city = ""
    @State private var reason = ""
    @State private var link = ""
    @State private var isSending = false
    @State private var notice: String?
    @State private var sent = false

    private func clean(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var canSend: Bool {
        guard !isSending else { return false }
        return about == nil ? !clean(name).isEmpty && !clean(city).isEmpty : !clean(reason).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                if let about {
                    Section { Text(verbatim: about.displayName).font(.headline) }
                    Section("무엇이 틀렸나요?") {
                        TextField("예) 문을 닫았어요, 주소가 바뀌었어요", text: $reason, axis: .vertical)
                            .lineLimit(3...6)
                    }
                } else {
                    Section {
                        TextField("식당 이름", text: $name)
                        TextField("도시", text: $city)
                    }
                    Section("왜 믿을 만한 집인가요?") {
                        TextField("예) 1970년부터 한자리, 백년가게", text: $reason, axis: .vertical)
                            .lineLimit(2...5)
                    }
                }
                Section {
                    TextField("기사 · 미쉐린 · 관광청 페이지 주소", text: $link)
                        .textContentType(.URL)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        #endif
                } header: {
                    Text("근거 링크")
                } footer: {
                    Text("제보는 개발자에게 바로 가요. 오래 인정받았는지, 광고가 아닌 평이 있는지, 지금 문을 열었는지 확인한 뒤에 실어요.")
                }
            }
            .navigationTitle(about == nil ? Text("식당 제보하기") : Text("정보가 틀렸어요"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("보내기") { Task { await send() } }
                        .disabled(!canSend)
                }
            }
            .alert(Text(verbatim: notice ?? ""), isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                Button("확인", role: .cancel) { if sent { dismiss() } }
            }
        }
    }

    /// 받는 쪽(개발자)이 한눈에 알아보게 첫 줄에 무엇인지 적는다. 이 글은 개발자만 읽는다.
    private func send() async {
        isSending = true
        defer { isSending = false }
        let head = about.map { "[식당 정보 고침] \($0.id) · \($0.displayName)" } ?? "[식당 제보] \(clean(name)) · \(clean(city))"
        let message = [head, clean(reason), clean(link)].filter { !$0.isEmpty }.joined(separator: "\n")
        do {
            try await LeeoFeedbackService(spec: RestaurantMapSpec.self)
                .submit(type: LeeoFeedbackType.other.rawValue, message: message,
                        deviceInfo: LeeoFeedbackService.baseDeviceInfo())
            sent = true
            notice = String(localized: "고마워요! 확인한 뒤에 실을게요.")
        } catch {
            notice = String(localized: "보내지 못했어요. iCloud에 로그인했는지 확인해 주세요.")
        }
    }
}
