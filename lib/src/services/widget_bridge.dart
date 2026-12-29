import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

/// Must match the App Group in both `.entitlements` files and in
/// `VerseWidget.swift`.
const appGroup = 'group.com.dailygita4u.app';

/// What the Home Screen and Lock Screen widgets need to know from the app.
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.translation,
    required this.translationLabel,
    required this.theme,
    required this.topic,
    required this.interval,
    required this.usesAllVerses,
    this.downloadedTexts,
  });

  final String translation;
  final String translationLabel;
  final String theme;
  final String topic;

  /// How many minutes each verse stays.
  final int interval;

  /// Whether the verses come from all of them or from the picked ones.
  final bool usesAllVerses;

  /// Verse texts by id, for a translation that is not built into the widget.
  final Map<String, String>? downloadedTexts;
}

abstract class WidgetBridge {
  Future<void> publish(WidgetSnapshot state);

  /// Ids of verses the person tapped on the widget.
  Stream<String> get openedVerses;
}

class HomeScreenWidgetBridge implements WidgetBridge {
  bool _ready = false;

  Future<void> _prepare() async {
    if (_ready) return;
    await HomeWidget.setAppGroupId(appGroup);
    _ready = true;
  }

  @override
  Future<void> publish(WidgetSnapshot state) async {
    try {
      await _publish(state);
    } on PlatformException catch (e) {
      // Without a shared App Group the widget still shows a verse.
      debugPrint('Widget not updated: $e');
    }
  }

  Future<void> _publish(WidgetSnapshot state) async {
    await _prepare();
    final texts = state.downloadedTexts;
    await Future.wait([
      HomeWidget.saveWidgetData('translation', state.translation),
      HomeWidget.saveWidgetData('translation_label', state.translationLabel),
      HomeWidget.saveWidgetData('theme', state.theme),
      HomeWidget.saveWidgetData('topic', state.topic),
      HomeWidget.saveWidgetData('interval', state.interval),
      HomeWidget.saveWidgetData(
        'verses',
        state.usesAllVerses ? 'whole' : 'picked',
      ),
      HomeWidget.saveWidgetData<String>(
        'texts',
        texts == null ? null : jsonEncode(texts),
      ),
    ]);
    await HomeWidget.updateWidget(iOSName: 'VerseWidget');
  }

  @override
  Stream<String> get openedVerses async* {
    await _prepare();
    final first = _verseId(await HomeWidget.initiallyLaunchedFromHomeWidget());
    if (first != null) yield first;
    yield* HomeWidget.widgetClicked
        .map(_verseId)
        .where((id) => id != null)
        .cast<String>();
  }

  static String? _verseId(Uri? uri) => uri?.queryParameters['id'];
}
