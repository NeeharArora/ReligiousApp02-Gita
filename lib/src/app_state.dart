import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/scripture.dart';
import 'data/books.dart';
import 'data/content.dart';
import 'data/library.dart';
import 'services/translation_store.dart';
import 'services/coffee.dart';
import 'services/widget_bridge.dart';
import 'ui/card_theme.dart';

const allTopics = 'all';

/// How many minutes a verse stays in the widgets, until the person chooses.
/// `VerseWidget.swift` has the same numbers.
const usualInterval = 60;
const wholeDay = 1440;

/// The person's choices, plus the content they lead to.
class AppState extends ChangeNotifier {
  AppState({
    required this._prefs,
    required this.verses,
    required this.whole,
    required this.translations,
    required this.coffee,
    required this.widgets,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    coffee.addListener(notifyListeners);
  }

  final SharedPreferences _prefs;

  /// The picked verses, each with a topic.
  final List<Verse> verses;
  final WholeText whole;
  final TranslationStore translations;
  final Coffee coffee;
  final WidgetBridge widgets;
  final DateTime Function() _clock;

  Scripture? _scripture;
  Scripture? _fallback;
  int _request = 0;
  final _downloads = <String, double>{};

  /// The id of a palette or of a single color.
  String get color {
    final id = _prefs.getString('theme');
    return isColorChoice(id) ? id! : cardPalettes.first.id;
  }

  /// The color and shape of a verse, in turn within the list it is shown in.
  ({VerseCardTheme theme, Motif motif}) lookOf(
    Verse v, {
    String topic = allTopics,
  }) {
    final position = topic == allTopics && usesAllVerses
        ? whole.placeOf(v)
        : max(0, _inTopic(topic).indexOf(v));
    return (
      theme: themeAt(color, position),
      motif: Motif.values[position % Motif.values.length],
    );
  }

  /// The color for screens that show no particular verse.
  VerseCardTheme get theme => lookOf(dailyVerse).theme;

  /// The default one when the chosen one is not in this version of the app.
  TranslationInfo get translation {
    final id = _prefs.getString('translation');
    for (final info in translationCatalog) {
      if (info.id == id && translations.isInstalled(info)) return info;
    }
    return translationInfo(defaultTranslationId);
  }

  /// Whether "For you", the widgets and today's verse use all verses or only
  /// the picked ones.
  bool get usesAllVerses => _prefs.getString('verses') != 'picked';

  Future<void> setUsesAllVerses(bool all) =>
      _set('verses', all ? 'whole' : 'picked');

  /// Today's verse. `VerseWidget.swift` has the same rule. Change both together.
  Verse get dailyVerse => usesAllVerses
      ? whole.daily(_clock())
      : verses[dailyIndex(_clock(), verses.length)];

  /// [topic] can also be a book, such as `BG`.
  List<Verse> _inTopic(String topic) => topic == allTopics
      ? verses
      : bookNames.containsKey(topic)
      ? whole.book(topic)
      : verses.where((v) => v.topic == topic).toList();

  /// The verses to swipe through in a topic, or in all of them: today's verse
  /// first, then the rest. All verses go on where the person stopped, so that no
  /// verse comes twice before all of them were shown.
  List<Verse> feed(String topic) {
    if (topic == allTopics && usesAllVerses) {
      final today = dailyVerse, mixed = whole.mixed;
      final next = _next % mixed.length;
      final rest = [
        for (final v in mixed.skip(next))
          if (v != today) v,
        for (final v in mixed.take(next))
          if (v != today) v,
      ];
      // Two neighbors never have the same color. Palettes have 5 or 10.
      if ((whole.placeOf(today) - whole.placeOf(rest.first)) % 5 == 0) {
        rest.insert(1, rest.removeAt(0));
      }
      return [today, ...rest];
    }
    final pool = _inTopic(topic);
    final start = max(0, pool.indexOf(dailyVerse));
    return [...pool.skip(start), ...pool.take(start)];
  }

  /// The first place in [WholeText.mixed] that was not shown yet.
  int get _next => _prefs.getInt('whole_next') ?? 0;

  /// Remembers that "For you" has come as far as [v].
  Future<void> passed(Verse v) =>
      _prefs.setInt('whole_next', whole.placeOf(v) + 1);

  /// Where each book was left under "Chapters", the latest one last.
  List<Verse> get bookPlaces => [
    for (final id in _prefs.getStringList('book_places') ?? const <String>[])
      ?whole[id],
  ];

  Future<void> setBookPlace(Verse v) => _prefs.setStringList('book_places', [
    for (final other in bookPlaces)
      if (other.book != v.book) other.id,
    v.id,
  ]);

  /// The text for a verse's card and the translation it came from.
  ({String text, TranslationInfo source}) textOf(Verse v) {
    final (:text, :source) = textAt(VersePlace(v.book, v.chapter, v.number));
    return (text: cardText(text), source: source);
  }

  /// A verse as printed. When the chosen translation leaves it out, the default
  /// one fills in and is named with it.
  ({String text, TranslationInfo source}) textAt(VersePlace p) {
    final own = _scripture?.text(p.book, p.chapter, p.verse);
    if (own != null) return (text: own, source: translation);
    return (
      text: _fallback?.text(p.book, p.chapter, p.verse) ?? '',
      source: translationInfo(defaultTranslationId),
    );
  }

  /// The chosen translation, to read from beginning to end.
  Scripture get openScripture => _scripture!;

  /// The card for a place in the texts, when there is one.
  Verse? cardAt(VersePlace p) => whole[p.id];

  /// Saved verses, the newest first. They are kept only on the phone.
  List<VersePlace> get saved => [
    for (final id in _savedIds.reversed) ?VersePlace.tryParse(id),
  ];

  List<String> get _savedIds => _prefs.getStringList('saved') ?? const [];

  bool isSaved(String id) => _savedIds.contains(id);

  Future<void> toggleSaved(String id) async {
    final ids = _savedIds;
    await _prefs.setStringList('saved', [
      ...ids.where((other) => other != id),
      if (!ids.contains(id)) id,
    ]);
    notifyListeners();
  }

  /// The chapter that was open last.
  ({String book, int chapter}) get readingPlace {
    final place = VersePlace.tryParse('${_prefs.getString('reading')}-1');
    return place == null
        ? (book: bookNames.keys.first, chapter: 1)
        : (book: place.book, chapter: place.chapter);
  }

  Future<void> setReadingPlace(String book, int chapter) =>
      _prefs.setString('reading', '$book-$chapter');

  Future<void> start() async {
    await setTranslation(translation);
  }

  Future<void> _set(String key, String value) async {
    await _prefs.setString(key, value);
    notifyListeners();
    await _publish();
  }

  Future<void> setColor(String id) => _set('theme', id);

  /// How many minutes each verse stays in the widgets.
  int get widgetInterval =>
      (_prefs.getInt('widget_interval') ?? usualInterval).clamp(1, wholeDay);

  Future<void> setWidgetInterval(int minutes) async {
    await _prefs.setInt('widget_interval', minutes);
    notifyListeners();
    await _publish();
  }

  Future<void> setTranslation(TranslationInfo info) async {
    // Loading takes a moment. If another translation is chosen meanwhile, that later
    // choice counts, and the text and its name always change together.
    final request = ++_request;
    var chosen = info;
    final fallback = _fallback ??= await translations.load(
      defaultTranslationId,
    );
    var loaded = fallback;
    if (info.id != defaultTranslationId) {
      try {
        loaded = await translations.load(info.id);
      } on Exception {
        // An unreadable download is removed, so the default translation takes over.
        if (!info.isBuiltIn) await translations.remove(info);
        chosen = translationInfo(defaultTranslationId);
      }
    }
    if (request != _request) return;
    _scripture = loaded;
    await _prefs.setString('translation', chosen.id);
    notifyListeners();
    await _publish();
  }

  /// Progress from 0 to 1 while a translation is downloading, otherwise null.
  double? downloadProgress(TranslationInfo info) => _downloads[info.id];

  Future<void> downloadTranslation(TranslationInfo info) async {
    if (_downloads.containsKey(info.id)) return;
    _downloads[info.id] = 0;
    notifyListeners();
    try {
      await translations.download(
        info,
        onProgress: (p) {
          _downloads[info.id] = p;
          notifyListeners();
        },
      );
    } finally {
      _downloads.remove(info.id);
      notifyListeners();
    }
  }

  Future<void> removeTranslation(TranslationInfo info) async {
    final wasChosen = translation.id == info.id;
    await translations.remove(info);
    if (wasChosen) {
      await setTranslation(translationInfo(defaultTranslationId));
    } else {
      notifyListeners();
    }
  }

  Future<void> _publish() => widgets.publish(_snapshot());

  WidgetSnapshot _snapshot() => WidgetSnapshot(
    translation: translation.id,
    translationLabel: translation.abbreviation,
    theme: color,
    // The app shows its verse of the day from all topics.
    topic: allTopics,
    interval: widgetInterval,
    usesAllVerses: usesAllVerses,
    downloadedTexts: translation.isBuiltIn
        ? null
        : {for (final id in whole.widgetIds) id: textOf(whole[id]!).text},
  );

  @override
  void dispose() {
    coffee.removeListener(notifyListeners);
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState super.notifier,
    required super.child,
  });

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
