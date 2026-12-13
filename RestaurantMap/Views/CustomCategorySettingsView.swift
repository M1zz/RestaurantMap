import SwiftUI

struct CustomCategorySettingsView: View {
    @StateObject private var repository = FoodCategoryRepository.shared
    @State private var showingAddSheet = false
    @State private var showingDeleteAlert = false
    @State private var categoryToDelete: FoodCategory?
    @State private var purchases = Purchases.shared
    @State private var paywallFeature: RestaurantFeature?

    var body: some View {
        List {
            Section {
                ForEach(FoodCategoryRepository.builtInCategories) { category in
                    Toggle(isOn: Binding(
                        get: { !repository.hiddenBuiltInIDs.contains(category.id) },
                        set: { repository.setHidden(!$0, for: category) }
                    )) {
                        Text(verbatim: category.displayName)
                    }
                    .disabled(!FoodCategoryRepository.canHide(category))
                }
            } header: {
                Text("기본 제공")
            } footer: {
                Text("끈 종류는 식당을 추가할 때 고르는 목록에서 빠져요. 이미 저장한 식당은 그대로예요.")
            }

            Section {
                ForEach(repository.customCategories) { category in
                    HStack {
                        Text(category.displayName)
                        Spacer()
                    }
                }
                .onDelete(perform: deleteCategories)

                // 이미 더한 종류는 그대로 쓰고 지울 수 있다. 새로 더하는 것만 Plus.
                Button {
                    if purchases.allows(.customCategory) {
                        showingAddSheet = true
                    } else {
                        paywallFeature = .customCategory
                    }
                } label: {
                    LockedLabel(title: "새 종류 추가", systemImage: "plus.circle.fill", feature: .customCategory)
                }
            } header: {
                Text("내가 추가한 종류")
            } footer: {
                if repository.customCategories.isEmpty {
                    Text("자주 가는 음식 종류를 직접 추가할 수 있습니다")
                }
            }
        }
        .navigationTitle("음식 종류 관리")
        .inlineNavigationTitle()
        .sheet(isPresented: $showingAddSheet) {
            AddCustomCategoryView()
        }
        .paywall(for: $paywallFeature)
    }

    private func deleteCategories(at offsets: IndexSet) {
        // 지우면 배열이 줄어든다 — 번호를 먼저 ID 로 바꿔 두고 지운다 (여러 줄을 한 번에 지워도 범위를 넘지 않게).
        let ids = offsets.filter { $0 < repository.customCategories.count }.map { repository.customCategories[$0].id }
        for id in ids {
            repository.deleteCustomCategory(id: id)
        }
    }
}

#Preview {
    NavigationStack {
        CustomCategorySettingsView()
    }
}
