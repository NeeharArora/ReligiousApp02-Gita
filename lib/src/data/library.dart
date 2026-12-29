// Written by tool/build_assets.py from the spreadsheets in content/.
// Change those, not this file.
// ignore_for_file: lines_longer_than_80_chars
import 'scripture.dart';

/// Whether some of the text only fills the pages until the real one is ready.
const usesSampleText = false;

/// The books in order, with the name for a verse's reference and the group
/// they are listed under.
const bookNames = <String, ({String name, String short, String group})>{
  'BG': (name: 'Bhagavad Gita', short: 'Gita', group: 'Gita'),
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

const defaultTranslationId = 'besant';

const translationCatalog = <TranslationInfo>[
  TranslationInfo(
    id: 'besant',
    name: 'Annie Besant, 1922',
    abbreviation: 'Besant',
    description: 'Complete, in the English of its time',
  ),
];

/// Shown below every explanation.
const explanationCredit = 'Our own explanation, in plain English';

const translationSources =
    'The Bhagavad-Gita, translated by Annie Besant, fourth edition, G. A. Natesan & Co., Madras, 1922. The translation is in the public domain. The typed copy comes from Wikisource (en.wikisource.org), shared under CC BY-SA 4.0 (creativecommons.org/licenses/by-sa/4.0). Changed here: one misprint in 9:16, a few missing full stops, and the shape of the quotation marks. In 11:25 a word is missing in the book. Arjuna’s question before 13:1 has no number here, as in most editions with 700 verses.';
const explanationSources =
    'The explanations were written for this app with the help of AI, some for one verse and most for a whole passage. They are a simple introduction, not the word of a teacher, and traditions read some verses differently.';
