import AppIntents
import SwiftUI
import WidgetKit

/// Must match `appGroup` in `widget_bridge.dart` and both entitlements files.
private let appGroup = "group.com.dailygita4u.app"

// MARK: - Choices in "Edit Widget"

// BEGIN CONTENT (written by tool/build_assets.py)
enum TopicChoice: String, AppEnum {
  case app, all, dharma, karma, devotion, knowledge, soul, peace, detachment, faith, service, courage

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Topic"
  static var caseDisplayRepresentations: [TopicChoice: DisplayRepresentation] = [
    .app: "Same as the app",
    .all: "All topics",
    .dharma: "Dharma",
    .karma: "Karma",
    .devotion: "Devotion",
    .knowledge: "Knowledge",
    .soul: "Self",
    .peace: "Peace",
    .detachment: "Detachment",
    .faith: "Faith",
    .service: "Service",
    .courage: "Courage",
  ]
}

struct VerseWidgetIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource = "Verse"
  static var description = IntentDescription("Choose what the verse widget shows.")

  @Parameter(title: "Topic", default: .app) var topic: TopicChoice
  @Parameter(title: "Color", default: .app) var color: ColorChoice
  /// Not named `pace` like the choice before it, which widgets already on a
  /// Home Screen have kept as "once a day".
  @Parameter(title: "New verse", default: .app) var interval: IntervalChoice

  func translationId(_ shared: SharedChoices) -> String {
    shared.translation
  }
}

private let defaultTranslation = "besant"
private let translationLabels: [String: String] = [
  "besant": "Besant",
]

/// Shown for a moment, before the widget has read its verses.
private let sampleVerse = (
  id: "BG-2-64", reference: "Gita 2:64",
  text: "But the disciplined self, moving among sense-objects with senses free from attraction and repulsion, mastered by the Self, goeth to peace."
)
// END CONTENT

enum ColorChoice: String, AppEnum {
  case app
  case mixed, temple, sunrise, vrindavan
  case saffron, turmeric, peacock, jasmine, kumkum, lotus, tulsi, sandalwood, night, ganga

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Color"
  static var caseDisplayRepresentations: [ColorChoice: DisplayRepresentation] = [
    .app: "Same as the app",
    .mixed: "Festival colors",
    .temple: "Temple",
    .sunrise: "Sunrise",
    .vrindavan: "Vrindavan",
    .saffron: "Saffron",
    .turmeric: "Turmeric",
    .peacock: "Peacock",
    .jasmine: "Jasmine",
    .kumkum: "Kumkum",
    .lotus: "Lotus",
    .tulsi: "Tulsi",
    .sandalwood: "Sandalwood",
    .night: "Night",
    .ganga: "Ganga",
  ]
}

enum IntervalChoice: String, AppEnum {
  case app, minute, fiveMinutes, quarter, halfHour, hour, day

  static var typeDisplayRepresentation: TypeDisplayRepresentation = "New verse"
  static var caseDisplayRepresentations: [IntervalChoice: DisplayRepresentation] = [
    .app: "Same as the app",
    .minute: "Every minute",
    .fiveMinutes: "Every 5 minutes",
    .quarter: "Every 15 minutes",
    .halfHour: "Every 30 minutes",
    .hour: "Every hour",
    .day: "Once a day",
  ]

  /// Missing for the choice made in the app.
  var minutes: Int? {
    switch self {
    case .app: nil
    case .minute: 1
    case .fiveMinutes: 5
    case .quarter: 15
    case .halfHour: 30
    case .hour: 60
    case .day: VersePicker.wholeDay
    }
  }
}

// MARK: - Content

struct WidgetVerse: Decodable {
  let id: String
  let ref: String
  /// Empty for a verse that is not one of the picked ones.
  let topic: String
  /// Where it stands in the app's "For you" with all verses, for its color.
  let place: Int
  /// Its turn among all verses that make sense by themselves.
  let turn: Int
  /// The text in each translation that is built in, by its id.
  let texts: [String: String]

  static let all: [WidgetVerse] = {
    guard let url = Bundle.main.url(forResource: "verses", withExtension: "json"),
      let data = try? Data(contentsOf: url),
      let verses = try? JSONDecoder().decode([WidgetVerse].self, from: data)
    else { return [] }
    return verses
  }()

  static let picked = all.filter { !$0.topic.isEmpty }
  /// The same order as `WholeText.daily` in content.dart.
  static let whole = all.sorted { $0.turn < $1.turn }
}

/// What the app shares with the widget.
struct SharedChoices {
  let translation: String
  let translationLabel: String
  let topic: String
  let theme: String
  /// How many minutes each verse stays, as chosen in the app.
  let interval: Int
  /// Whether "All topics" means all verses or only the picked ones.
  let usesAllVerses: Bool
  /// Texts by verse id, when the app uses a downloaded translation.
  let texts: [String: String]

  static func load() -> SharedChoices {
    let store = UserDefaults(suiteName: appGroup)
    let texts = store?.string(forKey: "texts")
      .flatMap { try? JSONDecoder().decode([String: String].self, from: Data($0.utf8)) }
    return SharedChoices(
      translation: store?.string(forKey: "translation") ?? defaultTranslation,
      translationLabel: store?.string(forKey: "translation_label") ?? translationLabels[defaultTranslation] ?? "",
      topic: store?.string(forKey: "topic") ?? "all",
      theme: store?.string(forKey: "theme") ?? "mixed",
      interval: max(1, store?.object(forKey: "interval") as? Int ?? VersePicker.usualInterval),
      usesAllVerses: store?.string(forKey: "verses") != "picked",
      texts: texts ?? [:])
  }
}

struct VerseEntry: TimelineEntry {
  let date: Date
  let id: String
  let text: String
  let reference: String
  let translation: String
  let theme: WidgetTheme

  /// Short enough for the circle, such as Gita and 2:47.
  var shortReference: (book: String, verse: String) {
    guard let space = reference.lastIndex(of: " ") else { return ("", reference) }
    let book = reference[..<space]
    let verse = reference[reference.index(after: space)...]
    let first = book.prefix { $0 != " " }
    return (String(first.prefix(first.count <= 6 ? 6 : 3)), String(verse))
  }

  /// Opens this verse in the app. The plugin only reads links with `homeWidget`.
  var link: URL? { URL(string: "gitaverse://verse?id=\(id)&homeWidget") }

  static let sample = VerseEntry(
    date: .now, id: sampleVerse.id, text: sampleVerse.text,
    reference: sampleVerse.reference, translation: translationLabels[defaultTranslation] ?? "",
    theme: .sample)
}

enum VersePicker {
  /// The same numbers as in app_state.dart, in minutes.
  static let usualInterval = 60
  static let wholeDay = 1440

  /// Minutes since 1970 on the person's own calendar.
  static func localMinute(_ date: Date, calendar: Calendar) -> Int {
    let offset = calendar.timeZone.secondsFromGMT(for: date)
    return Int(floor((date.timeIntervalSince1970 + Double(offset)) / 60))
  }

  /// The same rule as `dailyIndex` in content.dart. Change both together.
  static func turnIndex(_ turn: Int, _ length: Int) -> Int {
    (turn * 37) % length
  }

  static func entry(
    at date: Date, intent: VerseWidgetIntent, shared: SharedChoices, calendar: Calendar = .current
  ) -> VerseEntry {
    let verses = WidgetVerse.picked
    guard !verses.isEmpty else { return .sample }
    let color = intent.color == .app ? shared.theme : intent.color.rawValue

    let minutes = interval(intent, shared)
    let turns = turn(date, every: minutes, calendar: calendar)

    let topic = intent.topic == .app ? shared.topic : intent.topic.rawValue
    let matching = topic == "all" ? [] : verses.filter { $0.topic == topic }
    let pool = matching.isEmpty ? verses : matching
    let whole = WidgetVerse.whole
    let isWhole = topic == "all" && shared.usesAllVerses
    let verse = isWhole ? whole[turns % whole.count] : pool[turnIndex(turns, pool.count)]
    // The color it has under "For you", which a tap on the widget opens.
    let position = shared.usesAllVerses ? verse.place : verses.firstIndex { $0.id == verse.id } ?? 0

    let translation = intent.translationId(shared)
    let text: String
    let label: String
    if let own = verse.texts[translation] {
      (text, label) = (own, translationLabels[translation] ?? "")
    } else if let downloaded = shared.texts[verse.id] {
      (text, label) = (downloaded, shared.translationLabel)
    } else {
      (text, label) = (
        verse.texts[defaultTranslation] ?? "", translationLabels[defaultTranslation] ?? ""
      )
    }
    return VerseEntry(
      date: date, id: verse.id, text: text, reference: verse.ref,
      translation: label,
      theme: .named(color, position: position))
  }

  static func interval(_ intent: VerseWidgetIntent, _ shared: SharedChoices) -> Int {
    intent.interval.minutes ?? shared.interval
  }

  /// Counts up each time the verse changes. It follows the person's clock, so
  /// that every widget changes at the same moment and to the same verse.
  static func turn(_ date: Date, every minutes: Int, calendar: Calendar) -> Int {
    localMinute(date, calendar: calendar) / minutes
  }

  /// Enough for two hours of a new verse every minute. All of these are drawn
  /// at once, and iPhone stops a widget that takes longer than 30 seconds.
  static let mostEntries = 120

  /// When the widget should next change.
  static func dates(
    from now: Date, intent: VerseWidgetIntent, shared: SharedChoices, calendar: Calendar = .current
  ) -> [Date] {
    let minutes = interval(intent, shared)
    let end = calendar.date(byAdding: .day, value: 2, to: now) ?? now
    var dates = [now]
    var date = now
    while dates.count < mostEntries {
      let this = turn(date, every: minutes, calendar: calendar)
      let offset = calendar.timeZone.secondsFromGMT(for: date)
      let next = Date(timeIntervalSince1970: Double((this + 1) * minutes * 60 - offset))
      if next > end && dates.count > 1 { break }
      // On the day the clocks go back, the same turn can come again.
      if turn(next, every: minutes, calendar: calendar) != this { dates.append(next) }
      date = next
    }
    return dates
  }
}

struct VerseProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> VerseEntry { .sample }

  func snapshot(for intent: VerseWidgetIntent, in context: Context) async -> VerseEntry {
    VersePicker.entry(at: .now, intent: intent, shared: .load())
  }

  func timeline(for intent: VerseWidgetIntent, in context: Context) async -> Timeline<VerseEntry> {
    let shared = SharedChoices.load()
    let entries = VersePicker.dates(from: .now, intent: intent, shared: shared)
      .map { VersePicker.entry(at: $0, intent: intent, shared: shared) }
    // Asked for halfway, because iPhone may take its time to answer and the
    // verse would stand still after the last entry.
    return Timeline(entries: entries, policy: .after(entries[entries.count / 2].date))
  }
}

// MARK: - Appearance

/// The same colors as `card_theme.dart`. Change both together.
struct WidgetTheme {
  let top: Color
  let bottom: Color
  let ink: Color
  let accent: Color

  private static let colors: [String: WidgetTheme] = [
    "saffron": .init(0xB5390A, 0x86270A, 0xFFFFFF, 0xFFE9C9),
    "turmeric": .init(0xFFD46B, 0xF0B33C, 0x2E1A02, 0x4A2A02),
    "peacock": .init(0x0E5A78, 0x093C55, 0xFFFFFF, 0xCDEFFF),
    "jasmine": .init(0xFFFFFF, 0xFFF3DE, 0x2A1A12, 0x7A3405),
    "kumkum": .init(0xA3201F, 0x701212, 0xFFFFFF, 0xFFDFC2),
    "lotus": .init(0xFBDDE4, 0xF1BECB, 0x3D1220, 0x6E1B35),
    "tulsi": .init(0x20593A, 0x143F29, 0xFFFFFF, 0xF3E3AC),
    "sandalwood": .init(0xF0DFC2, 0xDFC79D, 0x2F2010, 0x573409),
    "night": .init(0x2C2047, 0x140D25, 0xFFFFFF, 0xF2C572),
    "ganga": .init(0xD5EFEA, 0xABDBD2, 0x0B2E2A, 0x0E453E),
  ]

  private static let palettes: [String: [String]] = [
    "mixed": [
      "saffron", "turmeric", "peacock", "jasmine", "kumkum", "lotus", "tulsi", "sandalwood", "night", "ganga",
    ],
    "temple": [
      "saffron", "turmeric", "kumkum", "sandalwood", "night",
    ],
    "sunrise": [
      "jasmine", "turmeric", "lotus", "ganga", "sandalwood",
    ],
    "vrindavan": [
      "peacock", "turmeric", "tulsi", "lotus", "night",
    ],
  ]

  static let sample = colors["saffron"]!

  /// The same rule as `themeAt` in card_theme.dart.
  static func named(_ choice: String, position: Int) -> WidgetTheme {
    if let color = colors[choice] { return color }
    let ids = palettes[choice] ?? palettes["mixed"]!
    return colors[ids[position % ids.count]] ?? sample
  }

  private init(_ top: UInt32, _ bottom: UInt32, _ ink: UInt32, _ accent: UInt32) {
    func color(_ hex: UInt32) -> Color {
      Color(
        red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
        blue: Double(hex & 0xFF) / 255)
    }
    self.top = color(top)
    self.bottom = color(bottom)
    self.ink = color(ink)
    self.accent = color(accent)
  }
}

/// The Lock Screen draws these in one color of its own, so they have no theme.
struct LockScreenVerseView: View {
  @Environment(\.widgetFamily) private var family
  let entry: VerseEntry

  var body: some View {
    content
      .widgetURL(entry.link)
      .containerBackground(for: .widget) { Color.clear }
  }

  @ViewBuilder private var content: some View {
    switch family {
    case .accessoryInline:
      Label(entry.reference, systemImage: "book.closed.fill")
    case .accessoryCircular:
      ZStack {
        AccessoryWidgetBackground()
        VStack(spacing: 0) {
          Image(systemName: "book.closed.fill").font(.system(size: 13))
          Text(entry.shortReference.book).font(.system(size: 12, weight: .bold))
          Text(entry.shortReference.verse).font(.system(size: 12, weight: .semibold))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(5)
      }
      .accessibilityElement()
      .accessibilityLabel(entry.reference)
    default:
      VStack(alignment: .leading, spacing: 1) {
        Text(entry.reference)
          .font(.system(size: 13, weight: .bold))
          .widgetAccentable()
          .lineLimit(1)
          .minimumScaleFactor(0.7)
        // A long verse ends in dots. A tap opens all of it.
        Text(entry.text)
          .font(.system(size: 14, weight: .medium))
          .multilineTextAlignment(.leading)
          .minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
  }
}

struct VerseWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: VerseEntry

  private var textSize: CGFloat {
    switch family {
    case .systemLarge: 28
    case .systemMedium: 20
    default: 16
    }
  }

  var body: some View {
    switch family {
    case .accessoryInline, .accessoryCircular, .accessoryRectangular:
      LockScreenVerseView(entry: entry)
    default:
      card
    }
  }

  private var card: some View {
    VStack(alignment: .leading, spacing: family == .systemLarge ? 14 : 6) {
      Text(entry.text)
        .font(.system(size: textSize, weight: .bold))
        .foregroundStyle(entry.theme.ink)
        .multilineTextAlignment(.leading)
        .minimumScaleFactor(0.5)
      Spacer(minLength: 0)
      Text(family == .systemSmall ? entry.reference : "\(entry.reference) · \(entry.translation)")
        .font(.system(size: family == .systemLarge ? 17 : 12, weight: .semibold))
        .foregroundStyle(entry.theme.accent)
        // On a tinted Home Screen the reference takes the person's tint.
        .widgetAccentable()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .widgetURL(entry.link)
    .containerBackground(for: .widget) {
      LinearGradient(
        colors: [entry.theme.top, entry.theme.bottom], startPoint: .top, endPoint: .bottom)
    }
  }
}

@main
struct VerseWidget: Widget {
  var body: some WidgetConfiguration {
    AppIntentConfiguration(
      kind: "VerseWidget", intent: VerseWidgetIntent.self, provider: VerseProvider()
    ) { entry in
      VerseWidgetView(entry: entry)
    }
    .configurationDisplayName("Verse")
    .description("A verse on your Home Screen or Lock Screen.")
    .supportedFamilies([
      .systemSmall, .systemMedium, .systemLarge,
      .accessoryRectangular, .accessoryCircular, .accessoryInline,
    ])
  }
}
