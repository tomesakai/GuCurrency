import WidgetKit
import SwiftUI

@main
struct GuCurrencyWidgetBundle: WidgetBundle {
    var body: some Widget {
        PairTrendWidget()
        OverviewWidget()
        CalculatorWidget()
    }
}
