import SwiftUI
import LeeoKit
import MapKit
import SwiftData
import CoreLocation
import OSLog

// MARK: - POI Category Helper
enum POICategoryMapper {
    static func toKorean(_ rawValue: String) -> String {
        switch rawValue {
        case "MKPOICategoryCafe":
            return "카페"
        case "MKPOICategoryRestaurant":
            return "레스토랑"
        case "MKPOICategoryBakery":
            return "베이커리"
        case "MKPOICategoryBrewery":
            return "브루어리"
        case "MKPOICategoryNightlife":
            return "나이트라이프"
        case "MKPOICategoryWinery":
            return "와이너리"
        case "MKPOICategoryFoodMarket":
            return "식품마켓"
        case "MKPOICategoryBar":
            return "바"
        case "MKPOICategoryFastFood":
            return "패스트푸드"
        default:
            if rawValue.hasPrefix("MKPOICategory") {
                return String(rawValue.dropFirst("MKPOICategory".count))
            }
            return rawValue
        }
    }

    /// 화면에 보여 줄 이름 — 현재 언어로 번역한다. `toKorean` 은 저장값(식당 category)이라 바꾸지 않는다.
    /// MapKit raw 값과 저장된 한국어 이름을 모두 받는다. 모르는 값(카카오·사용자 입력)은 그대로 둔다.
    static func displayName(_ rawValue: String) -> String {
        switch toKorean(rawValue) {
        case "카페": return String(localized: "카페")
        case "레스토랑", "음식점": return String(localized: "레스토랑")
        case "베이커리": return String(localized: "베이커리")
        case "브루어리": return String(localized: "브루어리")
        case "나이트라이프": return String(localized: "나이트라이프")
        case "와이너리": return String(localized: "와이너리")
        case "식품마켓": return String(localized: "식품마켓")
        case "바": return String(localized: "바")
        case "패스트푸드": return String(localized: "패스트푸드")
        default: return toKorean(rawValue)
        }
    }

    /// 카테고리 입력 칸용 — 저장값은 그대로 두고 칸에는 현재 언어 이름을 보인다.
    /// 손대지 않으면 저장값(한국어 기본 이름)이 남아 아이콘 · 다른 언어 표시가 그대로 맞는다.
    static func editable(_ stored: Binding<String>) -> Binding<String> {
        Binding(get: { displayName(stored.wrappedValue) }, set: { stored.wrappedValue = $0 })
    }

    static func toIcon(_ rawValue: String) -> String {
        switch rawValue {
        case "MKPOICategoryCafe", "카페":
            return "cup.and.saucer.fill"
        case "MKPOICategoryRestaurant", "레스토랑":
            return "fork.knife"
        case "MKPOICategoryBakery", "베이커리":
            return "birthday.cake.fill"
        case "MKPOICategoryBrewery", "브루어리":
            return "mug.fill"
        case "MKPOICategoryNightlife", "나이트라이프":
            return "moon.stars.fill"
        case "MKPOICategoryWinery", "와이너리":
            return "wineglass.fill"
        case "MKPOICategoryFoodMarket", "식품마켓":
            return "cart.fill"
        case "MKPOICategoryBar", "바":
            return "wineglass.fill"
        case "MKPOICategoryFastFood", "패스트푸드":
            return "takeoutbag.and.cup.and.straw.fill"
        default:
            return "fork.knife"
        }
    }
}

// MARK: - 지도에 넘겨도 되는 좌표 · 영역

extension CLLocationCoordinate2D {
    /// 지도에 찍어도 되는 좌표인가. 위도 ±90 · 경도 ±180 밖이거나 NaN 인 좌표를 MapKit 에 넘기면
    /// "Invalid Coordinate / Invalid Region" 예외로 앱이 죽는다 (가져온 파일 · 되살린 백업 · 남이 올린 후기에서 들어올 수 있다).
    var isMappable: Bool {
        latitude.isFinite && longitude.isFinite && CLLocationCoordinate2DIsValid(self)
    }
}

extension MKCoordinateRegion {
    /// 검색 · 카메라에 써도 되는 영역으로 다듬는다. 쓸 수 없으면 nil.
    /// 지도를 지구가 다 보이게 줄였을 때 넘어오는 영역은 폭이 180°/360° 를 넘거나 NaN 일 수 있다.
    var mappable: MKCoordinateRegion? {
        guard center.isMappable, span.latitudeDelta.isFinite, span.longitudeDelta.isFinite,
              span.latitudeDelta > 0, span.longitudeDelta > 0 else { return nil }
        return MKCoordinateRegion(center: center,
                                  span: MKCoordinateSpan(latitudeDelta: min(span.latitudeDelta, 180),
                                                         longitudeDelta: min(span.longitudeDelta, 360)))
    }
}

struct MapView: View {
    @Environment(\.modelContext) private var modelContext
    let restaurants: [Restaurant]
    /// 나의 미슐랭 순위 (→ Regular.swift). 부르는 쪽이 한 번 세어 넘긴다.
    var ranks: [PersistentIdentifier: Int] = [:]
    /// 아이패드에서 사이드바 목록과 함께 설 때 고른 식당 (→ IPadMapSplit). 혼자 서면 nil.
    var focus: Binding<PersistentIdentifier?>? = nil

    @StateObject private var locationDelegate = LocationDelegate()
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var hasInitializedPosition = false
    @State private var showingAddSheet = false
    @State private var selectedCoordinate: CLLocationCoordinate2D?
    @State private var selectedRestaurant: Restaurant?
    @Environment(\.foldLayout) private var fold
    @Environment(FoldRestaurantPick.self) private var foldPick: FoldRestaurantPick?
    @State private var showingDetail = false
    /// 지도에서 누른 식당 — 아래 카드로 뜬다. 카드를 누르면 자세히, 단추를 누르면 도장 찍기.
    @State private var picked: Restaurant?
    /// 도장을 찍을(방문을 적을) 식당.
    @State private var stamping: Restaurant?
    /// 순서대로 돌기 — 담은 식당을 가장 짧게 도는 순서로 (→ RoutePlanner). nil 이면 꺼져 있다.
    /// 켜져 있는 동안 핀을 누르면 자세히 대신 담고 뺀다. 가본 곳 · 가볼 곳을 가리지 않는다.
    @State private var route: [Restaurant]?
    /// 새 디자인 미리 써 보기 (설정 ▸ 앞으로 만들 기능). 꺼져 있으면 지금 화면: 핀을 누르면 바로 자세히, 주변 식당 단추가 떠 있다.
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false
    @State private var temporaryPin: CLLocationCoordinate2D?
    @State private var searchText = ""
    /// 검색은 기록하거나 찾아볼 때만 꺼낸다 — 처음 보이는 것은 나의 지도다.
    @State private var showSearch = false
    @FocusState private var searchFocused: Bool
    @State private var searchResults: [MKMapItem] = []
    @State private var isSearchingManual = false
    /// Foursquare 에서 온 결과 — 약관상 Apple 결과와 섞지 않고 따로 둔다 (→ FoursquareSearchService).
    @State private var foursquareResults: [MKMapItem] = []
    /// Foursquare 결과를 저장할 때 Apple 지도에서 못 찾으면 이름으로 쓴다 (사용자가 친 말).
    @State private var lastSearchQuery = ""
    @State private var selectedMapItem: MKMapItem?
    @State private var selectedPOI: MKMapItem?
    @State private var showingPOIDetail = false
    /// 지도에서 고른 것: 애플 지도가 그려 둔 식당 · 카페 표시(MapFeature)를 누르면 여기로 온다.
    @State private var mapSelection: MapSelection<MKMapItem>?
    @State private var showSavedOnly = false
    /// 함께한 사람으로 보기 — 미리 써 보기 (설정 ▸ 앞으로 만들 기능). 꺼져 있으면 메뉴에도 지도에도 나오지 않는다.
    @AppStorage(LeeoPreview.key("companions.map")) private var companionPreview = false
    /// 고른 사람. 그 사람과 간 집만 지도에 남긴다 (→ CompanionFilter).
    @State private var pickedCompanion: CompanionFilter?
    /// 메뉴에 올릴 이름 · 혼자 간 집이 있는지. 화면이 뜰 때와 방문을 적고 돌아올 때 다시 센다.
    @State private var companionNames: [String] = []
    @State private var hasSoloPlaces = false
    @State private var purchases = Purchases.shared
    @State private var paywallFeature: RestaurantFeature?
    private var companionFilter: CompanionFilter? { companionPreview ? pickedCompanion : nil }
    /// 내 식당만 남길 때 — 주변 · 검증된 식당 핀을 치운다.
    private var hidesOtherPlaces: Bool { showSavedOnly || companionFilter != nil }
    /// 불러온 도시의 검증된 식당 (→ FamousStore). 지도가 도시 가까이 가면 그 도시를 내려받는다.
    @State private var famous = FamousStore.shared
    @State private var openedFamous: FamousPlace?
    @AppStorage("map.showFamous") private var showFamous = true
    @State private var kakaoPlaces: [KakaoPlace] = []
    @State private var kakaoSearchResults: [KakaoPlace] = []  // 검색 결과 (파란색으로 표시)
    @State private var mapRegion: MKCoordinateRegion?  // 지금 보고 있는 지도 영역

    /// 한국 안을 보고 있으면 카카오, 밖이면 Apple 지도로 찾는다.
    /// 지도를 아직 못 봤으면 내 위치, 그것도 없으면 기기 지역으로 정한다.
    private var isUsingKakaoSearch: Bool {
        if let center = mapRegion?.center ?? locationDelegate.userLocation {
            return KakaoLocalSearchService.covers(center)
        }
        return Locale.current.region == .southKorea
    }
    /// 카카오 주변 장소 핀 — 지도에 찍을 수 있고, 검색 결과(파란 핀)와 겹치지 않는 것만.
    private var nearbyKakaoPins: [KakaoPlace] {
        let searched = Set(kakaoSearchResults.map(\.id))
        return kakaoPlaces.filter { $0.coordinate.isMappable && !searched.contains($0.id) }
    }
    /// 지도에 세울 검증된 식당 — 지금 보는 영역 안, 좌표가 있고 아직 저장하지 않은 집을 가운데에서 가까운 순으로.
    /// 나라가 다 보이게 줄였을 때는 세우지 않는다.
    private var famousPins: [FamousPlace] {
        guard showFamous, !hidesOtherPlaces, let region = mapRegion, region.span.latitudeDelta < 1.2 else { return [] }
        let saved = Set(restaurants.filter { !$0.isGone }.map(\.name))
        let halfLat = region.span.latitudeDelta / 2, halfLon = region.span.longitudeDelta / 2
        func distance(_ c: CLLocationCoordinate2D) -> Double {
            let dLat = c.latitude - region.center.latitude, dLon = c.longitude - region.center.longitude
            return dLat * dLat + dLon * dLon
        }
        return famous.places
            .filter { place in
                guard let c = place.coordinate, !saved.contains(place.displayName) else { return false }
                return abs(c.latitude - region.center.latitude) <= halfLat && abs(c.longitude - region.center.longitude) <= halfLon
            }
            .sorted { distance($0.coordinate!) < distance($1.coordinate!) }
            .prefix(40).map { $0 }
    }

    /// 지도에 한 번에 세우는 저장한 식당 핀의 최대 수.
    /// 지도는 핀을 맞추는 일을 메인 스레드에서 한다. 구글 지도에서 한꺼번에 옮겨 오면 수백 개가 되는데,
    /// 그만큼 세우면 지도를 움직일 때마다 멈추고 앱을 닫을 때 시간 안에 못 끝나 시스템이 앱을 죽인다(0x8BADF00D).
    static let savedPinLimit = 150

    /// 지도에 세울 저장한 식당. 지워진 식당 · 찍을 수 없는 좌표는 빼고(목록에서는 그대로 보인다),
    /// 한도를 넘으면 지금 보는 곳(없으면 내 위치)에서 가까운 것부터 한도만큼.
    private var savedPins: [Restaurant] {
        let shown = companionFilter.map { filter in restaurants.filter { !$0.isGone && $0.matches(filter) } } ?? restaurants
        return Self.pins(of: shown, near: mapRegion?.center ?? locationDelegate.userLocation)
    }

    private func refreshCompanions() {
        guard companionPreview else { return }
        companionNames = Array(restaurants.companionNames.prefix(12))
        hasSoloPlaces = restaurants.contains { !$0.isGone && $0.matches(.solo) }
    }

    /// 사람을 고르면 그 사람과 간 집이 한눈에 들어오게 지도를 맞춘다. Pro 가 아니면 요금제를 보인다.
    private func show(_ filter: CompanionFilter?) {
        guard let filter else {
            withAnimation(reduceMotion ? nil : .snappy) { pickedCompanion = nil }
            return
        }
        guard purchases.allows(.companionMap) else {
            paywallFeature = .companionMap
            return
        }
        apply(filter)
    }

    private func apply(_ filter: CompanionFilter) {
        let spots = restaurants.filter { !$0.isGone && $0.coordinate.isMappable && $0.matches(filter) }.map(\.coordinate)
        withAnimation(reduceMotion ? nil : .snappy) {
            picked = nil
            pickedCompanion = filter
            if let region = Self.region(fitting: spots) { position = .region(region) }
        }
    }

    /// 좌표를 모두 담는 영역. 한 곳뿐이면 동네 크기로.
    static func region(fitting spots: [CLLocationCoordinate2D]) -> MKCoordinateRegion? {
        guard let first = spots.first else { return nil }
        var minLat = first.latitude, maxLat = first.latitude, minLon = first.longitude, maxLon = first.longitude
        for spot in spots.dropFirst() {
            minLat = min(minLat, spot.latitude); maxLat = max(maxLat, spot.latitude)
            minLon = min(minLon, spot.longitude); maxLon = max(maxLon, spot.longitude)
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: min(max((maxLat - minLat) * 1.4, 0.02), 170),
                                   longitudeDelta: min(max((maxLon - minLon) * 1.4, 0.02), 350))
        )
    }

    /// 지도 위 이름표 — 누구와 간 곳을 보는 중인지. 누르면 모든 식당으로 돌아간다.
    private func companionChip(_ filter: CompanionFilter) -> some View {
        Button {
            show(nil)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: filter == .solo ? "person.fill" : "person.2.fill")
                switch filter {
                case .solo: Text("혼자 간 곳")
                case .with(let name): Text(verbatim: name)
                }
                Image(systemName: "xmark").font(.body.weight(.semibold))
            }
            .font(.body.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(.card, in: Capsule())
            .foregroundStyle(.ink)
            .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .padding(.top, 8)
        .accessibilityHint(Text("모든 식당 보기"))
    }

    /// 지도 위 이름표 — 찾는 중. 결과가 오면 사라진다.
    private func searchingChip(_ kind: MapSearch) -> some View {
        HStack(spacing: 8) {
            ProgressView()
            switch kind {
            case .nearby: Text("근처 식당을 찾는 중…")
            case .name: Text("불러오는 중...")
            }
        }
        .font(.body.weight(.semibold))
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(.card, in: Capsule())
        .foregroundStyle(.ink)
        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }

    static func pins(of restaurants: [Restaurant], near center: CLLocationCoordinate2D?, limit: Int = savedPinLimit) -> [Restaurant] {
        let pins = restaurants.filter { !$0.isGone && $0.coordinate.isMappable }
        guard pins.count > limit else { return pins }
        guard let center, center.isMappable else { return Array(pins.prefix(limit)) }
        // 가까운 순 — 경도 차는 위도에 따라 줄어드는 만큼 줄여 잰다 (정확한 거리까지는 필요 없다)
        let shrink = cos(center.latitude * .pi / 180)
        func distance(_ c: CLLocationCoordinate2D) -> Double {
            let dLat = c.latitude - center.latitude
            var dLon = abs(c.longitude - center.longitude)
            if dLon > 180 { dLon = 360 - dLon }
            return dLat * dLat + (dLon * shrink) * (dLon * shrink)
        }
        return pins.map { ($0, distance($0.coordinate)) }
            .sorted { $0.1 < $1.1 }
            .prefix(limit)
            .map(\.0)
    }
    /// 지금 찾고 있는 것. 있으면 지도 위에 찾는 중이라고 알리고, 끝날 때까지 다시 찾지 않는다.
    @State private var searching: MapSearch?
    private enum MapSearch { case nearby, name }
    @State private var selectedKakaoPlace: KakaoPlace?
    @State private var kakaoPlaceForAdd: KakaoPlace?  // AddRestaurantView에 전달할 장소 정보
    @State private var showingKakaoDetail = false
    @State private var errorMessage: String?
    @State private var showingError = false
    @State private var showSettings = false  // 설정 화면 표시 여부
    @Environment(\.accessibilityReduceMotion) private var reduceMotion  // 지도 이동을 미끄러지지 않고 바로

    @StateObject private var kakaoService = KakaoLocalSearchService.shared
    private let logger = Logger(subsystem: "com.restaurantmap", category: "MapView")
    
    /// 핀을 누르면: 아이폰 듀오를 폈으면 결과 쪽 판에 자세히, 아니면 아래에 카드를 띄운다.
    /// 목록과 함께 서 있으면(아이패드) 목록도 그 식당으로 간다.
    private func pick(_ restaurant: Restaurant) {
        guard !restaurant.isGone else { return }
        if route != nil { return toggleStop(restaurant) }
        if foldPick?.show(restaurant, in: fold) == true { return }
        guard newDesign else {
            // 지금 화면: 목록과 함께 서 있으면 처음 누른 핀은 고르기만 한다 (목록이 그 식당으로 간다). 한 번 더 누르면 자세히.
            if let focus, focus.wrappedValue != restaurant.persistentModelID {
                focus.wrappedValue = restaurant.persistentModelID
                return
            }
            openDetail(restaurant)
            return
        }
        focus?.wrappedValue = restaurant.persistentModelID
        withAnimation(reduceMotion ? nil : .snappy) { picked = restaurant }
    }

    /// 순서대로 돌기에 담거나 뺀 뒤, 내 위치에서 출발하는 가장 짧은 순서로 다시 세운다.
    private func toggleStop(_ restaurant: Restaurant) {
        var stops = (route ?? []).filter { !$0.isGone }
        if let index = stops.firstIndex(where: { $0 === restaurant }) {
            stops.remove(at: index)
        } else if stops.count < RoutePlanner.maxStops, restaurant.coordinate.isMappable {
            stops.append(restaurant)
        }
        let start = locationDelegate.userLocation.flatMap { $0.isMappable ? $0 : nil }
        let order = RoutePlanner.order(from: start, stops: stops.map(\.coordinate))
        withAnimation(reduceMotion ? nil : .snappy) { route = order.map { stops[$0] } }
    }

    /// 식당 자세히를 시트로.
    private func openDetail(_ restaurant: Restaurant) {
        guard !restaurant.isGone else { return }
        selectedRestaurant = restaurant
        showingDetail = true
    }

    /// 목록에서 고른 식당으로 지도를 옮긴다.
    private func moveToFocus(_ id: PersistentIdentifier?) {
        guard let id, let restaurant = restaurants.first(where: { $0.persistentModelID == id }),
              !restaurant.isGone, restaurant.coordinate.isMappable else { return }
        picked = restaurant
        hasInitializedPosition = true  // 내 위치로 처음 옮기는 일이 고른 식당을 덮지 않게
        withAnimation(reduceMotion ? nil : .easeInOut) {
            position = .region(MKCoordinateRegion(
                center: restaurant.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            ))
        }
    }

    /// 돋보기를 눌렀을 때만 내려오는 검색 칸.
    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("식당이나 장소 검색", text: $searchText)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit {
                    performSearch()
                    searchFocused = false
                }
            Button {
                searchText = ""
                searchFocused = false
                withAnimation(reduceMotion ? nil : .snappy) { showSearch = false }
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("닫기"))
        }
        .font(.body)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: Capsule())
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
        .transition(.move(edge: .top).combined(with: .opacity))
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: newDesign ? .bottom : .bottomTrailing) {
                mapView
                if let route {
                    RouteCard(
                        stops: route,
                        start: locationDelegate.userLocation.flatMap { $0.isMappable ? $0 : nil },
                        onOpen: openDetail,
                        onRemove: toggleStop,
                        onClose: { withAnimation(reduceMotion ? nil : .snappy) { self.route = nil } }
                    )
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                    .frame(maxWidth: 520)
                    .frame(maxWidth: .infinity)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else if !newDesign {
                    legacyFloatingButton
                } else if let picked, !picked.isGone {
                    PickedRestaurantCard(
                        restaurant: picked,
                        companions: companionPreview ? picked.companionNames : [],
                        onOpen: { openDetail(picked) },
                        onStamp: { stamping = picked },
                        onClose: { withAnimation(reduceMotion ? nil : .snappy) { self.picked = nil } }
                    )
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                    .frame(maxWidth: 520)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            // 지도 화면에는 큰 제목을 두지 않는다 — 지도가 더 넓게 보인다. 제목은 손쉬운 사용 · 뒤로 가기용으로만 남긴다.
            .navigationTitle("식당 지도")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(removing: .title)
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        withAnimation(reduceMotion ? nil : .snappy) { showSearch.toggle() }
                        searchFocused = showSearch
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .accessibilityLabel(Text("식당이나 장소 검색"))
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        // 주변 식당 보기 — 떠 있던 단추를 이 메뉴로 모았다
                        if newDesign {
                            Button {
                                loadNearbyPlaces()
                            } label: {
                                Label("주변 식당 보기", systemImage: "fork.knife")
                            }
                            .disabled(searching != nil)
                        }

                        // 순서대로 돌기 — 지도에서 식당을 눌러 담는다
                        Button {
                            withAnimation(reduceMotion ? nil : .snappy) {
                                picked = nil
                                route = route == nil ? [] : nil
                            }
                        } label: {
                            Label(route == nil ? "순서대로 돌기" : "순서대로 돌기 끝내기",
                                  systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                        }

                        // 저장된 식당만 보기 토글
                        Button {
                            showSavedOnly.toggle()
                        } label: {
                            Label(
                                showSavedOnly ? "모든 장소 보기" : "저장된 식당만 보기",
                                systemImage: showSavedOnly ? "map" : "bookmark.fill"
                            )
                        }

                        // 함께한 사람으로 보기 — 이름을 고르면 그 사람과 간 집만 남는다 (미리 써 보기 · Pro)
                        if companionPreview, !companionNames.isEmpty {
                            Menu {
                                if companionFilter != nil {
                                    Button { show(nil) } label: { Label("모든 식당 보기", systemImage: "map") }
                                    Divider()
                                }
                                ForEach(companionNames, id: \.self) { name in
                                    Button { show(.with(name)) } label: {
                                        if companionFilter == .with(name) {
                                            Label { Text(verbatim: name) } icon: { Image(systemName: "checkmark") }
                                        } else {
                                            Text(verbatim: name)
                                        }
                                    }
                                }
                                if hasSoloPlaces {
                                    Divider()
                                    Button { show(.solo) } label: {
                                        Label("혼자 간 곳", systemImage: companionFilter == .solo ? "checkmark" : "person.fill")
                                    }
                                }
                            } label: {
                                Label("함께한 사람으로 보기", systemImage: "person.2.fill")
                            }
                        }

                        // 검증된 식당 핀 보기 토글
                        Button {
                            showFamous.toggle()
                        } label: {
                            Label(
                                showFamous ? "검증된 식당 숨기기" : "검증된 식당 보기",
                                systemImage: showFamous ? "rosette" : "rosette"
                            )
                        }

                        Divider()

                        // 설정
                        Button {
                            showSettings = true
                        } label: {
                            Label("설정", systemImage: "gearshape")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel(Text("더 보기"))
                }
            }
            .safeAreaInset(edge: .top) {
                VStack(spacing: 0) {
                    if showSearch { searchField }
                    if let companionFilter { companionChip(companionFilter) }
                    if let searching { searchingChip(searching) }
                }
            }
            .onAppear(perform: refreshCompanions)
            .onChange(of: companionPreview) { refreshCompanions() }
            .onChange(of: stamping == nil) { refreshCompanions() }
            .onChange(of: showingDetail) { refreshCompanions() }
            .paywall(for: $paywallFeature)
            // 여정 화면의 '기록하기' — 검색 칸을 열어 다녀온 곳부터 찾게 한다
            .onChange(of: RestaurantRouter.shared.wantsSearch, initial: true) { _, wants in
                guard wants else { return }
                RestaurantRouter.shared.wantsSearch = false
                withAnimation(reduceMotion ? nil : .snappy) { showSearch = true }
                searchFocused = true
            }
            .sheet(isPresented: $showingAddSheet) {
                if let kakaoPlace = kakaoPlaceForAdd {
                    // 카카오 장소 정보로 미리 채워진 상태로 식당 추가
                    AddRestaurantView(
                        coordinate: selectedCoordinate,
                        mapItem: selectedMapItem,
                        initialName: kakaoPlace.placeName,
                        initialAddress: !kakaoPlace.roadAddressName.isEmpty ? kakaoPlace.roadAddressName : kakaoPlace.addressName,
                        initialPhone: !kakaoPlace.phone.isEmpty ? kakaoPlace.phone : nil,
                        initialCategory: kakaoPlace.categoryGroupName
                    )
                } else {
                    // 일반 장소 또는 MKMapItem 정보로 채우기
                    AddRestaurantView(coordinate: selectedCoordinate, mapItem: selectedMapItem)
                }
            }
            .onChange(of: showingAddSheet) { _, isShowing in
                // 시트가 닫히면 kakaoPlaceForAdd 초기화
                if !isShowing {
                    kakaoPlaceForAdd = nil
                }
            }
            .sheet(isPresented: $isSearchingManual) {
                SearchResultsView(
                    searchResults: searchResults,
                    foursquareResults: foursquareResults,
                    onSelect: { mapItem in
                        selectSearchResult(mapItem)
                    },
                    onViewOnMap: {
                        isSearchingManual = false
                    },
                    onDismiss: {
                        isSearchingManual = false
                        searchResults = []
                        foursquareResults = []
                    }
                )
                .presentationDetents([.medium, .large])
            }
            .onChange(of: showingAddSheet) { _, isShowing in
                // Sheet가 닫힐 때 임시 핀 제거
                if !isShowing {
                    temporaryPin = nil
                }
            }
            .sheet(isPresented: $showingDetail) {
                // 시트 안에서 식당을 지우면 내려가는 동안에도 이 자리가 다시 그려진다 — 지워진 식당은 넘기지 않는다
                if let restaurant = selectedRestaurant, !restaurant.isGone {
                    RestaurantDetailView(restaurant: restaurant)
                }
            }
            .onChange(of: showingDetail) { _, isShowing in
                // 닫힌 뒤에는 쥐고 있지 않는다 (지워진 식당을 계속 가리키지 않게). 내려가는 동안 빈 화면이 되지 않게 조금 뒤에.
                if !isShowing {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        if !showingDetail { selectedRestaurant = nil }
                    }
                }
            }
            .sheet(isPresented: $showingPOIDetail) {
                if let poi = selectedPOI {
                    POIDetailView(mapItem: poi, onAddRestaurant: {
                        selectedCoordinate = poi.placemark.coordinate
                        selectedMapItem = poi
                        showingPOIDetail = false
                        showingAddSheet = true
                    })
                }
            }
            .sheet(item: $selectedKakaoPlace) { place in
                // item 바인딩 사용: place가 nil이 아닐 때만 시트 표시 (타이밍 이슈 완전 해결)
                KakaoPlaceDetailView(place: place, onAddRestaurant: {
                    // 식당 추가 뷰에 전달할 정보 저장
                    kakaoPlaceForAdd = place
                    selectedCoordinate = place.coordinate
                    selectedMapItem = nil
                    selectedKakaoPlace = nil  // 카카오 상세 시트 닫기
                    // 시트 닫힘을 보장하기 위해 약간의 지연
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        showingAddSheet = true
                    }
                })
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(item: $openedFamous) { FamousPlaceSheet(place: $0) }
            .task {
                // 내가 저장한 식당이 있는 도시의 검증된 식당을 불러온다
                await famous.refreshIndex()
                await famous.loadNear(restaurants.filter { !$0.isGone }.map(\.coordinate))
            }
            .sheet(item: $stamping, onDismiss: { picked?.settleAfterStamp() }) { restaurant in
                if !restaurant.isGone { AddVisitView(restaurant: restaurant) }
            }
            #if DEBUG
            .onAppear {
                switch ScreenshotScene.current {
                case .mapcard where newDesign: picked = restaurants.topRegular
                case .settings: showSettings = true
                case .visit: stamping = restaurants.topRegular
                case .companions:
                    refreshCompanions()
                    // 요금제와 상관없이 걸러진 지도를 본다 — 페이월은 메뉴에서 고를 때 뜬다
                    if let name = companionNames.last { apply(.with(name)) }
                case .addform, .tidy:
                    let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: 37.5446, longitude: 127.0557)))
                    item.name = "Sample Bistro"
                    item.pointOfInterestCategory = .restaurant
                    selectedMapItem = item
                    showingAddSheet = true
                default: break
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: ScreenshotDemo.step)) { note in
                switch note.object as? String {
                case "stamp": stamping = restaurants.topRegular
                case "unstamp": stamping = nil
                default: break
                }
            }
            #endif
            .onChange(of: focus?.wrappedValue) { _, id in moveToFocus(id) }
            .onAppear {
                logger.info("🚀 MapView appeared")
                locationDelegate.requestLocation()
            }
            .onChange(of: locationDelegate.locationUpdated) { _, _ in
                // 앱 시작 시 한 번만 현재 위치로 이동
                if !hasInitializedPosition, let location = locationDelegate.userLocation, location.isMappable {
                    logger.info("지도 초기 위치 설정: 위도=\(location.latitude), 경도=\(location.longitude)")
                    // 사용자 위치를 중심으로 적절한 줌 레벨로 지도 이동
                    // span 값: 0.01은 약 1km 반경을 보여줍니다
                    position = .region(MKCoordinateRegion(
                        center: location,
                        span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                    ))
                    hasInitializedPosition = true
                }
            }
            .alert("오류", isPresented: $showingError) {
                Button("확인", role: .cancel) {
                    errorMessage = nil
                }
            } message: {
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                }
            }
        }
    }
    
    // MARK: - Computed Views

    private var mapView: some View {
        Map(position: $position, selection: $mapSelection) {
            UserAnnotation()

            if let tempPin = temporaryPin {
                Annotation("", coordinate: tempPin) {
                    TemporaryPinView()
                }
            }

            // 주변 POI 마커 표시 (저장된 식당만 보기가 꺼져있을 때만)
            if !hidesOtherPlaces {
                // 카카오 검색 결과 마커 (파란색 - 우선 표시)
                if isUsingKakaoSearch {
                    ForEach(kakaoSearchResults.filter(\.coordinate.isMappable)) { place in
                        Annotation(place.placeName, coordinate: place.coordinate) {
                            KakaoSearchResultPinView(place: place) {
                                logger.info("🎯 카카오 검색 결과 마커 탭됨: \(place.placeName)")
                                // item 바인딩 사용: place 설정만으로 자동으로 시트 열림
                                selectedKakaoPlace = place
                            }
                        }
                    }
                }

                // 카카오 주변 장소 마커 (기본색 - 검색 결과가 아닌 것들만)
                if isUsingKakaoSearch {
                    ForEach(nearbyKakaoPins) { place in
                        Annotation(place.placeName, coordinate: place.coordinate) {
                            KakaoPlacePinView(place: place) {
                                logger.info("🎯 카카오 장소 마커 탭됨: \(place.placeName)")
                                // item 바인딩 사용: place 설정만으로 자동으로 시트 열림
                                selectedKakaoPlace = place
                            }
                        }
                    }
                }

                ForEach(searchResults + foursquareResults, id: \.self) { item in
                    if let coord = item.placemark.location?.coordinate, coord.isMappable {
                        Annotation(item.name ?? String(localized: "장소"), coordinate: coord) {
                            SearchResultPinView(mapItem: item) {
                                selectSearchResult(item)
                            }
                        }
                    }
                }
            }

            ForEach(famousPins) { place in
                if let coordinate = place.coordinate {
                    Annotation(place.displayName, coordinate: coordinate) {
                        FamousPinView(place: place) { openedFamous = place }
                    }
                }
            }

            // 순서대로 돌기 — 내 위치(알면)에서 담은 순서대로 잇는다
            if let route, !route.isEmpty {
                let start = locationDelegate.userLocation.flatMap { $0.isMappable ? [$0] : nil } ?? []
                MapPolyline(coordinates: start + route.map(\.coordinate))
                    .stroke(.soy, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [8, 6]))
            }

            ForEach(savedPins) { restaurant in
                Annotation(restaurant.name, coordinate: restaurant.coordinate) {
                    if let number = route?.firstIndex(where: { $0 === restaurant }) {
                        RouteStopPin(number: number + 1, name: restaurant.name) { pick(restaurant) }
                    } else {
                        RestaurantPinView(restaurant: restaurant, rank: ranks[restaurant.persistentModelID],
                                          isFocused: (newDesign && picked === restaurant)
                                            || focus?.wrappedValue == restaurant.persistentModelID) {
                            pick(restaurant)
                        }
                    }
                }
            }
        }
        .mapStyle(.standard(pointsOfInterest: .including([.cafe, .restaurant, .bakery, .brewery, .foodMarket])))
        .mapControls {
            MapUserLocationButton()
            MapCompass()
        }
        // Foursquare 핀이 지도에 있으면 지도에도 출처를 단다 (약관: 자료가 보이는 모든 화면)
        .overlay(alignment: .bottomLeading) {
            if !foursquareResults.isEmpty {
                FoursquareCredit()
                    .padding(.leading, 12)
                    .padding(.bottom, 28)
            }
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            logger.info("📍 지도 카메라 변경 감지 - 중심: \(context.region.center.latitude), \(context.region.center.longitude)")
            logger.info("📍 지도 범위 - span: \(context.region.span.latitudeDelta), \(context.region.span.longitudeDelta)")

            // 지구가 다 보이게 줄였을 때의 영역은 검색에 넘길 수 없다 — 다듬어서 쓰고, 안 되면 이번은 건너뛴다
            guard let region = context.region.mappable else { return }
            mapRegion = region
            // 도시가 보일 만큼 다가갔으면 그 도시의 검증된 식당을 불러온다
            if showFamous, region.span.latitudeDelta < 1.2 {
                Task { await famous.loadNear([region.center]) }
            }
        }
        // 지도에 그려진 식당 · 카페 이름만 누를 수 있게 (나라 · 산 · 강 이름은 빼고)
        #if !os(macOS)
        .mapFeatureSelectionDisabled { $0.kind != .pointOfInterest }
        #endif
        .onChange(of: mapSelection) { _, newValue in
            guard let newValue else { return }
            // 같은 곳을 다시 눌러도 열리도록 고른 것은 바로 놓는다
            mapSelection = nil
            if let item = newValue.value {
                showPOIDetail(item)
            } else if let feature = newValue.feature {
                openMapFeature(feature)
            }
        }
    }

    private func showPOIDetail(_ item: MKMapItem) {
        logger.info("POI 상세 시트 표시: \(item.name ?? "이름 없음")")
        selectedPOI = item
        showingPOIDetail = true
    }

    /// 지도에 그려진 장소 표시를 눌렀을 때: 이름 · 주소 · 전화번호를 애플 지도에서 받아 장소 정보를 연다.
    /// 받지 못하면 표시에 적힌 이름과 좌표만으로 연다 — 나머지는 식당 추가에서 직접 적는다.
    /// 맥의 MapKit 에는 장소 표시로 자세히 받아 오는 요청이 없다 — 이름과 좌표만으로 연다.
    private static func mapItem(for feature: MapFeature) async -> MKMapItem? {
        #if os(macOS)
        nil
        #else
        try? await MKMapItemRequest(feature: feature).mapItem
        #endif
    }

    private func openMapFeature(_ feature: MapFeature) {
        logger.info("지도 장소 표시 탭됨: \(feature.title ?? "이름 없음")")
        Task {
            let item: MKMapItem
            if let fetched = await Self.mapItem(for: feature) {
                item = fetched
            } else {
                guard feature.coordinate.isMappable else { return }
                item = MKMapItem(placemark: MKPlacemark(coordinate: feature.coordinate))
                item.name = feature.title
                item.pointOfInterestCategory = feature.pointOfInterestCategory
            }
            showPOIDetail(item)
        }
    }

    // MARK: - 지금 화면 (새 디자인을 켜지 않았을 때)
    // 새 디자인을 모두에게 내는 배포에서 이 묶음과 `newDesign` 갈래를 지운다.

    /// 주변 식당 보기 — 지도 오른쪽 아래에 떠 있는 단추.
    private var legacyFloatingButton: some View {
        Button {
            loadNearbyPlaces()
        } label: {
            ZStack {
                Circle()
                    .fill(.soy)
                    .frame(width: 56, height: 56)
                    .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)

                Image(systemName: "map")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.cream)
            }
        }
        .disabled(searching != nil)
        .accessibilityLabel(Text("주변 식당 보기"))
        .padding(.trailing, 16)
        .padding(.bottom, 16)
    }

    // MARK: - Helper Methods

    private func loadNearbyPlaces() {
        guard searching == nil else { return }
        logger.info("🗺️ 주변 식당 보기 버튼 탭됨")

        // 내 위치, 모르면 지금 보는 지도 한가운데. 둘 다 없을 때만 서울.
        let center = locationDelegate.userLocation ?? mapRegion?.center
            ?? CLLocationCoordinate2D(latitude: 37.5665, longitude: 126.9780)
        let span = MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
        let region = MKCoordinateRegion(center: center, span: span)

        // 저장된 식당만 보기 모드를 끄고, 주변 POI 표시
        showSavedOnly = false

        // 한국이면 카카오로, 밖에서는 Apple 지도의 식당 · 카페 · 빵집 · 술집을 찾아 핀을 세운다.
        if KakaoLocalSearchService.covers(center) {
            searchKakaoPlaces(in: region)
        } else {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) {
                position = .region(region)
            }
            searchAppleNearby(center: center)
        }
    }

    /// 한국 밖의 주변 식당 — Apple 지도에서 둘레 1km 의 먹고 마시는 곳.
    private func searchAppleNearby(center: CLLocationCoordinate2D) {
        guard center.isMappable else { return }
        let request = MKLocalPointsOfInterestRequest(center: center, radius: 1000)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: [.restaurant, .cafe, .bakery, .brewery, .winery, .foodMarket])
        searching = .nearby
        MKLocalSearch(request: request).start { [self] response, error in
            searching = nil
            if let error { logger.error("주변 식당(Apple) 실패: \(error.localizedDescription)") }
            let here = CLLocation(latitude: center.latitude, longitude: center.longitude)
            let items = (response?.mapItems ?? [])
                .filter { $0.placemark.coordinate.isMappable }
                .sorted { ($0.placemark.location?.distance(from: here) ?? .infinity) < ($1.placemark.location?.distance(from: here) ?? .infinity) }
            searchResults = Array(items.prefix(40))
            foursquareResults = []
            logger.info("주변 식당(Apple): \(searchResults.count)개")
            if searchResults.isEmpty {
                errorMessage = String(localized: "주변에서 식당을 찾지 못했어요.\n\n지도를 옮기거나 이름으로 검색해 보세요.", comment: "Nearby restaurants: nothing found outside Korea")
                showingError = true
            }
        }
    }

    private func addRestaurantAtCurrentLocation() {
        // 현재 위치를 사용하거나, 없으면 기본 위치 사용
        let coordinate = locationDelegate.userLocation ?? CLLocationCoordinate2D(latitude: 37.5665, longitude: 126.9780)
        selectedCoordinate = coordinate
        selectedMapItem = nil
        logger.info("현재 위치에 식당 추가 시작: 위도=\(coordinate.latitude), 경도=\(coordinate.longitude)")
        showingAddSheet = true
    }

    private func performSearch() {
        guard !searchText.isEmpty, searching == nil else { return }

        logger.info("장소 검색 시작: \(searchText)")

        if isUsingKakaoSearch {
            // 카카오 키워드 검색
            searching = .name
            Task {
                do {
                    let result = try await kakaoService.searchByKeyword(
                        query: searchText,
                        coordinate: locationDelegate.userLocation,
                        radius: 20000,
                        size: 15
                    )

                    await MainActor.run {
                        searching = nil
                        // 카카오 검색 결과를 별도로 저장 (파란색으로 표시될 것)
                        kakaoSearchResults = result.documents
                        logger.info("✅ 카카오 키워드 검색 완료: \(result.documents.count)개 (파란색으로 표시)")

                        // 카카오에 없으면 Apple 지도로 한 번 더 — 한국을 보고 있어도 해외 식당 이름을 찾을 수 있게
                        if result.documents.isEmpty {
                            searchApple(anywhere: true)
                            return
                        }

                        // 첫 번째 결과로 지도 이동 및 줌인
                        if let firstPlace = result.documents.first(where: \.coordinate.isMappable) {
                            // 애니메이션과 함께 이동 (줌인된 상태 유지)
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) {
                                position = .region(MKCoordinateRegion(
                                    center: firstPlace.coordinate,
                                    span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
                                ))
                            }

                            logger.info("📍 지도를 '\(firstPlace.placeName)'로 이동 및 줌인")

                            // 검색 텍스트 초기화
                            searchText = ""
                        }
                    }
                } catch {
                    logger.error("❌ 카카오 검색 실패: \(error.localizedDescription) — Apple 지도로 찾는다")
                    await MainActor.run {
                        searching = nil
                        searchApple(anywhere: false)
                    }
                }
            }
        } else {
            searchApple(anywhere: false)
        }
    }

    /// Apple 지도 검색. `anywhere` 면 지금 보는 곳에 매이지 않고 온 세계에서 찾는다.
    /// Apple 이 못 찾거나 결과가 적으면 Foursquare 로 채운다(키가 있는 빌드 · 한국 밖).
    private func searchApple(anywhere: Bool) {
        let searchText = searchText
        guard !searchText.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchText
        // 지금 보는 지도 근처부터 찾는다
        if !anywhere, let mapRegion { request.region = mapRegion }
        let near = mapRegion?.center ?? locationDelegate.userLocation

        searching = .name
        Task { @MainActor in
            defer { searching = nil }
            var items: [MKMapItem] = []
            var failure: Error?
            do {
                items = try await MKLocalSearch(request: request).start().mapItems
            } catch let error as MKError where error.code == .placemarkNotFound {
                // Apple 지도는 못 찾은 것도 오류로 돌려준다 — '결과 없음'이다
            } catch {
                failure = error
                logger.error("검색 실패: \(error.localizedDescription)")
            }

            var more: [MKMapItem] = []
            let outsideKorea = near.map { !KakaoLocalSearchService.covers($0) } ?? true
            if items.count < 3, FoursquareSearchService.isAvailable, anywhere || outsideKorea {
                let known = Set(items.compactMap { $0.name?.lowercased() })
                more = await FoursquareSearchService.search(searchText, near: near)
                    .filter { !known.contains(($0.name ?? "").lowercased()) }
            }

            if items.isEmpty, more.isEmpty, let failure {
                errorMessage = String(localized: "검색 실패\n\n\(failure.localizedDescription)\n\n인터넷 연결을 확인하거나\n다른 키워드로 시도해주세요.")
                showingError = true
                return
            }
            searchResults = items
            foursquareResults = more
            lastSearchQuery = searchText
            logger.info("검색 결과: Apple \(items.count)개 · Foursquare \(more.count)개")
            guard !items.isEmpty || !more.isEmpty else {
                errorMessage = String(localized: "'\(searchText)' 검색 결과가 없습니다.\n\n다른 키워드로 시도해보세요.")
                showingError = true
                return
            }
            isSearchingManual = true
            // 첫 번째 결과로 지도 이동
            if let first = (items + more).first(where: \.placemark.coordinate.isMappable) {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.5)) {
                    position = .region(MKCoordinateRegion(
                        center: first.placemark.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
                    ))
                }
            }
        }
    }

    private func selectSearchResult(_ mapItem: MKMapItem) {
        logger.info("검색 결과 선택: \(mapItem.name ?? "이름 없음")")

        // Foursquare 결과는 그대로 저장할 수 없다 — Apple 지도의 같은 집으로 바꾼 뒤 연다
        if foursquareResults.contains(mapItem) {
            let query = lastSearchQuery
            Task { @MainActor in
                let storable = await FoursquareSearchService.storable(mapItem, query: query)
                foursquareResults = []
                openAddSheet(for: storable)
            }
            return
        }
        openAddSheet(for: mapItem)
    }

    private func openAddSheet(for mapItem: MKMapItem) {
        // 좌표를 쓸 수 없는 결과면 지도는 그대로 두고 추가 화면만 연다 (추가 화면이 기본 위치에서 시작한다)
        let coordinate = mapItem.placemark.coordinate
        if coordinate.isMappable {
            selectedCoordinate = coordinate
            temporaryPin = coordinate

            // 선택한 위치로 지도 이동
            position = .region(MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            ))
        } else {
            selectedCoordinate = nil
            temporaryPin = nil
        }
        selectedMapItem = mapItem

        isSearchingManual = false
        searchText = ""
        showingAddSheet = true
    }

    // MARK: - Kakao Search Methods

    private func searchKakaoPlaces(in region: MKCoordinateRegion) {
        searching = .nearby
        logger.info("🔍 카카오 주변 장소 검색 시작")

        Task {
            do {
                // 반경 계산 (span을 미터로 변환)
                // 유한한 값으로 먼저 자른 뒤에 Int 로 바꾼다 (NaN · 무한대를 Int 로 바꾸면 죽는다). 최대 20km
                let meters = region.span.latitudeDelta * 111_000 / 2  // 1도 ≈ 111km
                let clampedRadius = meters.isFinite ? Int(min(max(meters, 1), 20000)) : 20000

                let places = try await kakaoService.searchNearbyPlaces(
                    coordinate: region.center,
                    radius: clampedRadius
                )

                await MainActor.run {
                    // 누른 자리의 주변 장소로 바꾼다. 예전에는 누를 때마다 쌓아 핀이 끝없이 늘었고,
                    // 지도는 화면이 바뀔 때마다 그 핀을 모두 다시 맞춰 보느라 메인 스레드를 붙잡았다(0x8BADF00D).
                    kakaoPlaces = places
                    logger.info("✅ 카카오 검색 완료: \(kakaoPlaces.count)개 장소")

                    // 자동 주변 검색에서는 지도를 강제로 이동하지 않음
                    // 사용자가 원하는 위치를 보고 있을 수 있으므로

                    searching = nil
                }
            } catch {
                logger.error("❌ 카카오 검색 실패: \(error.localizedDescription)")
                await MainActor.run {
                    searching = nil

                    // 자동 검색 실패 시에는 조용히 처리 (알림 없음)
                    // 사용자가 직접 검색한 경우에만 알림 표시
                    if let kakaoError = error as? KakaoSearchError {
                        switch kakaoError {
                        case .noAPIKey:
                            // API 키 누락은 한 번만 알림
                            errorMessage = String(localized: "카카오 API 키가 설정되지 않았습니다.\n\n좌측 상단에서 Apple Maps로 전환하거나,\nInfo.plist에 KAKAO_REST_API_KEY를 추가해주세요.")
                            showingError = true
                        case .httpError(401):
                            // 401 에러도 한 번만 알림
                            errorMessage = String(localized: "카카오 API 인증 실패\n\nApple Maps 모드로 전환하거나,\nAPI 키를 확인해주세요.")
                            showingError = true
                        default:
                            // 다른 에러는 로그만 (UI 알림 없음)
                            break
                        }
                    }
                }
            }
        }
    }

}

// MARK: - Supporting Views

struct TemporaryPinView: View {
    var body: some View {
        Image(systemName: "mappin.circle.fill")
            .font(.system(size: 40))
            .foregroundStyle(.stamp)
            .shadow(radius: 3)
            .accessibilityHidden(true)
    }
}

struct SearchResultPinView: View {
    let mapItem: MKMapItem
    let onTap: () -> Void
    @State private var showingOptions = false

    private var iconName: String {
        if let category = mapItem.pointOfInterestCategory?.rawValue {
            return POICategoryMapper.toIcon(category)
        }
        return "mappin"
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(.soy)
                .frame(width: 32, height: 32)
            Image(systemName: iconName)
                .font(.system(size: 16))
                .foregroundStyle(.cream)
        }
        .shadow(radius: 2)
        .accessibleTap {
            showingOptions = true
        }
        .accessibilityLabel(Text(verbatim: mapItem.name ?? ""))
        .accessibilityValue(Text("검색 결과"))
        .popover(isPresented: $showingOptions, arrowEdge: .bottom) {
                VStack(spacing: 0) {
                    Button {
                        showingOptions = false
                        onTap()
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("식당으로 추가")
                            Spacer()
                        }
                        .padding()
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(width: 200)
                .presentationCompactAdaptation(.popover)
            }
    }
}

struct RestaurantPinView: View {
    let restaurant: Restaurant
    /// 나의 미슐랭 순위 (→ Regular.swift). 순위에 없으면 nil.
    var rank: Int? = nil
    /// 아이패드 목록에서 고른 식당이면 크게, 테두리를 강조 색으로
    var isFocused = false
    let onTap: () -> Void
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    var body: some View {
        // 지워진 식당의 핀이 한 박자 남아 다시 그려져도 모델을 읽지 않는다
        if !restaurant.isGone {
            if newDesign { pin } else { legacyPin }
        }
    }

    /// 지금 화면의 핀 (새 디자인을 켜지 않았을 때): 흰 테 · 나의 미슐랭 순위 · 책갈피.
    /// 새 디자인을 모두에게 내는 배포에서 지운다.
    private var legacyPin: some View {
        // 지도 위라 흰 바탕과 그림자를 깐다.
        LegacyRankedStamp(restaurant: restaurant, rank: rank, size: 40)
            .background(.background, in: Circle())
            .overlay(Circle().stroke(isFocused ? Color.accentColor : .white, lineWidth: isFocused ? 4 : 2))
            .shadow(radius: 2)
            .scaleEffect(isFocused ? 1.3 : 1)
        // 색을 구별하기 어려우면 저장한 식당 핀에 책갈피를 달아 검색 결과 핀과 모양으로도 가른다
        .overlay(alignment: .topTrailing) {
            if differentiateWithoutColor && rank == nil {
                Image(systemName: "bookmark.fill")
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .padding(3)
                    .background(.black.opacity(0.7), in: Circle())
                    .offset(x: 6, y: -6)
            }
        }
        .accessibleTap(onTap)
        .accessibilityLabel(Text(verbatim: restaurant.name))
        .accessibilityAddTraits(isFocused ? .isSelected : [])
        .accessibilityValue(rank.map { Text(verbatim: restaurant.michelinTitle(rank: $0)) } ?? Text("저장한 식당"))
    }

    private var pin: some View {
        // 지도 핀도 도장이다 (→ VisitStamp.swift). 숫자는 다녀온 횟수(한 번은 체크), 별은 인생 맛집, 빈 테는 가볼 곳.
        VisitStamp(restaurant: restaurant, size: 40)
            .overlay(alignment: .bottomLeading) { PlaceKindMark(kind: restaurant.placeKind, size: 40) }
            .overlay { if isFocused { Circle().strokeBorder(.ink, lineWidth: 3).padding(-4) } }
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            .scaleEffect(isFocused ? 1.2 : 1)
            .accessibleTap(onTap)
            .accessibilityLabel(Text(verbatim: restaurant.name))
            .accessibilityAddTraits(isFocused ? .isSelected : [])
            .accessibilityValue(Text(verbatim: restaurant.stampLine(rank: rank)))
    }
}

// MARK: - 지도에서 고른 식당 카드

/// 핀을 누르면 아래에 뜨는 카드: 도장 · 이름 · 한 줄 · "오늘 다녀왔어요 · 도장 찍기". 카드를 누르면 자세히.
struct PickedRestaurantCard: View {
    let restaurant: Restaurant
    /// 이 집에 함께 간 사람 (함께한 사람으로 보기를 켰을 때만).
    var companions: [String] = []
    let onOpen: () -> Void
    let onStamp: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 4) {
                HStack(spacing: 12) {
                    VisitStamp(restaurant: restaurant, size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: restaurant.name)
                            .font(.headline)
                            .foregroundStyle(.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        StampSummaryLine(restaurant: restaurant)
                        if !companions.isEmpty {
                            Label {
                                Text(verbatim: companions.formatted(.list(type: .and)))
                            } icon: {
                                Image(systemName: "person.2.fill")
                            }
                            .font(.body)
                            .foregroundStyle(.stampText)
                            .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
                .accessibleTap(onOpen)

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.subInk)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("닫기"))
                .padding(.top, -8)
                .padding(.trailing, -8)
            }
            Button(action: onStamp) { StampTodayLabel() }
                .buttonStyle(.stamp)
        }
        .padding(14)
        .background(.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 3)
    }
}

/// "인생 맛집 · 도장 9개 · ★ 5.0" — 단계 · 도장 수 · 평균 별점. 가볼 곳은 음식 종류만.
struct StampSummaryLine: View {
    let restaurant: Restaurant

    var body: some View {
        let regular = restaurant.regular
        let hasStamps = !restaurant.isWishlist || !(restaurant.visits ?? []).isEmpty
        (Text(verbatim: restaurant.stampLine(rank: nil))
            + (hasStamps && restaurant.averageRating > 0
               ? Text(verbatim: " · ") + Text(Image(systemName: "star.fill")).foregroundStyle(.starText)
                   + Text(verbatim: " " + restaurant.averageRating.formatted(.number.precision(.fractionLength(1)))).foregroundStyle(.starText)
               : Text(verbatim: "")))
            .font(.subheadline)
            .foregroundStyle(.subInk)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text(verbatim: restaurant.stampLine(rank: nil)))
            .accessibilityValue(hasStamps && restaurant.averageRating > 0
                                ? Text("별점") + Text(verbatim: " \(restaurant.averageRating.formatted(.number.precision(.fractionLength(1))))")
                                : Text(verbatim: ""))
            .id(regular.days)
    }
}

extension Restaurant {
    /// "인생 맛집 · 도장 9개" (순위가 있으면 "· 나의 미슐랭 1위" 까지). 가볼 곳은 "가볼 곳 · 음식 종류".
    func stampLine(rank: Int?) -> String {
        if isWishlist && (visits ?? []).isEmpty {
            return [RestaurantListType.wishlist.displayName, foodCategory.localizedName].joined(separator: " · ")
        }
        let regular = regular
        var parts = [regular.title]
        if regular.days > 1 {
            parts.append(String(localized: "도장 \(regular.days)개", comment: "Number of stamps (visits on different days) at a restaurant"))
        }
        if let rank { parts.append(michelinTitle(rank: rank)) }
        return parts.joined(separator: " · ")
    }

    /// 가볼 곳에 도장을 찍었으면(방문을 적었으면) 다녀온 곳으로 옮긴다.
    @MainActor
    func settleAfterStamp() {
        guard !isGone, isWishlist, !(visits ?? []).filter({ !$0.isDeleted }).isEmpty else { return }
        isWishlist = false
        modelContext?.saveNow()
    }
}

// MARK: - SearchResultsView
struct SearchResultsView: View {
    let searchResults: [MKMapItem]
    /// Foursquare 에서 온 결과 — 약관상 Apple 결과와 섞지 않고 따로 묶고 출처를 단다.
    var foursquareResults: [MKMapItem] = []
    let onSelect: (MKMapItem) -> Void
    let onViewOnMap: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 버튼 영역
                HStack(spacing: 12) {
                    Button {
                        onViewOnMap()
                    } label: {
                        HStack {
                            Image(systemName: "map.fill")
                            Text("지도에서 보기")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(.stamp)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    Button {
                        onDismiss()
                    } label: {
                        HStack {
                            Image(systemName: "xmark.circle.fill")
                            Text("목록 닫기")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(.gray.opacity(0.2))
                        .foregroundStyle(.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                .padding()

                Divider()

                // 검색 결과 리스트 — Apple 결과와 Foursquare 결과는 따로 묶는다
                List {
                    Section {
                        ForEach(searchResults, id: \.self, content: row)
                    }
                    if !foursquareResults.isEmpty {
                        Section {
                            ForEach(foursquareResults, id: \.self, content: row)
                        } header: {
                            FoursquareCredit()
                        }
                    }
                }
            }
            .navigationTitle("검색 결과 \(searchResults.count + foursquareResults.count)개")
            .inlineNavigationTitle()
        }
    }

    private func row(_ item: MKMapItem) -> some View {
        Button {
            onSelect(item)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name ?? String(localized: "이름 없음"))
                    .font(.headline)
                    .foregroundStyle(.primary)

                if let address = item.placemark.title {
                    Text(address)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if let category = item.pointOfInterestCategory?.rawValue {
                    Text(POICategoryMapper.displayName(category))
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.chip)
                        .foregroundStyle(.subInk)
                        .clipShape(Capsule())
                }
            }
            .padding(.vertical, 4)
        }
    }
}

/// Foursquare 출처 표시 — 결과 목록 묶음 머리와 지도 위에 단다 (약관 2.2: 자료가 보이는 모든 화면).
struct FoursquareCredit: View {
    var body: some View {
        Text(verbatim: "Powered by Foursquare")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.regularMaterial, in: Capsule())
    }
}

// MARK: - POIDetailView
struct POIDetailView: View {
    let mapItem: MKMapItem
    let onAddRestaurant: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                // 최소한의 정보도 없으면 오류로 보인다
                if mapItem.name == nil && mapItem.placemark.title == nil {
                    errorView
                } else {
                    contentView
                }
            }
            .navigationTitle("장소 정보")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.gray)
                    }
                    .accessibilityLabel(Text("닫기"))
                }
            }
        }
    }

    private var errorView: some View {
        VStack(spacing: 24) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 60))
                .foregroundStyle(.stampText)

            VStack(spacing: 8) {
                Text("정보를 불러올 수 없습니다")
                    .font(.headline)

                Text("지도를 이동하거나 다른 장소를 선택한 후\n다시 시도해주세요")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var contentView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // 장소 이름
                VStack(alignment: .leading, spacing: 8) {
                    Text(mapItem.name ?? String(localized: "이름 없음"))
                        .font(.title2)
                        .fontWeight(.bold)

                    if let category = mapItem.pointOfInterestCategory?.rawValue {
                        Text(POICategoryMapper.displayName(category))
                            .font(.subheadline)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(.chip)
                            .foregroundStyle(.subInk)
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal)

                Divider()

                // 주소
                if let address = mapItem.placemark.title {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("주소", systemImage: "location.fill")
                            .font(.headline)
                        Text(address)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal)
                }

                // 전화번호
                if let phone = mapItem.phoneNumber {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("전화번호", systemImage: "phone.fill")
                            .font(.headline)
                        // 번호로 바꿀 수 없는 문자열이면 누를 수 없는 글자로 보인다 (강제로 풀지 않는다)
                        if let call = URL(string: "tel:\(phone.filter { $0.isASCII && ($0.isNumber || $0 == "+") })") {
                            Link(phone, destination: call)
                                .font(.body)
                        } else {
                            Text(phone)
                                .font(.body)
                        }
                    }
                    .padding(.horizontal)
                }

                // URL
                if let url = mapItem.url {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("웹사이트", systemImage: "safari.fill")
                            .font(.headline)
                        Link(url.absoluteString, destination: url)
                            .font(.body)
                            .lineLimit(1)
                    }
                    .padding(.horizontal)
                }

                Spacer(minLength: 20)

                // 한 번에 가볼 곳에 저장 — 나머지는 나중에 식당 자세히에서 적는다
                QuickSaveButton(
                    name: mapItem.name ?? "",
                    address: mapItem.restaurantAddress,
                    phone: mapItem.phoneNumber ?? "",
                    category: mapItem.pointOfInterestCategory.map { POICategoryMapper.toKorean($0.rawValue) } ?? "",
                    categoryHints: [mapItem.pointOfInterestCategory?.rawValue ?? "", mapItem.name ?? ""],
                    coordinate: mapItem.placemark.coordinate
                )
                .padding(.horizontal)

                // 식당으로 추가 버튼
                Button {
                    onAddRestaurant()
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("내 식당 목록에 추가")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.stamp)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
    }
}

// MARK: - Kakao Place Views

struct KakaoSearchResultPinView: View {
    let place: KakaoPlace
    let onTap: () -> Void

    private var iconName: String {
        if place.categoryGroupCode == "FD6" {
            return "fork.knife"
        } else if place.categoryGroupCode == "CE7" {
            return "cup.and.saucer.fill"
        }
        return "mappin.circle.fill"
    }

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                // 간장색 외곽 링 (검색 결과 강조)
                Circle()
                    .stroke(.soy, lineWidth: 3)
                    .frame(width: 40, height: 40)

                // 내부 원
                Circle()
                    .fill(.soy)
                    .frame(width: 36, height: 36)

                // 흰색 내부 원
                Circle()
                    .fill(.white)
                    .frame(width: 32, height: 32)

                // 아이콘
                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.soy)
            }
            .shadow(color: .black.opacity(0.35), radius: 4)
        }
        .accessibleTap(onTap)
        .accessibilityLabel(Text(verbatim: place.placeName))
        .accessibilityValue(Text("검색 결과"))
    }
}

struct KakaoPlacePinView: View {
    let place: KakaoPlace
    let onTap: () -> Void

    private var iconName: String {
        if place.categoryGroupCode == "FD6" {
            return "fork.knife"
        } else if place.categoryGroupCode == "CE7" {
            return "cup.and.saucer.fill"
        }
        return "mappin.circle.fill"
    }

    /// 흰 원 위라 다크에서도 간장색 그대로 (주변 장소는 도장과 달리 색이 없다).
    private var iconColor: Color { .soy }

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                Circle()
                    .fill(.white)
                    .frame(width: 32, height: 32)
                Image(systemName: iconName)
                    .font(.system(size: 18))
                    .foregroundStyle(iconColor)
            }
            .shadow(radius: 2)
        }
        .accessibleTap(onTap)
        .accessibilityLabel(Text(verbatim: place.placeName))
    }
}

struct KakaoPlaceDetailView: View {
    let place: KakaoPlace
    let onAddRestaurant: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // 장소 이름
                    Text(place.placeName)
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.horizontal)

                    Divider()

                    // 카테고리 상세
                    VStack(alignment: .leading, spacing: 8) {
                        Label("카테고리", systemImage: "tag.fill")
                            .font(.headline)
                        Text(place.categoryName)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal)

                    // 주소
                    if !place.roadAddressName.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("도로명 주소", systemImage: "location.fill")
                                .font(.headline)
                            Text(place.roadAddressName)
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal)
                    }

                    if !place.addressName.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("지번 주소", systemImage: "mappin.circle")
                                .font(.headline)
                            Text(place.addressName)
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal)
                    }

                    // 전화번호
                    if !place.phone.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("전화번호", systemImage: "phone.fill")
                                .font(.headline)
                            if let call = URL(string: "tel:\(place.phone.filter { $0.isASCII && ($0.isNumber || $0 == "+") })") {
                                Link(place.phone, destination: call)
                                    .font(.body)
                            } else {
                                Text(place.phone)
                                    .font(.body)
                            }
                        }
                        .padding(.horizontal)
                    }

                    // 거리
                    if !place.distance.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("현재 위치에서", systemImage: "location.circle")
                                .font(.headline)
                            Text("\(place.distance)m")
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal)
                    }

                    Spacer(minLength: 20)

                    // 한 번에 가볼 곳에 저장 — 나머지는 나중에 식당 자세히에서 적는다
                    QuickSaveButton(
                        name: place.placeName,
                        address: !place.roadAddressName.isEmpty ? place.roadAddressName : place.addressName,
                        phone: place.phone,
                        category: place.categoryGroupName,
                        categoryHints: [place.categoryName, place.placeName],
                        coordinate: place.coordinate
                    )
                    .padding(.horizontal)

                    // 식당으로 추가 버튼
                    Button {
                        onAddRestaurant()
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("내 식당 목록에 추가")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(.stamp)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle("장소 정보")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.gray)
                    }
                    .accessibilityLabel(Text("닫기"))
                }
            }
        }
    }
}

// MARK: - 지도에서 바로 저장

extension MKMapItem {
    /// 식당 주소로 쓸 글: 길 이름 · 번지 · 동네, 없으면 지도가 주는 한 줄 주소.
    var restaurantAddress: String {
        let parts = [placemark.thoroughfare, placemark.subThoroughfare, placemark.locality].compactMap { $0 }
        return parts.isEmpty ? (placemark.title ?? "") : parts.joined(separator: " ")
    }
}

/// 장소 정보에서 한 번 눌러 '가볼 곳' 에 저장한다. 이름 · 주소 · 전화번호 · 음식 종류는 장소에서 채우고,
/// 별점 · 메뉴 · 메모는 나중에 식당 자세히에서 적는다. 이미 저장한 곳(이름이 같고 100m 안)이면 저장했다고만 보인다.
struct QuickSaveButton: View {
    let name: String
    let address: String
    let phone: String
    let category: String
    let categoryHints: [String]
    let coordinate: CLLocationCoordinate2D

    @Environment(\.modelContext) private var modelContext
    @Query private var savedRestaurants: [Restaurant]
    @State private var purchases = Purchases.shared
    @State private var paywallFeature: RestaurantFeature?
    @State private var pendingSave = false
    @State private var justSaved = false
    @State private var saveFailed = false

    private var alreadySaved: Bool {
        guard coordinate.isMappable else { return false }
        let here = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        return savedRestaurants.contains { restaurant in
            !restaurant.isGone && restaurant.name == name && restaurant.coordinate.isMappable
                && CLLocation(latitude: restaurant.coordinate.latitude, longitude: restaurant.coordinate.longitude)
                    .distance(from: here) < 100
        }
    }

    var body: some View {
        Group {
            if justSaved || alreadySaved {
                Label(justSaved ? "가볼 곳에 저장했어요" : "이미 저장한 식당이에요", systemImage: "checkmark.circle.fill")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .foregroundStyle(.stampText)
                    .background(.stampText.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else {
                Button {
                    if purchases.canAddRestaurant(having: savedRestaurants.count) {
                        save()
                    } else {
                        paywallFeature = .restaurants
                    }
                } label: {
                    Label("가볼 곳에 저장", systemImage: "bookmark.fill")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding()
                        .foregroundStyle(.ink)
                        .background(.chip)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .disabled(name.isEmpty || !coordinate.isMappable)
            }
        }
        // Vision Pro 에는 손끝 진동이 없다 (visionOS 2 에는 이 API 도 없다)
        #if !os(visionOS)
        .sensoryFeedback(.success, trigger: justSaved)
        #endif
        .saveFailureAlert($saveFailed)
        .sheet(item: $paywallFeature, onDismiss: {
            // Plus 를 열고 돌아왔으면 하던 저장을 마친다
            if pendingSave, purchases.canAddRestaurant(having: savedRestaurants.count) { save() }
            pendingSave = false
        }) { feature in
            PaywallView(highlight: feature)
                .onAppear { pendingSave = feature == .restaurants }
        }
    }

    private func save() {
        guard !justSaved, !alreadySaved else { return }
        let restaurant = Restaurant(
            name: name,
            address: address,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            category: category,
            phoneNumber: phone,
            categoryIcon: POICategoryMapper.toIcon(category),
            foodCategory: FoodCategoryRepository.guess(from: categoryHints + [category]),
            listType: .wishlist
        )
        modelContext.insert(restaurant)
        do {
            try modelContext.save()
            justSaved = true
            RestaurantEvents.saved(from: .map)
        } catch {
            // 이번에 넣은 것만 걷어 낸다 (rollback 은 다른 화면의 고침까지 버린다)
            modelContext.delete(restaurant)
            saveFailed = true
        }
    }
}

// MARK: - LocationDelegate
class LocationDelegate: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var userLocation: CLLocationCoordinate2D?
    @Published var locationUpdated = false
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined

    private let logger = Logger(subsystem: "com.restaurantmap", category: "Location")

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        authorizationStatus = manager.authorizationStatus
        logger.info("LocationDelegate 초기화됨")
    }

    func requestLocation() {
        #if DEBUG
        if ScreenshotScene.current != nil { return }  // 스크린샷 장면에는 권한 창이 없어야 한다
        #endif
        logger.info("위치 권한 요청 시작")
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        logger.info("위치 업데이트 성공: 위도=\(location.coordinate.latitude), 경도=\(location.coordinate.longitude), 정확도=\(location.horizontalAccuracy)m")
        userLocation = location.coordinate
        locationUpdated.toggle()
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        logger.error("위치 가져오기 실패: \(error.localizedDescription)")
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        #if DEBUG
        if ScreenshotScene.current != nil { return }  // 스크린샷 장면에는 권한 창이 없어야 한다
        #endif
        let status = manager.authorizationStatus
        authorizationStatus = status
        logger.info("위치 권한 상태 변경: \(String(describing: status))")

        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            logger.info("위치 권한 승인됨, 위치 업데이트 시작")
            manager.startUpdatingLocation()
        case .denied, .restricted:
            logger.warning("위치 권한이 거부되었습니다")
        case .notDetermined:
            logger.info("위치 권한 미결정, 권한 요청")
            manager.requestWhenInUseAuthorization()
        @unknown default:
            logger.warning("알 수 없는 위치 권한 상태")
            break
        }
    }
}

#Preview {
    MapView(restaurants: [])
        .modelContainer(for: Restaurant.self, inMemory: true)
}
