import SwiftUI

struct CategoryPickerView: View {
    @Binding var selection: FeeCategory
    let storeType: StoreType

    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    private var filtered: [FeeCategory] {
        guard !search.isEmpty else { return CategoryCatalog.all }
        return CategoryCatalog.all.filter {
            $0.name.localizedCaseInsensitiveContains(search)
                || $0.group.localizedCaseInsensitiveContains(search)
                || ($0.detail ?? "").localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        let categories = filtered
        List {
            ForEach(CategoryCatalog.groups(in: categories), id: \.self) { group in
                Section(group) {
                    ForEach(categories.filter { $0.group == group }) { category in
                        Button {
                            selection = category
                            dismiss()
                        } label: {
                            row(for: category)
                        }
                    }
                }
            }
        }
        .overlay {
            if categories.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
        .searchable(text: $search, prompt: "Search categories")
        .navigationTitle("Category")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(for category: FeeCategory) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(category.name)
                    .foregroundStyle(.primary)
                if let detail = category.detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(category.schedule(for: storeType).summary)
                    .font(.caption)
                    .foregroundStyle(.tint)
            }
            Spacer()
            if category.id == selection.id {
                Image(systemName: "checkmark")
                    .foregroundStyle(.tint)
                    .fontWeight(.semibold)
            }
        }
        .contentShape(Rectangle())
    }
}
