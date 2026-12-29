import 'library.dart';

/// One verse anywhere in the texts.
class VersePlace {
  const VersePlace(this.book, this.chapter, this.verse);

  /// Reads an id such as `BG-2-47`, the same form the cards use.
  static VersePlace? tryParse(String id) {
    final parts = id.split('-');
    if (parts.length != 3 || !bookNames.containsKey(parts[0])) return null;
    final chapter = int.tryParse(parts[1]);
    final verse = int.tryParse(parts[2]);
    if (chapter == null || verse == null) return null;
    return VersePlace(parts[0], chapter, verse);
  }

  final String book;
  final int chapter;
  final int verse;

  String get id => '$book-$chapter-$verse';
  String get reference => '${chapterName(book, chapter)}:$verse';
}

/// What the app calls all of its books together.
String get libraryName =>
    bookNames.length == 1 ? bookNames.values.single.short : 'Scriptures';

/// "Gita 2".
String chapterName(String book, int chapter) =>
    '${bookNames[book]!.short} $chapter';
