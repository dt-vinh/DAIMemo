import SwiftUI
import WidgetKit

struct DailyCheckInWidget: Widget {
    let kind: String = DailyWidgetConstants.widgetKind

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DailyCheckInTimelineProvider()) { entry in
            DailyCheckInWidgetView(entry: entry)
        }
        .configurationDisplayName("Daily Check-in")
        .description("View your current check-in streak and today's check-in status right from your Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

#Preview("Small - Checked In", as: .systemSmall) {
    DailyCheckInWidget()
} timeline: {
    DailyCheckInEntry(date: .now, snapshot: .placeholder)
}

#Preview("Medium - Pending Today", as: .systemMedium) {
    DailyCheckInWidget()
} timeline: {
    DailyCheckInEntry(
        date: .now,
        snapshot: DailyWidgetSnapshot.placeholder.resolved(
            for: Calendar(identifier: .gregorian).date(byAdding: .day, value: 1, to: .now) ?? .now
        )
    )
}
