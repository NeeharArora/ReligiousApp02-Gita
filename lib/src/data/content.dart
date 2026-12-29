import 'dart:convert';

import 'package:flutter/services.dart';

class Verse {
  const Verse({
    required this.id,
    required this.book,
    required this.chapter,
    required this.number,
    required this.reference,
    required this.topic,
    required this.note,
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
  final String topic;

  /// What the verse means, in plain English.
  final String note;
}

Future<List<Verse>> loadVerses(AssetBundle bundle) async {
  final raw = jsonDecode(await bundle.loadString('assets/verses.json')) as List;
  return [for (final v in raw) Verse.fromJson(v as Map<String, dynamic>)];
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
