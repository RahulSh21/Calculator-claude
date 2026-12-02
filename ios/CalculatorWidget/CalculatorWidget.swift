import SwiftUI
import WidgetKit

// Home-screen widget: the last calculation. Tapping opens the calculator.
// Shows calculator data only, never anything from the vault.
// Keys and group must match lib/features/widget/home_widget_sync.dart.
private let appGroup = "group.io.github.rahulsh21.calculatorconvertertools"

struct CalculatorEntry: TimelineEntry {
  let date: Date
  let expression: String
  let result: String
}

struct CalculatorProvider: TimelineProvider {
  func placeholder(in context: Context) -> CalculatorEntry {
    CalculatorEntry(date: Date(), expression: "12×5", result: "60")
  }

  func getSnapshot(in context: Context, completion: @escaping (CalculatorEntry) -> Void) {
    completion(load())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<CalculatorEntry>) -> Void) {
    // The app reloads the timeline after every calculation.
    completion(Timeline(entries: [load()], policy: .never))
  }

  private func load() -> CalculatorEntry {
    let data = UserDefaults(suiteName: appGroup)
    return CalculatorEntry(
      date: Date(),
      expression: data?.string(forKey: "widget_expression") ?? "",
      result: data?.string(forKey: "widget_result") ?? "0"
    )
  }
}

struct CalculatorWidgetView: View {
  var entry: CalculatorEntry

  var body: some View {
    VStack(alignment: .trailing, spacing: 4) {
      Spacer(minLength: 0)
      Text(entry.expression)
        .font(.caption)
        .foregroundColor(Color.white.opacity(0.7))
        .lineLimit(1)
        .truncationMode(.head)
      Text(entry.result)
        .font(.system(size: 34, weight: .regular, design: .rounded))
        .foregroundColor(.white)
        .minimumScaleFactor(0.4)
        .lineLimit(1)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
    .widgetBackground(Color(red: 0.24, green: 0.16, blue: 0.10))
  }
}

extension View {
  /// iOS 17 needs `containerBackground`; earlier versions draw it directly.
  @ViewBuilder
  func widgetBackground(_ color: Color) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(color, for: .widget)
    } else {
      padding().background(color)
    }
  }
}

@main
struct CalculatorWidget: Widget {
  let kind = "CalculatorWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: CalculatorProvider()) { entry in
      CalculatorWidgetView(entry: entry)
    }
    .configurationDisplayName("Calculator")
    .description("Your last calculation. Tap to open the calculator.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}
