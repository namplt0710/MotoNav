import AppIntents
import SwiftUI
import WidgetKit

enum QuickDestination: String, AppEnum {
    case home, work, app

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Mở nhanh"
    static let caseDisplayRepresentations: [QuickDestination: DisplayRepresentation] = [
        .home: "Về nhà",
        .work: "Đi làm",
        .app: "Mở MotoNav",
    ]

    var title: String {
        switch self {
        case .home: "Về nhà"
        case .work: "Đi làm"
        case .app: "MotoNav"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house.fill"
        case .work: "briefcase.fill"
        case .app: "location.north.line.fill"
        }
    }

    var url: URL {
        switch self {
        case .home: URL(string: "motonav://go/home")!
        case .work: URL(string: "motonav://go/work")!
        case .app: URL(string: "motonav://open")!
        }
    }
}

struct QuickLaunchIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Mở nhanh MotoNav"

    @Parameter(title: "Đích", default: .home)
    var destination: QuickDestination
}

struct QuickEntry: TimelineEntry {
    let date: Date
    let destination: QuickDestination
}

struct QuickProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> QuickEntry { QuickEntry(date: .now, destination: .home) }

    func snapshot(for configuration: QuickLaunchIntent, in context: Context) async -> QuickEntry {
        QuickEntry(date: .now, destination: configuration.destination)
    }

    func timeline(for configuration: QuickLaunchIntent, in context: Context) async -> Timeline<QuickEntry> {
        Timeline(entries: [QuickEntry(date: .now, destination: configuration.destination)], policy: .never)
    }

    func recommendations() -> [AppIntentRecommendation<QuickLaunchIntent>] {
        QuickDestination.allCases.map { d in
            let intent = QuickLaunchIntent()
            intent.destination = d
            return AppIntentRecommendation(intent: intent, description: Text(d.title))
        }
    }
}

struct QuickLaunchView: View {
    @Environment(\.widgetFamily) private var family
    let entry: QuickEntry

    var body: some View {
        switch family {
        case .accessoryRectangular:
            HStack {
                Image(systemName: entry.destination.symbol).font(.title2)
                VStack(alignment: .leading) {
                    Text("MotoNav").font(.caption2).foregroundStyle(.secondary)
                    Text(entry.destination.title).font(.headline)
                }
                Spacer(minLength: 0)
            }
        case .accessoryInline:
            Label(entry.destination.title, systemImage: entry.destination.symbol)
        case .accessoryCorner:
            Image(systemName: entry.destination.symbol)
                .font(.title2)
                .widgetLabel(entry.destination.title)
        default:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: entry.destination.symbol).font(.title2)
            }
        }
    }
}

struct QuickLaunchWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "MotoNavQuick", intent: QuickLaunchIntent.self, provider: QuickProvider()) { entry in
            QuickLaunchView(entry: entry)
                .widgetURL(entry.destination.url)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("MotoNav")
        .description("Một chạm để về nhà, đi làm hoặc mở MotoNav.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryCorner, .accessoryInline])
    }
}

@main
struct MotoNavWatchWidgets: WidgetBundle {
    var body: some Widget {
        QuickLaunchWidget()
    }
}
