import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:verse_app/src/app_state.dart';
import 'package:verse_app/src/data/scripture.dart';
import 'package:verse_app/src/data/books.dart';
import 'package:verse_app/src/data/content.dart';
import 'package:verse_app/src/data/library.dart';
import 'package:verse_app/src/services/translation_store.dart';
import 'package:verse_app/src/services/widget_bridge.dart';
import 'package:verse_app/src/ui/card_theme.dart';
import 'package:verse_app/src/ui/settings_screen.dart';

import 'support.dart';

final other = translationCatalog.where((t) => t.isBuiltIn).last;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => now = DateTime(2026, 12, 25, 9));

  test(
    'every card has text in each built-in translation, a note and a topic',
    () async {
      final verses = await loadVerses(rootBundle);
      expect({for (final v in verses) v.id}, hasLength(verses.length));
      for (final info in translationCatalog.where((t) => t.isBuiltIn)) {
        final text = Scripture.parse(
          await rootBundle.loadString('assets/texts/${info.id}.json'),
        );
        for (final v in verses) {
          expect(v.reference, VersePlace.tryParse(v.id)!.reference);
          expect(
            text.text(v.book, v.chapter, v.number),
            // Another translation may leave a verse out.
            info.id == defaultTranslationId ? isNotNull : anything,
            reason: '${info.id} ${v.reference}',
          );
        }
      }
      for (final v in verses) {
        expect(topics, contains(v.topic));
        // Longer ones scroll on every iPhone.
        expect(v.note.split(' ').length, inInclusiveRange(10, 130));
      }
      for (final topic in topics.keys) {
        expect(verses.where((v) => v.topic == topic), isNotEmpty);
      }
    },
  );

  test('lines never change a word', () async {
    for (final info in translationCatalog.where((t) => t.isBuiltIn)) {
      final text = Scripture.parse(
        await rootBundle.loadString('assets/texts/${info.id}.json'),
      );
      for (final book in bookNames.keys) {
        expect(text.chapterCount(book), greaterThan(0));
        for (var c = 1; c <= text.chapterCount(book); c++) {
          for (final (i, words) in text.chapter(book, c).indexed) {
            final lines = text.lines(book, c, i + 1);
            expect(
              lines.map((l) => l.text).join().replaceAll(' ', ''),
              words.replaceAll(' ', ''),
              reason: '${info.id} $book $c:${i + 1}',
            );
            if (words.isNotEmpty) {
              expect(lines.every((l) => l.text.isNotEmpty), isTrue);
            }
          }
        }
      }
    }
  });

  test('saved verses last, newest first, in any translation', () async {
    final app = await makeApp();
    await app.state.toggleSaved('BG-2-47');
    await app.state.toggleSaved('BG-1-1');
    expect(
      [for (final p in app.state.saved) p.reference],
      ['Gita 1:1', 'Gita 2:47'],
    );
    await app.state.setTranslation(other);
    expect(app.state.textAt(app.state.saved.first).source.id, other.id);
    await app.state.toggleSaved('BG-2-47');
    expect(app.state.saved, hasLength(1));
  });

  test('a choice that a new version no longer has is forgotten', () async {
    final app = await makeApp(
      saved: {
        'translation': 'gone',
        'theme': 'gone',
        'reading': 'GONE-3',
        'saved': ['GONE-1-1', 'BG-1-1'],
      },
    );
    expect(app.state.translation.id, defaultTranslationId);
    expect(app.state.color, cardPalettes.first.id);
    expect(app.state.readingPlace.book, bookNames.keys.first);
    expect(app.state.saved, hasLength(1));
  });

  test('printed lines keep every word', () {
    final text = Scripture.parse(
      jsonEncode({
        'books': {
          'BG': [
            ['He said, “Sing to God—sing praises.”', 'Selah.', 'Amen.'],
          ],
        },
        'layout': {
          'BG 1:1': [0, 0, 0, 0, 9, 1, 1, 22, 2, 0],
          'BG 1:2': [1],
        },
      }),
    );
    expect(text.lines('BG', 1, 1), [
      (text: 'He said,', indent: 0, gapBefore: false),
      (text: '“Sing to God—', indent: 1, gapBefore: true),
      (text: 'sing praises.”', indent: 2, gapBefore: false),
    ]);
    expect(text.lines('BG', 1, 2), [
      (text: 'Selah.', indent: 0, gapBefore: true),
    ]);
    expect(text.lines('BG', 1, 3), [
      (text: 'Amen.', indent: 0, gapBefore: false),
    ]);
  });

  test('switching translations quickly keeps the last choice', () async {
    final app = await makeApp();
    final verse = app.state.verses.first;
    final before = app.state.textOf(verse).text;
    final slow = app.state.setTranslation(other);
    await app.state.setTranslation(translationInfo(defaultTranslationId));
    await slow;
    expect(app.state.translation.id, defaultTranslationId);
    expect(app.state.textOf(verse).text, before);
  });

  test('every verse can be shown in every translation', () async {
    final app = await makeApp();
    for (final info in translationCatalog.where((t) => t.isBuiltIn)) {
      await app.state.setTranslation(info);
      final text = app.state.openScripture;
      for (final book in bookNames.keys) {
        for (var c = 1; c <= text.chapterCount(book); c++) {
          for (var v = 1; v <= text.chapter(book, c).length; v++) {
            expect(app.state.textAt(VersePlace(book, c, v)).text, isNotEmpty);
          }
        }
      }
    }
  });

  test('a card completes what a verse leaves open', () {
    expect(cardText('for we walk,'), '…for we walk…');
    expect(cardText('“Come to me. I will give.'), '“Come to me. I will give.”');
    expect(cardText('you go by.”'), '“…you go by.”');
    expect(cardText('and give you peace.’'), '‘…and give you peace.’');
    expect(cardText('It is done.'), 'It is done.');
  });

  test('the widget carries the same verses in the same order', () async {
    final verses = await loadVerses(rootBundle);
    final widget = jsonDecode(
      File('ios/VerseWidget/verses.json').readAsStringSync(),
    ) as List;
    expect(
      [
        for (final w in widget)
          if (w['topic'] != '') w['id'],
      ],
      [for (final v in verses) v.id],
    );
    // The widget's texts come from tool/card_text.py, the cards' from Dart.
    final app = await makeApp();
    for (final info in translationCatalog.where((t) => t.isBuiltIn)) {
      await app.state.setTranslation(info);
      expect(
        [for (final w in widget) (w['texts'] as Map)[info.id]],
        [
          for (final w in widget)
            app.state.textOf(app.state.whole[w['id'] as String]!).text,
        ],
      );
    }
    final swift = File('ios/VerseWidget/VerseWidget.swift').readAsStringSync();
    expect(swift, contains('defaultTranslation = "$defaultTranslationId"'));
    for (final MapEntry(key: id, value: name) in topics.entries) {
      expect(swift, contains('.$id: "$name"'));
    }
    for (final info in translationCatalog.where((t) => t.isBuiltIn)) {
      if (translationCatalog.length > 1) {
        expect(swift, contains('.${info.id}: "${info.name}"'));
      }
      expect(swift, contains('"${info.id}": "${info.abbreviation}"'));
    }
  });

  group('the widget by itself', () {
    // VerseWidget.swift can't run here, so `_WidgetRule` repeats its lines.
    Future<void> compare(TestApp app, int days) async {
      await app.state.setWidgetInterval(wholeDay);
      // From here on the widget knows only this. The app isn't opened again.
      final sent = app.widgets.published.last;
      final rule = _WidgetRule(sent, _carried(sent.usesAllVerses));
      final start = now;
      for (var day = 0; day <= days; day++) {
        now = DateTime(start.year, start.month, start.day + day, 8);
        final (:id, :position) = rule.entry(now);
        final verse = app.state.dailyVerse;
        expect(id, verse.id, reason: 'day $day');
        expect(
          themeAt(app.state.color, position),
          app.state.lookOf(verse).theme,
          reason: 'day $day',
        );
      }
      now = start;
    }

    test('shows the verse of the day', () async {
      for (final verses in ['whole', 'picked']) {
        final app = await makeApp(saved: {'theme': 'temple', 'verses': verses});
        await compare(app, 320);
      }
    });

    test('forgets a topic chosen in an earlier version', () async {
      final app = await makeApp(saved: {'topic': topics.keys.first});
      // The app has no such choice any more: today's verse is from all topics.
      expect(app.widgets.published.last.topic, allTopics);
    });

    test('shows all verses before the app was opened', () {
      for (final all in [true, false]) {
        final carried = _carried(all);
        final rule = _WidgetRule(null, carried, usesAll: all);
        expect({
          for (var h = 0; h < carried.length; h++)
            rule.entry(DateTime.utc(2026, 12, 25, h)).id,
        }, hasLength(carried.length));
      }
    });

    for (final minutes in [1, 5, 15, 30, 60, 95]) {
      test('changes every $minutes minutes', () async {
        final app = await makeApp();
        await app.state.setWidgetInterval(minutes);
        final sent = app.widgets.published.last;
        expect(sent.interval, minutes);
        final carried = _carried(sent.usesAllVerses);
        final rule = _WidgetRule(sent, carried);
        // From a moment at which a new verse begins, within one day.
        final day = DateTime.utc(now.year, now.month, now.day);
        final past = day.difference(DateTime.utc(1970)).inMinutes % minutes;
        final start = DateTime(
          now.year,
          now.month,
          now.day,
        ).add(Duration(minutes: (minutes - past) % minutes));
        final shown = <String>[];
        for (
          var turn = 0;
          turn * minutes < 1200 && turn < carried.length;
          turn++
        ) {
          final from = start.add(Duration(minutes: turn * minutes));
          final to = from.add(Duration(minutes: minutes, seconds: -1));
          expect(rule.entry(from).id, rule.entry(to).id);
          shown.add(rule.entry(from).id);
        }
        expect(shown.length, greaterThan(5));
        expect(shown.toSet(), hasLength(shown.length), reason: 'repeats');
      });
    }

    test('keeps the chosen time, and starts with an hour', () async {
      final app = await makeApp();
      expect(app.widgets.published.last.interval, usualInterval);
      await app.state.setWidgetInterval(135);
      expect(app.widgets.published.last.interval, 135);
      final again = await makeApp(saved: {'widget_interval': 135});
      expect(again.state.widgetInterval, 135);
    });

    test('has the rules that the comparison repeats', () {
      final swift = File('ios/VerseWidget/VerseWidget.swift')
          .readAsStringSync();
      for (final line in [
        'let appGroup = "$appGroup"',
        '(turn * 37) % length',
        'static let usualInterval = $usualInterval',
        'static let wholeDay = $wholeDay',
        'localMinute(date, calendar: calendar) / minutes',
        'let isWhole = topic == "all" && shared.usesAllVerses',
        'let verse = isWhole ? whole[turns % whole.count] : pool[turnIndex(turns, pool.count)]',
        r'static let whole = all.sorted { $0.turn < $1.turn }',
        r'static let picked = all.filter { !$0.topic.isEmpty }',
        'let verses = WidgetVerse.picked',
        'store?.string(forKey: "verses") != "picked"',
        'let pool = matching.isEmpty ? verses : matching',
        'store?.object(forKey: "interval") as? Int ?? VersePicker.usualInterval',
        r'let position = shared.usesAllVerses ? verse.place : verses.firstIndex { $0.id == verse.id } ?? 0',
      ]) {
        expect(swift, contains(line));
      }
      // App Store rule 4.4: nothing is sold in a widget.
      expect(
        swift.toLowerCase(),
        isNot(matches(RegExp('"[^"]*(buy|price|unlock|coffee|premium)'))),
      );
    });
  });

  test('the daily verse changes each day and repeats only after all', () {
    final seen = {
      for (var i = 0; i < 300; i++) dailyIndex(DateTime(2026, 1, 1 + i), 300),
    };
    expect(seen, hasLength(300));
    expect(
      dailyIndex(DateTime(2026, 5, 5, 0, 1), 300),
      dailyIndex(DateTime(2026, 5, 5, 23, 59), 300),
    );
    // VerseWidget.swift must give the same answer for this date.
    expect(dailyIndex(DateTime(2026, 12, 25), 300), 20812 * 37 % 300);
  });

  group('all verses', () {
    test('have a card, each with an explanation', () async {
      final app = await makeApp();
      final whole = app.state.whole;
      final text = app.state.openScripture;
      expect(
        [for (final v in whole.verses) v.id],
        [
          for (final book in bookNames.keys)
            for (var c = 1; c <= text.chapterCount(book); c++)
              for (var v = 1; v <= text.chapter(book, c).length; v++)
                '$book-$c-$v',
        ],
      );
      for (final v in whole.verses) {
        expect(v.note.length, greaterThan(100), reason: v.id);
        expect(v.label, isNotEmpty, reason: v.id);
        if (v.passage case (final first, final last)) {
          expect(v.number, inInclusiveRange(first, last), reason: v.id);
        }
      }
      // The picked verses keep their own explanations and topics.
      for (final v in app.state.verses) {
        expect(whole[v.id], same(v));
      }
    });

    test('the Gita is complete and nothing is a sample', () async {
      final app = await makeApp();
      expect(usesSampleText, isFalse);
      expect(
        [
          for (var c = 1; c <= 18; c++)
            app.state.openScripture.chapter('BG', c).length,
        ],
        [
          47,
          72,
          43,
          42,
          29,
          47,
          30,
          28,
          34,
          42,
          55,
          20,
          34,
          27,
          20,
          24,
          28,
          78,
        ],
      );
      expect(app.state.openScripture.chapterOpening('BG', 13), isNotEmpty);
      expect(app.state.whole['BG-1-1']!.label, 'Dhritarashtra');
      expect(app.state.whole['BG-1-1']!.passage, (1, 2));
    });

    test('come once each, over many openings', () async {
      final app = await makeApp();
      final state = app.state;
      final total = state.whole.verses.length;
      expect(state.feed(allTopics).toSet(), hasLength(total));
      final seen = <String>{};
      for (var opening = 0; opening < 5; opening++) {
        now = now.add(const Duration(days: 1));
        final feed = state.feed(allTopics);
        expect(feed.first, state.dailyVerse);
        for (final v in feed.skip(1).take(10)) {
          expect(seen.add(v.id), isTrue, reason: v.id);
          await state.passed(v);
        }
      }
    });

    test('give the widgets whole sentences', () async {
      final app = await makeApp();
      final lines = _carried(true);
      expect([for (final l in lines) l['id']], app.state.whole.widgetIds);
      expect(lines.length, greaterThan(app.state.verses.length));
      for (final line in lines) {
        final verse = app.state.whole[line['id'] as String]!;
        expect(line['ref'], verse.reference);
        expect(line['place'], app.state.whole.placeOf(verse));
        if (verse.topic.isEmpty) {
          expect(
            (line['texts'] as Map)[defaultTranslationId],
            isNot(contains('…')),
            reason: verse.id,
          );
        }
      }
    });

    test('can be swapped for the picked ones', () async {
      final app = await makeApp();
      await app.state.setUsesAllVerses(false);
      expect(app.widgets.published.last.usesAllVerses, isFalse);
      expect(app.state.feed(allTopics), hasLength(app.state.verses.length));
      expect(app.state.dailyVerse.topic, isNotEmpty);
    });

    test('remember where the person stopped', () async {
      final app = await makeApp();
      final whole = app.state.whole;
      for (final id in ['BG-1-1', 'BG-3-2']) {
        await app.state.setBookPlace(whole[id]!);
      }
      expect([for (final v in app.state.bookPlaces) v.id], ['BG-3-2']);
    });
  });

  test('everything is open from the start', () async {
    final app = await makeApp(
      saved: {
        'saved': ['BG-2-47'],
      },
    );
    expect(app.state.feed(allTopics), hasLength(app.state.whole.verses.length));
    expect(app.state.feed(allTopics).first, app.state.dailyVerse);
    expect(app.state.isSaved('BG-2-47'), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'saved', 'translation'});
  });

  test('the published privacy policy matches the one in the app', () {
    final page = File('docs/privacy-policy.md').readAsStringSync();
    for (final (title, body) in privacyPolicy) {
      expect(page, contains('## $title\n\n$body'));
    }
  });

  final toDownload = translationCatalog.where((t) => !t.isBuiltIn);
  group('downloads', skip: toDownload.isEmpty, () {
    if (toDownload.isEmpty) return;
    final third = toDownload.first;
    final file = File('downloads/${third.id}.json');

    test(
      'a downloaded translation is used, sent to the widget and removable',
      () async {
        final app = await makeApp(
          client: MockClient.streaming((request, _) async {
            expect(
              request.url.toString(),
              'https://texts.test/${third.id}.json',
            );
            return http.StreamedResponse(file.openRead(), 200);
          }),
        );
        await app.state.downloadTranslation(third);
        await app.state.setTranslation(third);
        final verse = app.state.verses.first;
        final text = Scripture.parse(file.readAsStringSync());
        expect(app.state.textOf(verse).source.id, third.id);
        expect(
          app.state.textOf(verse).text,
          cardText(text.text(verse.book, verse.chapter, verse.number)!),
        );
        expect(
          app.widgets.published.last.downloadedTexts,
          hasLength(app.state.whole.widgetIds.length),
        );

        await app.state.removeTranslation(third);
        expect(app.state.translation.id, defaultTranslationId);
        expect(app.state.textOf(verse).source.id, defaultTranslationId);
        expect(app.widgets.published.last.downloadedTexts, isNull);
      },
      skip: !file.existsSync(),
    );

    test('a damaged file is refused', () async {
      final app = await makeApp(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      await expectLater(
        app.state.downloadTranslation(third),
        throwsA(isA<DownloadException>()),
      );
      expect(app.state.translations.isInstalled(third), isFalse);
      expect(app.state.downloadProgress(third), isNull);
    });

    test('a broken saved translation falls back to the default', () async {
      final app = await makeApp();
      File('${app.directory.path}/${third.id}.json')
          .writeAsStringSync('{broken');
      await app.state.setTranslation(third);
      expect(app.state.translation.id, defaultTranslationId);
      expect(app.state.textOf(app.state.verses.first).text, isNotEmpty);
    });
  });

  group('colors', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return (max(x, y) + .05) / (min(x, y) + .05);
    }

    test('text is readable on every color', () {
      for (final t in verseCardThemes) {
        // Text at the top crosses one soft layer of the shapes behind it, and
        // the reference at the bottom crosses up to three.
        for (final (ground, layers) in [(t.top, 1), (t.bottom, 3)]) {
          var shaded = ground;
          for (var i = 0; i <= layers; i++) {
            expect(contrast(t.ink, shaded), greaterThan(4.5), reason: t.id);
            expect(contrast(t.accent, shaded), greaterThan(4.5), reason: t.id);
            shaded = Color.alphaBlend(t.ink.withValues(alpha: .055), shaded);
          }
        }
      }
    });

    test(
      'neighbors differ in every palette, with and without a topic',
      () async {
        final app = await makeApp();
        Future<void> check() async {
          for (final p in cardPalettes) {
            await app.state.setColor(p.id);
            for (final topic in [allTopics, ...topics.keys]) {
              final feed = app.state.feed(topic);
              final first = app.state.verses.firstWhere(feed.contains);
              final ids = [
                for (final v in feed)
                  app.state.lookOf(v, topic: topic).theme.id,
              ];
              for (var i = 1; i < ids.length; i++) {
                // Here the colors begin again, wherever they were.
                if (topic != allTopics && feed[i] == first) continue;
                if (ids[i] == ids[i - 1]) {
                  fail('${p.id} $topic ${ids.length}: $i');
                }
              }
            }
          }
        }

        final start = now;
        for (final day in [0, 1, 2, 20, 290, 300]) {
          now = start.add(Duration(days: day));
          await check();
        }
      },
    );

    test('the widget has the same colors and palettes', () {
      final swift = File('ios/VerseWidget/VerseWidget.swift')
          .readAsStringSync();
      String hex(Color c) =>
          '0x${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
      for (final t in verseCardThemes) {
        expect(
          swift,
          contains(
            '"${t.id}": .init(${[t.top, t.bottom, t.ink, t.accent].map(hex).join(', ')})',
          ),
        );
        expect(swift, contains('.${t.id}: "${t.name}"'));
      }
      for (final p in cardPalettes) {
        expect(swift, contains(p.themeIds.map((id) => '"$id"').join(', ')));
        expect(swift, contains('.${p.id}: "${p.name}"'));
      }
    });
  });
}

/// The verses inside the widget, in the order it goes through them.
List<dynamic> _carried(bool all) {
  final verses = jsonDecode(
    File('ios/VerseWidget/verses.json').readAsStringSync(),
  ) as List;
  return all
      ? (verses..sort((a, b) => (a['turn'] as int) - (b['turn'] as int)))
      : [
          for (final v in verses)
            if (v['topic'] != '') v,
        ];
}

/// `VersePicker` in VerseWidget.swift, line by line, for a widget with the
/// settings it starts with.
class _WidgetRule {
  _WidgetRule(this.shared, this.verses, {bool? usesAll})
    : usesAll = usesAll ?? shared!.usesAllVerses;
  final bool usesAll;
  final WidgetSnapshot? shared;
  final List<dynamic> verses;

  ({String id, int position}) entry(DateTime date) {
    final minutes = shared?.interval ?? usualInterval;
    final turns =
        (dayNumber(date) * wholeDay + date.hour * 60 + date.minute) ~/ minutes;
    if (usesAll) {
      final verse = verses[turns % verses.length];
      return (id: verse['id'] as String, position: verse['place'] as int);
    }
    final position = (turns * 37) % verses.length;
    return (id: verses[position]['id'] as String, position: position);
  }
}
