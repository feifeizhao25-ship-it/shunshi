import SwiftUI
import WidgetKit

private let appGroup = "group.com.shunshi.app"

struct ShunshiWidgetEntry: TimelineEntry {
    let date: Date
    let term: String
    let countdown: String
    let oneThing: String
    let streak: String
    let deepLink: URL
}

struct ShunshiWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShunshiWidgetEntry {
        snapshot()
    }

    func getSnapshot(in context: Context, completion: @escaping (ShunshiWidgetEntry) -> Void) {
        completion(snapshot())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ShunshiWidgetEntry>) -> Void) {
        let entry = snapshot()
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func snapshot() -> ShunshiWidgetEntry {
        let defaults = UserDefaults(suiteName: appGroup)
        let term = (defaults?.string(forKey: "solar_term") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let oneThing = (defaults?.string(forKey: "today_one_thing") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let streak = (defaults?.string(forKey: "streak_label") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let days = defaults?.integer(forKey: "days_to_next") ?? 0
        let route = defaults?.string(forKey: "deep_link") ?? "/solar"
        return ShunshiWidgetEntry(
            date: Date(),
            term: term.isEmpty ? "暖时禾" : term,
            countdown: days > 0 ? "距下一节气 \(days) 天" : "跟着节气过日子",
            oneThing: oneThing.isEmpty ? "打开暖时禾，看看今天的一件小事。" : oneThing,
            streak: streak.isEmpty ? "还没有连续记录。打开暖时禾，记下今天的一件小事。" : streak,
            deepLink: URL(string: "shunshi://open\(route.hasPrefix("/") ? route : "/\(route)")") ?? URL(string: "shunshi://open/solar")!
        )
    }
}

struct ShunshiHomeWidgetView: View {
    var entry: ShunshiWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("暖时禾")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(Color(red: 0.18, green: 0.35, blue: 0.24))
            Text(entry.term)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(Color(red: 0.12, green: 0.16, blue: 0.14))
            Text(entry.countdown)
                .font(.caption)
                .foregroundColor(Color(red: 0.29, green: 0.49, blue: 0.35))
            Text(entry.oneThing)
                .font(.subheadline)
                .foregroundColor(Color(red: 0.19, green: 0.25, blue: 0.22))
                .lineLimit(2)
            Text(entry.streak)
                .font(.caption)
                .foregroundColor(Color(red: 0.36, green: 0.42, blue: 0.38))
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(14)
        .widgetURL(entry.deepLink)
    }
}

@main
struct ShunshiHomeWidget: Widget {
    let kind: String = "ShunshiHomeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ShunshiWidgetProvider()) { entry in
            if #available(iOSApplicationExtension 17.0, *) {
                ShunshiHomeWidgetView(entry: entry)
                    .containerBackground(for: .widget) {
                        Color(red: 0.97, green: 0.95, blue: 0.90)
                    }
            } else {
                ShunshiHomeWidgetView(entry: entry)
                    .background(Color(red: 0.97, green: 0.95, blue: 0.90))
            }
        }
        .configurationDisplayName("暖时禾今日")
        .description("显示当前节气、今日一件事和连续记录天数")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
