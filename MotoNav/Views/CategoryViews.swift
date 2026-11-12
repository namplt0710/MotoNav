import MotoNavCore
import SwiftUI

struct CategoryRow: View {
    let category: PlaceCategory

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(category: category)
            Text(category.name).bold()
            Spacer()
            Text("\(category.places.count)")
                .foregroundStyle(.secondary)
        }
    }
}

/// Chọn các danh mục chứa một địa điểm; tạo danh mục mới ngay tại đây.
struct SaveToCategoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let place: Place
    @State private var creating = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    PlaceRow(place: place, icon: "mappin.circle.fill")
                }
                Section("Lưu vào danh mục") {
                    if model.categories.isEmpty {
                        Text("Chưa có danh mục nào.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(model.categories) { category in
                        let included = category.contains(place)
                        Button {
                            Task { await model.setPlace(place, inCategory: category.id, included: !included) }
                        } label: {
                            HStack {
                                CategoryRow(category: category)
                                Image(systemName: included ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(included ? Color.accentColor : .secondary)
                                    .font(.title3)
                            }
                        }
                        .tint(.primary)
                    }
                    Button("Danh mục mới", systemImage: "plus") { creating = true }
                }
            }
            .navigationTitle("Lưu địa điểm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
            }
            .sheet(isPresented: $creating) {
                CategoryEditorView(category: nil) { created in
                    if let created {
                        Task { await model.setPlace(place, inCategory: created.id, included: true) }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct CategoryEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let category: PlaceCategory?
    var onSaved: (PlaceCategory?) -> Void = { _ in }

    @State private var name = ""
    @State private var symbol = CategoryStyle.symbols[0]
    @State private var color = CategoryColor.blue

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        CategoryIcon(category: PlaceCategory(name: name, symbol: symbol, color: color), size: 40)
                        TextField("Tên danh mục", text: $name)
                            .font(.title3)
                    }
                }
                Section("Màu") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8)) {
                        ForEach(CategoryColor.allCases, id: \.self) { c in
                            Circle()
                                .fill(c.color)
                                .frame(width: 30, height: 30)
                                .overlay { if c == color { Circle().strokeBorder(.primary, lineWidth: 3) } }
                                .onTapGesture { color = c }
                                .accessibilityAddTraits(c == color ? .isSelected : [])
                        }
                    }
                }
                Section("Biểu tượng") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(CategoryStyle.symbols, id: \.self) { s in
                            Image(systemName: s)
                                .font(.title3)
                                .frame(width: 40, height: 40)
                                .background(s == symbol ? color.color.opacity(0.25) : .clear, in: .circle)
                                .onTapGesture { symbol = s }
                                .accessibilityAddTraits(s == symbol ? .isSelected : [])
                        }
                    }
                }
            }
            .navigationTitle(category == nil ? "Danh mục mới" : "Sửa danh mục")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let category {
                    name = category.name
                    symbol = category.symbol
                    color = category.color
                }
            }
        }
    }

    private func save() {
        Task {
            if let category {
                await model.updateCategory(category.id, name: name, symbol: symbol, color: color)
                onSaved(category)
            } else {
                onSaved(await model.createCategory(name: name, symbol: symbol, color: color))
            }
            dismiss()
        }
    }
}

struct CategoryDetailView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let categoryID: UUID
    @State private var editing = false
    @State private var confirmDelete = false

    var body: some View {
        let category = model.categories.first { $0.id == categoryID }
        NavigationStack {
            List {
                if let category {
                    if category.places.isEmpty {
                        Text("Chưa có địa điểm. Vuốt phải trên một địa điểm hoặc bấm biểu tượng dấu trang để lưu vào đây.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(category.places) { place in
                        Button {
                            dismiss()
                            Task { await model.choose(place) }
                        } label: {
                            PlaceRow(place: place, icon: category.symbol)
                        }
                        .tint(.primary)
                        .swipeActions {
                            Button("Bỏ khỏi danh mục", systemImage: "trash", role: .destructive) {
                                Task { await model.setPlace(place, inCategory: categoryID, included: false) }
                            }
                        }
                    }
                }
            }
            .navigationTitle(category?.name ?? "Danh mục")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") { dismiss() }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Menu("Tuỳ chọn", systemImage: "ellipsis.circle") {
                        Button("Sửa danh mục", systemImage: "pencil") { editing = true }
                        Button("Xoá danh mục", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .sheet(isPresented: $editing) {
                CategoryEditorView(category: category)
            }
            .confirmationDialog("Xoá danh mục \"\(category?.name ?? "")\"?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Xoá danh mục", role: .destructive) {
                    Task {
                        await model.deleteCategory(categoryID)
                        dismiss()
                    }
                }
            } message: {
                Text("Các địa điểm trong danh mục sẽ bị xoá khỏi danh mục này.")
            }
        }
    }
}
