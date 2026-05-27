import SwiftUI

/// Searchable catalog sheet for adding a currency to the tracked list.
struct CurrencyPickerView: View {
    let existing: [CurrencyCode]
    var showsFlag: Bool = true
    let onSelect: (CurrencyCode) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var candidates: [CurrencyCode] {
        let available = CurrencyCode.sortedCatalog.filter { !existing.contains($0) }
        guard !query.isEmpty else { return available }
        let needle = query.lowercased()
        return available.filter {
            $0.code.lowercased().contains(needle) || $0.localizedName.lowercased().contains(needle)
        }
    }

    var body: some View {
        NavigationStack {
            List(candidates) { currency in
                Button {
                    onSelect(currency)
                    dismiss()
                } label: {
                    HStack(spacing: 14) {
                        if showsFlag {
                            Text(currency.flag).font(.title2).frame(width: 34)
                        }
                        VStack(alignment: .leading) {
                            Text(currency.code).font(.headline)
                            Text(currency.localizedName).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.plain)
            }
            .listStyle(.insetGrouped)
            .searchable(text: $query, prompt: "Search currencies")
            .navigationTitle("Add Currency")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
