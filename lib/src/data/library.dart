// Written by tool/build_assets.py from the spreadsheets in content/.
// Change those, not this file.
// ignore_for_file: lines_longer_than_80_chars
import 'scripture.dart';

/// Whether some of the text only fills the pages until the real one is ready.
const usesSampleText = true;

/// The books in order, with the name for a verse's reference and the group
/// they are listed under.
const bookNames = <String, ({String name, String short, String group})>{
  'BG': (name: 'Bhagavad Gita', short: 'Gita', group: 'Gita'),
  'ISHA': (
    name: 'Isha Upanishad',
    short: 'Isha Upanishad',
    group: 'Upanishads',
  ),
};

/// Topics a person can filter verses and widgets by.
const topics = <String, String>{
  'dharma': 'Dharma',
  'karma': 'Karma',
  'devotion': 'Devotion',
  'knowledge': 'Knowledge',
  'soul': 'Self',
  'peace': 'Peace',
  'detachment': 'Detachment',
  'faith': 'Faith',
  'service': 'Service',
  'courage': 'Courage',
};

const defaultTranslationId = 'one';

const translationCatalog = <TranslationInfo>[
  TranslationInfo(
    id: 'one',
    name: 'Sample translation one',
    abbreviation: 'S1',
    description: 'The first translation',
  ),
  TranslationInfo(
    id: 'two',
    name: 'Sample translation two',
    abbreviation: 'S2',
    description: 'The second translation',
  ),
  TranslationInfo(
    id: 'three',
    name: 'Sample translation three',
    abbreviation: 'S3',
    description: 'One to download',
    downloadSha256:
        'ad826b5fb6e3f4b1226434014665ad094a74c16950ab5bfcf4f564ee497cdf5e',
    downloadBytes: 86288,
  ),
];

/// Shown below every explanation.
const explanationCredit = 'Sample explanation';

const translationSources =
    'Sample text: the names of the translators and the sources will stand here.';
const explanationSources =
    'Sample text: who wrote the explanations, and what they are based on, will stand here.';
