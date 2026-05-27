import SwiftUI
import SwiftData

@main
struct GuCurrencyApp: App {
    let container: ModelContainer
    @State private var preferences: SyncedPreferences
    @State private var conversion: ConversionStore
    @State private var trend: TrendStore

    init() {
        let container: ModelContainer
        do {
            container = try ModelContainer(for: TrackedCurrency.self, CachedRate.self, CustomPair.self)
        } catch {
            fatalError("SwiftData コンテナの初期化に失敗: \(error)")
        }
        self.container = container

        let preferences = SyncedPreferences()
        let fetcher = FrankfurterRateFetcher()
        _preferences = State(initialValue: preferences)
        _conversion = State(initialValue: ConversionStore(
            fetcher: fetcher,
            preferences: preferences,
            context: container.mainContext
        ))
        _trend = State(initialValue: TrendStore(
            fetcher: fetcher,
            preferences: preferences,
            context: container.mainContext
        ))
    }

    var body: some Scene {
        WindowGroup {
            ContentView(conversion: conversion, trend: trend, preferences: preferences)
        }
        .modelContainer(container)
    }
}
