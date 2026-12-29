import 'package:material_ui/material_ui.dart';

import '../data/library.dart';
import 'translation_list.dart';
import 'coffee_screen.dart';
import 'help_screen.dart';
import 'modules.dart';
import 'widget_guide_screen.dart';
import 'widget_interval_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Settings',
      children: [
        if (translationCatalog.length > 1)
          const Tile(
            title: 'Translation',
            padding: EdgeInsets.fromLTRB(4, 6, 4, 8),
            child: TranslationList(),
          ),
        LinkTile(
          icon: Icons.widgets_rounded,
          label: 'Add the verse widget',
          detail: 'Step by step, with pictures',
          onTap: () => openScreen(context, const WidgetGuideScreen()),
        ),
        const WidgetIntervalTile(),
        const CoffeeTile(),
        if (HelpScreen.isReady)
          LinkTile(
            icon: Icons.mail_rounded,
            label: 'Help and contact',
            onTap: () => openScreen(context, const HelpScreen()),
          ),
        LinkTile(
          icon: Icons.privacy_tip_rounded,
          label: 'Privacy',
          onTap: () => openScreen(context, const PrivacyScreen()),
        ),
        LinkTile(
          icon: Icons.info_rounded,
          label: 'Sources and licenses',
          onTap: () => openScreen(context, const SourcesScreen()),
        ),
      ],
    );
  }
}

/// The same wording as `docs/privacy-policy.md`. Change both together.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Privacy',
    intro: 'This app does not collect any information about you.',
    children: [
      for (final (title, body) in privacyPolicy)
        Tile(
          title: title,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Text(body, style: Theme.of(context).textTheme.bodyLarge),
        ),
    ],
  );
}

const privacyPolicy = [
  (
    'What stays on your iPhone',
    'Your choices, your saved verses and the chapter you read last are kept '
        'only on your iPhone. We never receive them.',
  ),
  (
    'Buying a coffee',
    'Apple handles every payment. The app only learns from Apple whether a '
        'payment went through. We never see your name or payment details.',
  ),
  (
    'Photos',
    'If you save a wallpaper, the app asks to add it to your photos. It cannot '
        'see the photos you already have.',
  ),
  (
    'Writing to us',
    'If you write to us, we see your email address and what you wrote. We use '
        'them only to answer you.',
  ),
  (
    'Sharing and deleting',
    'There are no ads, accounts, trackers or analytics, so there is nothing to '
        'share. Deleting the app removes everything it kept on your iPhone.',
  ),
];

class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget part(String title, String body) => Tile(
      title: title,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: SelectableText(body, style: text.bodyLarge),
    );
    return AppPage(
      title: 'Sources',
      children: [
        if (usesSampleText)
          part(
            'Sample text',
            'The verses and explanations in this version only fill the pages. '
                'They are not from any scripture.',
          ),
        part(
          'Translations',
          '$translationSources On a verse page, “…” marks a verse that is part '
              'of a longer sentence.',
        ),
        part('Explanations', explanationSources),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => showLicensePage(context: context),
            child: const Text('Software licenses'),
          ),
        ),
      ],
    );
  }
}
