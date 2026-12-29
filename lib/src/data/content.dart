import 'dart:convert';

import 'package:flutter/services.dart';

import 'books.dart';
import 'library.dart';

class Verse {
  const Verse({
    required this.id,
    required this.book,
    required this.chapter,
    required this.number,
    required this.reference,
    required this.topic,
    required this.note,
    this.speaker = '',
    this.passage,
  });

  factory Verse.fromJson(Map<String, dynamic> json) {
    return Verse(
      id: json['id'] as String,
      book: json['book'] as String,
      chapter: json['chapter'] as int,
      number: json['verse'] as int,
      reference: json['ref'] as String,
      topic: json['topic'] as String,
      note: json['note'] as String,
    );
  }

  final String id;
  final String book;
  final int chapter;
  final int number;
  final String reference;

  /// Empty for a verse that is not one of the picked ones.
  final String topic;

  /// What the verse means, in plain English.
  final String note;

  /// Who says the verse. Only for a verse without a topic.
  final String speaker;

  /// The first and last verse that [note] is about, when it explains a whole
  /// passage and not this verse alone.
  final (int, int)? passage;

  /// Such as "Peace", or who speaks in a verse without a topic.
  String get label => topics[topic] ?? speaker;
}

Future<List<Verse>> loadVerses(AssetBundle bundle) async {
  final raw = jsonDecode(await bundle.loadString('assets/verses.json')) as List;
  return [for (final v in raw) Verse.fromJson(v as Map<String, dynamic>)];
}

/// Every verse, in the order of the books.
class WholeText {
  WholeText._(this.verses, this._step, this.widgetIds) {
    for (final (i, v) in verses.indexed) {
      _index[v.id] = i;
      (_books[v.book] ??= []).add(v);
    }
  }

  final List<Verse> verses;
  final int _step;

  /// The verses that make sense by themselves, in the order the widgets show
  /// them.
  final List<String> widgetIds;
  final _index = <String, int>{};
  final _books = <String, List<Verse>>{};

  Verse? operator [](String id) => switch (_index[id]) {
    final i? => verses[i],
    null => null,
  };

  List<Verse> book(String id) => _books[id]!;

  /// "For you" jumps through the verses, so that neighbors come from different
  /// chapters, and shows every verse once before any comes again.
  late final List<Verse> mixed = [
    for (var i = 0; i < verses.length; i++) verses[i * _step % verses.length],
  ];
  late final _places = {for (final (i, v) in mixed.indexed) v.id: i};

  /// Where a verse stands in [mixed]. The widget has the same numbers.
  int placeOf(Verse v) => _places[v.id]!;

  /// The verse for a day: one that makes sense by itself.
  Verse daily(DateTime now) =>
      this[widgetIds[dayNumber(now) % widgetIds.length]]!;
}

/// Reads `assets/cards.json`, made by tool/build_assets.py. The [picked] verses
/// keep their own explanations.
Future<WholeText> loadWholeText(AssetBundle bundle, List<Verse> picked) async {
  final raw = jsonDecode(
    await bundle.loadString('assets/cards.json', cache: false),
  ) as Map<String, dynamic>;
  final own = {for (final v in picked) v.id: v};
  final verses = <Verse>[];
  for (final MapEntry(key: book, value: data)
      in (raw['books'] as Map<String, dynamic>).entries) {
    final notes = (data['notes'] as List).cast<List<dynamic>>();
    for (final (i, speakers) in (data['speakers'] as List).indexed) {
      for (final (j, speaker) in (speakers as List).indexed) {
        final place = VersePlace(book, i + 1, j + 1);
        if (own[place.id] case final verse?) {
          verses.add(verse);
          continue;
        }
        final [_, int first, int last, String note] = notes.firstWhere(
          (p) =>
              p[0] == place.chapter &&
              place.verse >= (p[1] as int) &&
              place.verse <= (p[2] as int),
        );
        verses.add(
          Verse(
            id: place.id,
            book: book,
            chapter: place.chapter,
            number: place.verse,
            reference: place.reference,
            topic: '',
            note: note,
            speaker: speaker as String,
            passage: (first, last),
          ),
        );
      }
    }
  }
  return WholeText._(
    verses,
    raw['step'] as int,
    (raw['widget'] as List).cast<String>(),
  );
}

/// Position of the daily verse in a list of [length] verses.
///
/// `VerseWidget.swift` uses the same rule, so the widget and the app always
/// show the same verse on the same day. Change both together.
int dailyIndex(DateTime now, int length) => (dayNumber(now) * 37) % length;

/// Days since 1970 on the person's own calendar.
int dayNumber(DateTime now) => DateTime.utc(
  now.year,
  now.month,
  now.day,
).difference(DateTime.utc(1970)).inDays;

final _unfinished = RegExp(r'(?:\s*[,;:—–-]\s*|(?<=\w))([”’]*)$');

/// How a verse reads by itself, outside its chapter. A verse can start or stop in the
/// middle of a sentence or a quotation, so this adds "…" and the missing
/// quotation marks. No word changes, and the reader always shows the verse as printed.
///
/// The same rules as tool/card_text.py, which prepares the widget's verses.
String cardText(String verse) {
  var text = verse.replaceFirstMapped(_unfinished, (m) => '…${m[1]}');
  if (text.startsWith(RegExp('[“‘]*[a-z]'))) {
    text = text.replaceFirstMapped(RegExp('^[“‘]*'), (m) => '${m[0]}…');
  }
  var open = 0, missing = 0;
  for (final mark in text.split('')) {
    if (mark == '“') open++;
    if (mark == '”') open > 0 ? open-- : missing++;
  }
  text = '${'“' * missing}$text${'”' * open}';
  // A quotation inside a quotation.
  final closed = text.contains(RegExp('[.!?,…]’'));
  if (closed && !text.contains('‘')) {
    text = text.replaceFirstMapped(RegExp('^“*'), (m) => '${m[0]}‘');
  } else if (!closed && text.contains('‘')) {
    text = text.replaceFirstMapped(RegExp(r'”*$'), (m) => '’${m[0]}');
  }
  return text;
}
