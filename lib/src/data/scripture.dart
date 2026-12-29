import 'dart:convert';

import 'library.dart';

/// A translation the app knows about, whether or not its text is on the phone yet.
class TranslationInfo {
  const TranslationInfo({
    required this.id,
    required this.name,
    required this.abbreviation,
    required this.description,
    this.downloadSha256,
    this.downloadBytes,
  });

  final String id;
  final String name;
  final String abbreviation;
  final String description;

  /// Set only for translations that are downloaded. The file must match this hash.
  final String? downloadSha256;
  final int? downloadBytes;

  bool get isBuiltIn => downloadSha256 == null;
}

TranslationInfo translationInfo(String id) =>
    translationCatalog.firstWhere((t) => t.id == id);

/// One line of a verse as the publisher prints it.
typedef PrintedLine = ({String text, int indent, bool gapBefore});

class Scripture {
  Scripture._(
    this._books,
    this._titles,
    this._openings,
    this._notes,
    this._layout,
  );

  factory Scripture.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return Scripture._(
      json['books'] as Map<String, dynamic>,
      json['titles'] as Map<String, dynamic>? ?? const {},
      json['openings'] as Map<String, dynamic>? ?? const {},
      json['notes'] as Map<String, dynamic>? ?? const {},
      json['layout'] as Map<String, dynamic>? ?? const {},
    );
  }

  final Map<String, dynamic> _books;
  final Map<String, dynamic> _titles;
  final Map<String, dynamic> _openings;
  final Map<String, dynamic> _notes;
  final Map<String, dynamic> _layout;

  int chapterCount(String book) => (_books[book] as List?)?.length ?? 0;

  /// The verses of a chapter in order. A verse this translation leaves out is empty.
  List<String> chapter(String book, int number) =>
      ((_books[book] as List)[number - 1] as List).cast<String>();

  /// The name of a chapter, when it has one.
  String? chapterTitle(String book, int chapter) =>
      _titles['$book $chapter'] as String?;

  /// Words before the first verse that have no number of their own.
  String? chapterOpening(String book, int chapter) =>
      _openings['$book $chapter'] as String?;

  /// Why a verse is empty in this translation.
  String? note(String book, int chapter, int verse) =>
      _notes['$book $chapter:$verse'] as String?;

  /// The lines of a verse. Prose is one line with indent 0; poetry has indents
  /// 1 and 2, and 3 for words set at the right edge, such as "Selah". The first line's gap also marks a new paragraph or stanza.
  List<PrintedLine> lines(String book, int chapter, int verse) {
    final words = text(book, chapter, verse) ?? '';
    final marks = (_layout['$book $chapter:$verse'] as List?)?.cast<int>();
    final gap = marks != null && marks[0] == 1;
    if (marks == null || marks.length == 1) {
      return [(text: words, indent: 0, gapBefore: gap)];
    }
    return [
      for (var i = 1; i < marks.length; i += 3)
        (
          text: words
              .substring(
                marks[i],
                i + 3 < marks.length ? marks[i + 3] : words.length,
              )
              .trimRight(),
          indent: marks[i + 1],
          gapBefore: i == 1 ? gap : marks[i + 2] == 1,
        ),
    ];
  }

  /// The verse text, or null when this translation leaves the verse out.
  String? text(String book, int chapter, int verse) {
    final chapters = _books[book] as List?;
    if (chapters == null || chapter > chapters.length) return null;
    final verses = chapters[chapter - 1] as List;
    if (verse > verses.length) return null;
    final text = verses[verse - 1] as String;
    return text.isEmpty ? null : text;
  }
}
