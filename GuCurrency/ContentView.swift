import SwiftUI

struct ContentView: View {
    let conversion: ConversionStore
    let trend: TrendStore
    let preferences: SyncedPreferences

    var body: some View {
        TabView {
            Tab("Convert", systemImage: "function") {
                NavigationStack {
                    ConversionListView(store: conversion)
                }
            }

            Tab("Trend", systemImage: "chart.xyaxis.line") {
                NavigationStack {
                    RateTrendView(store: trend, currencies: conversion.tracked)
                }
            }

            Tab("Settings", systemImage: "gearshape") {
                NavigationStack {
                    SettingsView(preferences: preferences, conversion: conversion, trend: trend)
                }
            }
        }
        .environment(preferences)
    }
}
