import SwiftUI

struct ConversionListView: View {
    @Bindable var store: ConversionStore
    @Environment(SyncedPreferences.self) private var preferences
    @State private var isPresentingPicker = false

    var body: some View {
        VStack(spacing: 0) {
            currencyList
            Divider()
            CalculatorKeypad(onKey: store.input)
        }
        .navigationTitle("Convert")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(isPresented: $isPresentingPicker) {
            CurrencyPickerView(existing: store.tracked, showsFlag: preferences.showsFlags) { store.addCurrency($0) }
        }
        .overlay(alignment: .top) { statusBanner }
        .task { if store.engine == nil { await store.refresh() } }
    }

    private var currencyList: some View {
        List {
            Section {
                ForEach(store.tracked) { currency in
                    Button {
                        store.select(currency)
                    } label: {
                        CurrencyRowView(
                            currency: currency,
                            display: store.display(for: currency),
                            isActive: currency == store.activeCurrency,
                            showsFlag: preferences.showsFlags
                        )
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(currency == store.activeCurrency ? Color(.systemGray5) : nil)
                }
                .onDelete(perform: store.removeCurrencies)
                .onMove(perform: store.moveCurrencies)
            } footer: {
                if let updated = store.lastUpdated {
                    Text("Last updated: \(updated.formatted(date: .abbreviated, time: .shortened))")
                }
            }
        }
        .listStyle(.plain)
    }

    @ViewBuilder
    private var statusBanner: some View {
        if let message = store.statusMessage {
            Text(message)
                .font(.footnote)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.thinMaterial, in: Capsule())
                .padding(.top, 6)
                .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) { EditButton() }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { isPresentingPicker = true } label: { Image(systemName: "plus") }
            Button {
                Task { await store.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .disabled(store.isRefreshing)
        }
    }
}
