import SwiftUI
import SwiftData

struct AddMenuView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let restaurant: Restaurant

    @State private var name = ""
    @State private var price = ""
    @State private var menuDescription = ""
    @State private var isSignature = false
    @State private var photo: PlatformImage?
    @State private var myRating = 0
    @State private var wouldOrderAgain: Bool?
    /// '저장하고 하나 더' 로 이 화면에서 저장한 메뉴 이름 — 몇 개째인지 보이고, 같은 이름을 두 번 넣지 않게.
    @State private var savedNames: [String] = []
    @FocusState private var nameFocused: Bool

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                if !savedNames.isEmpty {
                    Section {
                        Label {
                            Text("\(savedNames.count)개 저장했어요: \(savedNames.joined(separator: ", "))",
                                 comment: "Add menu: menus saved so far in this sheet, e.g. '2 saved: Bulgogi, Bibimbap'")
                        } icon: {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.stampText)
                        }
                    }
                }

                Section("메뉴 정보") {
                    TextField("메뉴 이름", text: $name)
                        .focused($nameFocused)
                        .submitLabel(.next)
                        // 이름만 빠르게 여러 개 — 엔터를 치면 저장하고 다음 메뉴로
                        .onSubmit { if !trimmedName.isEmpty { saveAndContinue() } }

                    HStack {
                        TextField("가격", text: $price)
                            .keyboard(.numberPad)
                        Text(Locale.current.currencySymbol ?? "")
                            .foregroundStyle(.secondary)
                    }

                    TextField("메뉴 설명 (선택)", text: $menuDescription, axis: .vertical)
                        .lineLimit(3...5)
                }

                Section("사진") {
                    MenuPhotoField(image: $photo)
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("내 점수")
                            .font(.body)
                        MenuRatingPicker(rating: $myRating)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("다음에 또 시킬까요?")
                            .font(.body)
                        ReorderPicker(value: $wouldOrderAgain)
                    }
                } header: {
                    Text("내 평가")
                } footer: {
                    Text("먹어 본 뒤에 매겨도 돼요")
                }

                Section {
                    Toggle("대표 메뉴로 설정", isOn: $isSignature)
                } footer: {
                    Text("대표 메뉴는 메뉴 목록 상단에 표시됩니다")
                }

                Section {
                    Button("저장하고 하나 더", systemImage: "plus.square.on.square") {
                        saveAndContinue()
                    }
                    .disabled(trimmedName.isEmpty)
                } footer: {
                    Text("메뉴 이름에서 엔터를 쳐도 저장하고 다음 메뉴로 넘어가요.")
                }
            }
            #if !os(visionOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .navigationTitle("메뉴 추가")
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // 이미 몇 개 저장했으면 '닫기' — 취소해도 저장한 것은 남는다
                    if savedNames.isEmpty {
                        Button("취소", systemImage: "xmark") { dismiss() }
                    } else {
                        Button("닫기", systemImage: "xmark") { dismiss() }
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("저장", systemImage: "checkmark") {
                        saveMenuItem()
                        dismiss()
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
        .platformSheet()
    }

    /// 저장하고 칸을 비운 뒤 이름 칸으로 돌아간다. 대표 메뉴 표시는 한 번 켜면 다음 메뉴에도 남지 않게 끈다.
    private func saveAndContinue() {
        saveMenuItem()
        savedNames.append(trimmedName)
        name = ""
        price = ""
        menuDescription = ""
        isSignature = false
        photo = nil
        myRating = 0
        wouldOrderAgain = nil
        nameFocused = true
    }

    private func saveMenuItem() {
        let priceValue = Int(price.filter { $0.isNumber })

        let menu = MenuItem(
            name: trimmedName,
            price: priceValue,
            menuDescription: menuDescription,
            isSignature: isSignature,
            restaurant: restaurant
        )

        menu.myRating = myRating
        menu.wouldOrderAgain = wouldOrderAgain
        menu.setPhoto(photo)

        modelContext.insert(menu)
        // 같은 이름이 이미 있으면 줄을 늘리지 않고 하나로 — 방금 적은 것이 먼저다
        for spare in restaurant.foldMenus(keeping: menu) { modelContext.delete(spare) }
        // 적은 메뉴를 바로 내린다
        modelContext.saveNow()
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

    return AddMenuView(restaurant: restaurant)
        .modelContainer(container)
}
