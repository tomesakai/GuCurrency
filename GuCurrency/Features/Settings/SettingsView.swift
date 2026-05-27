import SwiftUI
import UIKit

/// Native grouped settings form: base currency, language, and display options.
struct SettingsView: View {
    @Bindable var preferences: SyncedPreferences
    let conversion: ConversionStore
    let trend: TrendStore

    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                Picker("Base Currency", selection: baseCurrency) {
                    ForEach(CurrencyCode.sortedCatalog) { currency in
                        Text("\(currency.code) — \(currency.localizedName)").tag(currency)
                    }
                }

                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    LabeledContent("Language") {
                        Text(currentLanguageName).foregroundStyle(.secondary)
                    }
                }
                .tint(.primary)
            } footer: {
                Text("Language follows the system by default. Tap to change it in iOS Settings.")
            }

            Section("Display") {
                Toggle("Show Flags", isOn: $preferences.showsFlags)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var baseCurrency: Binding<CurrencyCode> {
        Binding(
            get: { preferences.baseCurrency },
            set: { newValue in
                guard newValue != preferences.baseCurrency else { return }
                preferences.setBaseCurrency(newValue)
                Task {
                    await conversion.refresh()
                    await trend.load(for: conversion.tracked)
                }
            }
        )
    }

    private var currentLanguageName: String {
        let code = Locale.current.language.languageCode?.identifier ?? "en"
        return Locale.current.localizedString(forLanguageCode: code)?.localizedCapitalized ?? code
    }
}
