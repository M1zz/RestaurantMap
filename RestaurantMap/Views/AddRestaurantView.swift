import SwiftUI
import MapKit
import SwiftData
import OSLog
import LeeoKit

struct AddRestaurantView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let coordinate: CLLocationCoordinate2D?
    let mapItem: MKMapItem?
    let initialName: String?
    let initialAddress: String?
    let initialPhone: String?
    let initialCategory: String?

    @State private var name = ""
    @State private var address = ""
    @State private var notes = ""
    @State private var rating = 0
    /// 첫 방문의 100점 점수 (→ VisitScore.swift)
    @State private var score: Int?
    @State private var category = ""
    @State private var phoneNumber = ""
    @State private var visitDate = Date()
    @State private var menuItem = "" // 첫 방문 시 먹은 메뉴
    /// 첫 방문 사진 — 먹은 것을 글 대신 사진으로 남긴다. 고르면 첫 방문 기록이 생긴다.
    @State private var selectedPhotos: [PlatformImage] = []
    @State private var saveFailed = false
    @State private var foodCategory: FoodCategory = FoodCategoryRepository.builtInCategories[0]
    @State private var listType: RestaurantListType = .visited // 가본곳/가볼곳 구분

    @State private var selectedCoordinate: CLLocationCoordinate2D
    @State private var region: MKCoordinateRegion
    @State private var showingMap = false
    /// 지도에서 자리를 직접 골랐나. 골랐으면 늦게 잡힌 지금 위치가 덮어쓰지 않는다.
    @State private var pickedOnMap = false
    /// 주소를 적지 않았을 때 꽂을 자리 — 지금 있는 곳, 모르면 서울시청.
    @State private var startingSpot: CLLocationCoordinate2D
    /// 자리를 찾아본 주소 (→ AddressSpot).
    @State private var checkedAddress = ""
    /// 적은 주소로 정확한 자리를 찾지 못했다. 저장은 막지 않고 핀을 확인해 달라고 알린다.
    @State private var spotNeedsCheck = false
    @State private var isSaving = false

    /// 무료 한도(식당 30곳)를 세는 데 쓴다. 가본 곳 · 가볼 곳을 합친다.
    @Query private var savedRestaurants: [Restaurant]
    @State private var purchases = Purchases.shared
    @State private var paywallFeature: RestaurantFeature?
    @State private var pendingSave = false
    /// 이미 저장한 같은 집이 있는데도 새 식당으로 따로 저장할지.
    @State private var savesSeparately = false

    /// 적은 이름 · 주소 · 자리로 이미 저장한 같은 집 (→ SamePlace.swift).
    private var savedPlace: Restaurant? {
        savedRestaurants.samePlace(name: name, address: address, coordinate: selectedCoordinate, within: SamePlace.likely)
    }

    /// 이번 기록이 들어갈 식당. nil 이면 새 식당을 만든다.
    private var target: Restaurant? { savesSeparately ? nil : savedPlace }

    private var canSave: Bool { target != nil || purchases.canAddRestaurant(having: savedRestaurants.count) }

    /// 빈 칸으로 열었을 때(목록의 +) 지금 위치 근처 식당을 띄워 고르면 채운다 (→ NearbyRestaurants).
    @StateObject private var locator = LocationDelegate()
    @State private var nearby: [MKMapItem] = []
    @State private var nearbyState = NearbyState.idle
    @State private var nearbyCenter: CLLocation?
    @State private var pickedNearby: MKMapItem?

    private enum NearbyState { case idle, locating, searching, done, denied }

    /// 장소 정보 없이 빈 칸으로 열었나.
    private var startsBlank: Bool { mapItem == nil && initialName == nil }

    private let logger = Logger(subsystem: "com.restaurantmap", category: "AddRestaurant")


    init(
        coordinate: CLLocationCoordinate2D?,
        mapItem: MKMapItem? = nil,
        initialName: String? = nil,
        initialAddress: String? = nil,
        initialPhone: String? = nil,
        initialCategory: String? = nil,
        visitDate: Date? = nil
    ) {
        // 다른 앱(세끼)이 넘긴 끼니면 그날로 연다
        if let visitDate { _visitDate = State(initialValue: visitDate) }
        self.coordinate = coordinate
        self.mapItem = mapItem
        self.initialName = initialName
        self.initialAddress = initialAddress
        self.initialPhone = initialPhone
        self.initialCategory = initialCategory

        // 지도에 찍을 수 없는 좌표(범위 밖 · NaN)로 지도 영역을 만들면 죽는다 — 그런 좌표는 기본 위치로 바꾼다
        let initialCoordinate = coordinate.flatMap { $0.isMappable ? $0 : nil }
            ?? CLLocationCoordinate2D(latitude: 37.5665, longitude: 126.9780)
        _selectedCoordinate = State(initialValue: initialCoordinate)
        _startingSpot = State(initialValue: initialCoordinate)
        _region = State(initialValue: MKCoordinateRegion(
            center: initialCoordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
        ))

        // 초기값이 직접 전달된 경우 (카카오 장소 정보)
        if let initialName = initialName {
            _name = State(initialValue: initialName)
        }
        if let initialAddress = initialAddress {
            _address = State(initialValue: initialAddress)
        }
        if let initialPhone = initialPhone {
            _phoneNumber = State(initialValue: initialPhone)
        }
        if let initialCategory = initialCategory {
            _category = State(initialValue: initialCategory)
        }

        // 장소의 분류 · 이름으로 음식 종류를 미리 고른다 (고를 수 있게 그대로 둔다)
        let hints = [initialCategory, initialName, mapItem?.pointOfInterestCategory?.rawValue, mapItem?.name].compactMap { $0 }
        if !hints.isEmpty {
            _foodCategory = State(initialValue: FoodCategoryRepository.guess(from: hints))
        }

        // MKMapItem이 있으면 자동으로 정보 채우기 (초기값이 없을 때만)
        if let mapItem = mapItem, initialName == nil {
            _name = State(initialValue: mapItem.name ?? "")

            if initialAddress == nil {
                _address = State(initialValue: mapItem.restaurantAddress)
            }

            // 전화번호
            if let phone = mapItem.phoneNumber, initialPhone == nil {
                _phoneNumber = State(initialValue: phone)
            }

            // 카테고리 (한글로 매핑)
            if let poiCategory = mapItem.pointOfInterestCategory?.rawValue, initialCategory == nil {
                _category = State(initialValue: POICategoryMapper.toKorean(poiCategory))
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            Form {
                if startsBlank && nearbyState != .idle {
                    nearbySection
                }

                if let savedPlace { savedPlaceSection(savedPlace) }

                // 식당에 남는 것
                Section {
                    FoodCategoryPicker(selection: $foodCategory)

                    TextField("식당 이름", text: $name)
                    TextField("주소", text: $address)
                    TextField("카테고리 (예: 한식, 중식)", text: POICategoryMapper.editable($category))
                    TextField("전화번호", text: $phoneNumber)
                        .keyboard(.phonePad)
                    Button { showingMap = true } label: {
                        Label("위치 고치기", systemImage: "map")
                    }
                    .foregroundStyle(.stampText)
                } header: {
                    Text("기본 정보")
                } footer: {
                    if spotNeedsCheck {
                        Text("주소만으로는 정확한 자리를 알기 어려워요. 위치 고치기에서 핀을 확인해 주세요.")
                            .font(.body)
                    }
                }

                // 이번 방문에 남는 것
                Section("방문 정보") {
                    // 가본곳/가볼곳 선택
                    Picker("구분", selection: $listType) {
                        Text(RestaurantListType.visited.displayName).tag(RestaurantListType.visited)
                        Text(RestaurantListType.wishlist.displayName).tag(RestaurantListType.wishlist)
                    }
                    .pickerStyle(.segmented)

                    if listType == .visited {
                        DatePicker("방문 날짜", selection: $visitDate, displayedComponents: .date)

                        TextField("먹은 메뉴 (예: 불고기정식, 마르게리따 피자)", text: $menuItem)

                        VStack(alignment: .leading) {
                            Text("별점")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            HStack(spacing: 8) {
                                ForEach(1..<6) { index in
                                    Image(systemName: index <= rating ? "star.fill" : "star")
                                        .foregroundStyle(index <= rating ? .starText : .stampRing)
                                        .font(.system(size: 24))
                                        .accessibleStar(index, rating: rating) {
                                            rating = index
                                        }
                                }
                            }
                        }
                    }
                }

                if listType == .visited {
                    // 먹은 것이 많으면 글보다 사진이 빠르다 — 방문을 따로 열지 않고 여기서 바로 붙인다
                    Section {
                        VisitPhotosField(selectedImages: $selectedPhotos)
                    } header: {
                        Text("사진")
                    } footer: {
                        Text("먹은 것을 사진으로 남겨요. 첫 방문 기록에 들어가요.")
                    }

                    VisitScoreSection(score: $score, stars: rating)
                }

                // 가본 곳의 메모는 그날의 방문에, 가볼 곳의 메모는 식당에 남는다
                Section(listType == .visited ? "방문 메모" : "식당 메모") {
                    TextEditor(text: $notes)
                        .accessibilityLabel(Text(listType == .visited ? "방문 메모" : "식당 메모"))
                        .frame(minHeight: 100)
                }
            }
            #if !os(visionOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .navigationTitle("식당 추가")
            .saveFailureAlert($saveFailed)
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소", systemImage: "xmark") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", systemImage: "checkmark") {
                        isSaving = true
                        Task {
                            // 주소를 적자마자 저장해도 그 주소에 꽂힌다
                            await placeAtTypedAddress()
                            isSaving = false
                            if canSave {
                                saveRestaurant()
                            } else {
                                // 적은 내용은 그대로 둔다. Plus 를 열고 돌아오면 바로 저장된다.
                                paywallFeature = .restaurants
                            }
                        }
                    }
                    .disabled(name.isEmpty || address.isEmpty || isSaving)
                }
            }
            .onChange(of: locator.userLocation?.latitude) { _, _ in
                guard nearbyState == .locating, let here = locator.userLocation else { return }
                if here.isMappable {
                    startingSpot = here
                    if !pickedOnMap, pickedNearby == nil {
                        move(to: here)
                        // 지금 위치를 모르고 찾은 주소는 다시 찾는다
                        checkedAddress = ""
                        Task { await placeAtTypedAddress() }
                    }
                }
                searchNearby(around: here)
            }
            .task(id: address) {
                try? await Task.sleep(for: .milliseconds(800))  // 다 적을 때까지 기다린다
                if !Task.isCancelled { await placeAtTypedAddress() }
            }
            .onChange(of: locator.authorizationStatus) { _, status in
                if nearbyState == .locating, status == .denied || status == .restricted { nearbyState = .denied }
            }
            .sheet(isPresented: $showingMap) {
                MapSelectionView(coordinate: Binding(
                    get: { selectedCoordinate },
                    set: { selectedCoordinate = $0; pickedOnMap = true; spotNeedsCheck = false }
                ))
            }
            .sheet(item: $paywallFeature, onDismiss: {
                // 막혀서 페이월에 갔다가 열고 돌아왔으면 하던 저장을 마친다.
                if pendingSave, canSave { saveRestaurant() }
                pendingSave = false
            }) { feature in
                PaywallView(highlight: feature)
                    .onAppear { pendingSave = feature == .restaurants }
            }
            .onAppear {
                startNearbySearch()
                logger.info("AddRestaurantView appeared")
                logger.info("  - coordinate: \(String(describing: coordinate))")
                logger.info("  - foodCategory: \(foodCategory.name)")
            }
        }
        .platformSheet()
    }
    
    // MARK: 이미 저장한 집

    private func savedPlaceSection(_ place: Restaurant) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: place.name)
                    .font(.headline)
                Text(verbatim: [place.listType.displayName, place.hasVisits ? String(localized: "\(place.visitCount)회") : place.address]
                    .filter { !$0.isEmpty }.joined(separator: " · "))
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Toggle("다른 식당으로 따로 저장", isOn: $savesSeparately)
        } header: {
            Text("이미 저장한 식당이에요")
        } footer: {
            if !savesSeparately {
                Text(listType == .visited ? "저장하면 이 식당의 방문 기록으로 들어가요." : "이미 목록에 있어서 새로 만들지 않아요.")
                    .font(.body)
            }
        }
    }

    // MARK: 근처 식당

    @ViewBuilder
    private var nearbySection: some View {
        Section {
            switch nearbyState {
            case .idle:
                EmptyView()
            case .locating, .searching:
                HStack(spacing: 12) {
                    ProgressView()
                    Text("지금 있는 곳 근처 식당을 찾는 중…")
                        .foregroundStyle(.secondary)
                }
            case .denied:
                Text("위치 권한을 주면 지금 있는 식당을 골라 이름과 주소를 바로 채울 수 있어요.")
                    .foregroundStyle(.secondary)
            case .done:
                if nearby.isEmpty {
                    Text("근처에서 식당을 찾지 못했어요. 직접 적어 주세요.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(nearby, id: \.self) { item in
                        Button { fill(from: item) } label: { nearbyRow(item) }
                            .accessibilityAddTraits(pickedNearby == item ? .isSelected : [])
                    }
                }
            }
        } header: {
            Text("혹시 여기인가요?")
        } footer: {
            if nearbyState == .done, !nearby.isEmpty {
                Text("고르면 이름 · 주소 · 전화번호 · 음식 종류를 채워요. 고친 뒤 저장해도 돼요.")
                    .font(.body)
            }
        }
    }

    private func nearbyRow(_ item: MKMapItem) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.name ?? "")
                    .font(.headline)
                    .foregroundStyle(.primary)
                let address = item.restaurantAddress
                if !address.isEmpty {
                    Text(verbatim: address)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            if let nearbyCenter {
                Text(verbatim: NearbyRestaurants.distanceText(NearbyRestaurants.distance(item, from: nearbyCenter)))
                    .foregroundStyle(.secondary)
            }
            if pickedNearby == item {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.stampText)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Rectangle())
    }

    /// 빈 칸으로 열었으면 지금 위치(넘겨받은 좌표가 있으면 그 자리) 근처를 찾는다.
    private func startNearbySearch() {
        guard startsBlank, nearbyState == .idle else { return }
        if let coordinate, coordinate.isMappable {
            searchNearby(around: coordinate)
            return
        }
        switch locator.authorizationStatus {
        case .denied, .restricted:
            nearbyState = .denied
        default:
            nearbyState = .locating
            locator.requestLocation()
        }
    }

    private func searchNearby(around center: CLLocationCoordinate2D) {
        nearbyState = .searching
        nearbyCenter = CLLocation(latitude: center.latitude, longitude: center.longitude)
        Task {
            let found = await NearbyRestaurants.search(around: center)
            nearby = found
            nearbyState = .done
        }
    }

    private func fill(from item: MKMapItem) {
        pickedNearby = item
        name = item.name ?? name
        let address = item.restaurantAddress
        if !address.isEmpty { self.address = address }
        if let phone = item.phoneNumber, !phone.isEmpty { phoneNumber = phone }
        if let raw = item.pointOfInterestCategory?.rawValue {
            category = POICategoryMapper.toKorean(raw)
        }
        foodCategory = FoodCategoryRepository.guess(
            from: [item.pointOfInterestCategory?.rawValue, item.name].compactMap { $0 })
        spotNeedsCheck = false
        let spot = item.placemark.coordinate
        if spot.isMappable { move(to: spot) }
    }

    // MARK: 적은 주소의 자리

    /// 핀 자리를 주소로 정하나. 지도에서 골랐거나, 자리를 알고 연 화면이거나, 근처 식당에서 채운 주소면 그 자리를 둔다.
    private var addressDecidesSpot: Bool {
        guard startsBlank, coordinate?.isMappable != true, !pickedOnMap else { return false }
        return pickedNearby.map { !address.hasPrefix($0.restaurantAddress) } ?? true
    }

    /// 손으로 적은 주소에 핀을 꽂는다. 찾지 못하면 처음 자리에 둔다.
    private func placeAtTypedAddress() async {
        let typed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard addressDecidesSpot, typed != checkedAddress else { return }
        let spot = typed.isEmpty ? nil : await AddressSpot.find(typed, here: locator.userLocation)
        // 찾는 동안 주소를 더 적었거나 자리를 직접 골랐으면 버린다
        guard !Task.isCancelled, addressDecidesSpot,
              typed == address.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        checkedAddress = typed
        spotNeedsCheck = spot.map { !$0.isExact } ?? false
        move(to: spot?.coordinate ?? startingSpot)
    }

    private func move(to spot: CLLocationCoordinate2D) {
        selectedCoordinate = spot
        region.center = spot
    }

    private func saveRestaurant() {
        let isVisit = listType == .visited
        let separated = savesSeparately ? savedPlace : nil
        // 저장에 실패하면 이번에 넣은 것만 걷어 낸다
        var inserted: [any PersistentModel] = []

        let place: Restaurant
        let isNew = target == nil
        if let target {
            place = target
        } else {
            place = Restaurant(
                name: name,
                address: address,
                latitude: selectedCoordinate.latitude,
                longitude: selectedCoordinate.longitude,
                notes: isVisit ? "" : notes,
                rating: isVisit ? rating : 0,
                visitDate: visitDate,
                category: category,
                phoneNumber: phoneNumber,
                categoryIcon: POICategoryMapper.toIcon(category),
                foodCategory: foodCategory,
                listType: listType
            )
            modelContext.insert(place)
            inserted.append(place)
        }
        let before = (phone: place.phoneNumber, notes: place.notes, isWishlist: place.isWishlist)
        if !isNew {
            if place.phoneNumber.isEmpty { place.phoneNumber = phoneNumber }
            if !isVisit, !notes.isEmpty { place.notes = [place.notes, notes].filter { !$0.isEmpty }.joined(separator: "\n") }
        }

        // 가본 곳은 늘 방문을 하나 남긴다 — 날짜 · 별점 · 메뉴 · 사진 · 메모는 식당이 아니라 방문의 것이다
        if isVisit {
            let visit = Visit(restaurant: place, visitDate: visitDate, notes: notes, rating: rating)
            visit.score = score
            modelContext.insert(visit)
            inserted.append(visit)
            let known = Set((place.menus ?? []).map(\.persistentModelID))
            if let menu = place.menu(named: menuItem, in: modelContext) {
                visit.menu = menu
                visit.menuItem = menu.name
                if !known.contains(menu.persistentModelID) { inserted.append(menu) }
            }
            for image in selectedPhotos {
                if let photo = visit.addPhoto(image) { inserted.append(photo) }
            }
            place.isWishlist = false
        }

        // 자동 저장에 맡기지 않는다 — 실패하면 알리고 화면을 닫지 않는다
        do {
            try modelContext.save()
        } catch {
            logger.error("식당 저장 실패: \(error.localizedDescription)")
            // 저장되지 않은 식당을 컨텍스트에 남겨 두면 다시 '저장' 을 누를 때마다 같은 식당이 하나씩 더 생긴다.
            // rollback() 은 같은 컨텍스트에서 아직 저장되지 않은 다른 화면의 고침까지 버리므로, 이번에 넣은 것만 지운다.
            for model in inserted.reversed() { modelContext.delete(model) }
            if !isNew { (place.phoneNumber, place.notes, place.isWishlist) = before }
            saveFailed = true
            return
        }
        if isNew {
            RestaurantEvents.saved(from: .manual)
            // 따로 두겠다고 고른 집을 앱이 다시 합치자고 묻지 않게
            if let separated { SamePlace.keepApart([separated, place]) }
        } else if isVisit {
            LeeoAnalyticsCenter.track(.custom(name: "visit_saved", parameters: [:]))
            Task { await RegularReviews.shared.refreshSnapshot(for: place) }
        }
        dismiss()
    }
}

/// 지도에서 식당 자리를 고른다. 핀은 지도에 꽂혀 있고 누른 자리로만 옮겨 간다 —
/// 화면 가운데를 자리로 삼으면 다 맞춘 뒤 손이 미끄러져도 자리가 바뀐다(사용자 의견, 2026-12-31).
struct MapSelectionView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var coordinate: CLLocationCoordinate2D

    @State private var position: MapCameraPosition
    @State private var selectedLocation: CLLocationCoordinate2D

    private let logger = Logger(subsystem: "com.restaurantmap", category: "MapSelection")

    init(coordinate: Binding<CLLocationCoordinate2D>) {
        _coordinate = coordinate
        _selectedLocation = State(initialValue: coordinate.wrappedValue)
        _position = State(initialValue: .region(MKCoordinateRegion(
            center: coordinate.wrappedValue,
            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
        )))
    }
    
    var body: some View {
        NavigationStack {
            MapReader { map in
                Map(position: $position) {
                    Annotation("위치 선택", coordinate: selectedLocation, anchor: .bottom) {
                        Image(systemName: "mappin")
                            .foregroundStyle(.red)
                            .font(.system(size: 40))
                            .accessibilityIdentifier("locationPin")
                    }
                    .annotationTitles(.hidden)
                }
                .onTapGesture { point in
                    // 쓸 수 없는 자리(지구 바깥 등)는 받지 않는다 — 식당 좌표로 저장된다
                    if let spot = map.convert(point, from: .local), spot.isMappable { selectedLocation = spot }
                }
            }
                .safeAreaInset(edge: .bottom) {
                    Text("지도를 누르면 핀이 옮겨져요")
                        .multilineTextAlignment(.center)
                        .padding()
                        .frame(maxWidth: .infinity)
                        .background(.bar)
                }
                .navigationTitle("위치 선택")
                .inlineNavigationTitle()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("취소", systemImage: "xmark") {
                            dismiss()
                        }
                    }
                    
                    ToolbarItem(placement: .confirmationAction) {
                        Button("선택", systemImage: "checkmark") {
                            logger.info("위치 선택됨: 위도=\(selectedLocation.latitude), 경도=\(selectedLocation.longitude)")
                            coordinate = selectedLocation
                            dismiss()
                        }
                    }
                }
        }
    }
}

#Preview {
    AddRestaurantView(coordinate: nil)
        .modelContainer(for: Restaurant.self, inMemory: true)
}
