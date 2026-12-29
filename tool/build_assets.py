"""Build everything the app and the widget show from the spreadsheets in content/.

Usage: build_assets.py
content/README.md explains the spreadsheets. Run this after changing them. It writes
  assets/texts/*.json      the translations that are inside the app
  downloads/*.json         the ones that can be downloaded
  assets/verses.json       the picked verses, by topic
  assets/cards.json        what the app needs for a card of every other verse
  ios/VerseWidget/         verses.json, and the choices in VerseWidget.swift
  lib/src/data/library.dart
"""
import csv, hashlib, json, math, os, random, re, shutil, subprocess, sys

from card_text import card_text

R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# Not possible as names in Swift, or used by the widget itself.
TAKEN = set('app all self in is as do if for let var case class enum func init nil true false return static struct '
            'switch where while repeat default import public private internal protocol extension operator break '
            'continue else guard defer throw throws try catch super any some subscript typealias rethrows inout'.split())
problems = []


def bad(text):
    problems.append(text)


def stop_if_bad():
    if problems:
        for p in problems[:30]:
            print('PROBLEM', p)
        sys.exit(f'{len(problems)} problems in content/. Nothing was changed.')


def read(name, columns):
    """The rows of a spreadsheet, with every cell trimmed."""
    raw = open(f'{R}/content/{name}.csv', 'rb').read()
    try:
        lines = raw.decode('utf-8-sig')
    except UnicodeDecodeError:
        sys.exit(f'{name}.csv: save it as "CSV UTF-8".')
    rows = list(csv.DictReader(lines.splitlines(keepends=True)))
    head = list(rows[0]) if rows else []
    missing = [c for c in columns if c not in head]
    if missing:
        sys.exit(f'{name}.csv has no column {", ".join(missing)}.')
    out = []
    for i, row in enumerate(rows, 2):
        if None in row or None in row.values():
            bad(f'{name}.csv, entry {i - 1}: it has a different number of cells than the first row')
            continue
        row = {k: '\n'.join(' '.join(l.split()) for l in v.strip().splitlines() if l.strip()) for k, v in row.items()}
        if any(row.values()):
            out.append(row)
    return out


def ids(name, rows, pattern):
    seen = set()
    for r in rows:
        if not re.fullmatch(pattern, r['id']) or r['id'] in TAKEN:
            bad(f'{name}.csv: "{r["id"]}" cannot be used as an id')
        if r['id'] in seen:
            bad(f'{name}.csv: {r["id"]} is there twice')
        seen.add(r['id'])


books = read('books', ['id', 'name', 'short name', 'group'])
topics = read('topics', ['id', 'name'])
translations = read('translations', ['id', 'name', 'abbreviation', 'description', 'where'])
chapters = read('chapters', ['book', 'chapter', 'title', 'opening'])
passages = read('passages', ['book', 'chapter', 'first', 'last', 'explanation'])
credits = {r['key']: r['text'] for r in read('credits', ['key', 'text'])}
verses = read('verses', ['book', 'chapter', 'verse', 'topic', 'explanation', 'speaker', 'widget', *(t['id'] for t in translations)])
ids('books', books, '[A-Z0-9]{2,6}')
ids('topics', topics, '[a-z][a-zA-Z]*')
ids('translations', translations, '[a-z][a-zA-Z]*')
if not translations or translations[0]['where'] != 'app':
    bad('translations.csv: the first translation must have "app" in the column where')
for t in translations:
    if t['where'] not in ('app', 'download'):
        bad(f'translations.csv: {t["id"]} needs "app" or "download" in the column where')
for name, rows in (('books', books), ('topics', topics), ('translations', translations)):
    for r in rows:
        for key, value in r.items():
            if not value:
                bad(f'{name}.csv: {r["id"]} has nothing in the column {key}')
for key in ('explanation_credit', 'translation_sources', 'explanation_sources'):
    if not credits.get(key):
        bad(f'credits.csv has no {key}')
stop_if_bad()

short = {b['id']: b['short name'] for b in books}
main = translations[0]['id']
library = {b['id']: [] for b in books}
for r in verses:
    where = f'verses.csv: {r["book"]} {r["chapter"]}:{r["verse"]}'
    if r['book'] not in short or not r['chapter'].isdecimal() or not r['verse'].isdecimal():
        bad(f'{where} is not a place in a book of books.csv')
        continue
    chapter, verse, all_ = int(r['chapter']), int(r['verse']), library[r['book']]
    # In order, without gaps, because the number of a verse is its place in the list.
    if verse == 1 and chapter == len(all_) + 1:
        all_.append([])
    if chapter != len(all_) or verse != len(all_[-1]) + 1:
        bad(f'{where} is out of order, missing before this, or there twice')
        break
    all_[-1].append(r)
    if not r[main]:
        bad(f'{where} has no text in the first translation')
    if r['topic']:
        if r['topic'] not in {t['id'] for t in topics}:
            bad(f'{where} has the topic "{r["topic"]}", which is not in topics.csv')
        if not r['explanation']:
            bad(f'{where} has a topic but no explanation')
    elif r['explanation']:
        bad(f'{where} has an explanation but no topic')
    if not r['speaker']:
        bad(f'{where} does not say who speaks')
    if r['widget'] not in ('', 'yes'):
        bad(f'{where} has "{r["widget"]}" in the column widget. Write yes, or nothing')
    if r['topic'] and not r['widget']:
        bad(f'{where} has a topic, so it needs yes in the column widget')
for b in books:
    if not library[b['id']]:
        bad(f'verses.csv has nothing for {b["name"]}')
for t in topics:
    if not any(r['topic'] == t['id'] for r in verses):
        bad(f'verses.csv has no verse for the topic {t["name"]}')
titles, openings = {}, {}
for r in chapters:
    if r['book'] not in short or not r['chapter'].isdecimal():
        bad(f'chapters.csv: {r["book"]} {r["chapter"]} is not a chapter')
    else:
        for key, to in (('title', titles), ('opening', openings)):
            if r[key]:
                to[f'{r["book"]} {int(r["chapter"])}'] = r[key]
stop_if_bad()
notes = {b: [] for b in library}
explained = set()
for r in passages:
    where = f'passages.csv: {r["book"]} {r["chapter"]}:{r["first"]}-{r["last"]}'
    if r['book'] not in short or not all(r[k].isdecimal() for k in ('chapter', 'first', 'last')) or not r['explanation']:
        bad(f'{where} is not complete')
        continue
    chapter, first, last = int(r['chapter']), int(r['first']), int(r['last'])
    if not 1 <= chapter <= len(library[r['book']]) or not 1 <= first <= last <= len(library[r['book']][chapter - 1]):
        bad(f'{where} is not a passage of the book')
        continue
    for v in range(first, last + 1):
        if (r['book'], chapter, v) in explained:
            bad(f'{where} explains verse {v} a second time')
        explained.add((r['book'], chapter, v))
    notes[r['book']].append([chapter, first, last, r['explanation'].replace('\n', ' ')])
for r in verses:
    if not r['topic'] and (r['book'], int(r['chapter']), int(r['verse'])) not in explained:
        bad(f'{r["book"]} {r["chapter"]}:{r["verse"]} has no explanation, in verses.csv or in passages.csv')
cards = [r for r in verses if r['topic']]
if len(cards) % 37 == 0:
    # The verse of the day is number 37 × day.
    bad(f'{len(cards)} cards cannot be shown in turn. Add or remove one.')
stop_if_bad()


def flat(s):
    return s.replace('\n', ' ')


def layout(s):
    """[gap before the verse, then for each line: where it starts, its indent, gap before it]."""
    lines, out, at = s.split('\n'), [0], 0
    if len(lines) == 1:
        return None
    # A poem has four lines or more. Fewer come from a line such as "Arjuna said:".
    for line in lines:
        out += [at, int(len(lines) > 3), 0]
        at += len(line.encode('utf-16-le')) // 2 + 1
    return out


def save(path, data, **how):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    raw = json.dumps(data, ensure_ascii=False, **how).encode()
    open(path, 'wb').write(raw)
    return len(raw), hashlib.sha256(raw).hexdigest()


for folder in ('assets/texts', 'downloads'):
    shutil.rmtree(f'{R}/{folder}', ignore_errors=True)
files = {}
for t in translations:
    data = {'name': t['name'], 'titles': titles, 'openings': openings, 'layout': {}, 'books': {}}
    for b, all_ in library.items():
        data['books'][b] = [[flat(r[t['id']]) for r in c] for c in all_]
        for r in (r for c in all_ for r in c):
            if lines := layout(r[t['id']]):
                data['layout'][f'{b} {int(r["chapter"])}:{int(r["verse"])}'] = lines
    folder = 'assets/texts' if t['where'] == 'app' else 'downloads'
    files[t['id']] = save(f'{R}/{folder}/{t["id"]}.json', data, separators=(',', ':'))

# Mixes the topics, so that neighboring cards differ. The fixed seed keeps the order.
random.Random(7).shuffle(cards)
inside = [t for t in translations if t['where'] == 'app']
def place(r):
    return r['book'], int(r['chapter']), int(r['verse'])


# "For you" jumps through all verses in steps, see WholeText.mixed in content.dart.
step = next(s for s in range(len(verses) * 5 // 8, len(verses) * 2) if math.gcd(s, len(verses)) == 1)
mixed = {place(verses[i * step % len(verses)]): i for i in range(len(verses))}
# The picked ones first in the order of the cards, then all are mixed again with the others.
extra = [r for r in verses if r['widget'] and not r['topic']]
shown = cards + extra
order = list(range(len(shown)))
random.Random(11).shuffle(order)
out, widget = [], []
for r in shown:
    chapter, verse = int(r['chapter']), int(r['verse'])
    id, ref = f'{r["book"]}-{chapter}-{verse}', f'{short[r["book"]]} {chapter}:{verse}'
    if r['topic']:
        out.append(dict(id=id, book=r['book'], chapter=chapter, verse=verse, ref=ref, topic=r['topic'],
                    note=flat(r['explanation'])))
    widget.append(dict(id=id, ref=ref, topic=r['topic'], place=mixed[place(r)],
                       texts={t['id']: card_text(flat(r[t['id']] or r[main])) for t in inside}))
save(f'{R}/assets/verses.json', out, indent=1)
for w, i in zip(widget, order):
    w['turn'] = i
save(f'{R}/assets/cards.json', {
    'step': step,
    # The verse of the day is the next of these. The widgets go through the same list.
    'widget': [w['id'] for w in sorted(widget, key=lambda w: w['turn'])],
    'books': {b: {'speakers': [[r['speaker'] for r in c] for c in all_], 'notes': notes[b]} for b, all_ in library.items()},
}, indent=None, separators=(',', ':'))
save(f'{R}/ios/VerseWidget/verses.json', widget, indent=1)

# Stand-in text always calls itself a sample, see make_sample_content.py.
everything = [*credits.values(), *titles.values(), *(v for t in translations for v in t.values()),
              *(v for r in verses for v in r.values()),
              *(r['explanation'] for r in passages)]
is_sample = any(re.search(r'\bsample (verse|text|title|translation|explanation)\b', v, re.I) for v in everything)


def dart(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$').replace('\n', '\\n') + "'"


def swift(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'


def info(t):
    size, sha = files[t['id']]
    more = f'downloadSha256: {dart(sha)}, downloadBytes: {size},' if t['where'] == 'download' else ''
    return (f'TranslationInfo(id: {dart(t["id"])}, name: {dart(t["name"])}, abbreviation: {dart(t["abbreviation"])}, '
            f'description: {dart(t["description"])}, {more}),')


nl = '\n'
target = f'{R}/lib/src/data/library.dart'
open(target, 'w', encoding='utf-8').write(f'''// Written by tool/build_assets.py from the spreadsheets in content/.
// Change those, not this file.
// ignore_for_file: lines_longer_than_80_chars
import 'scripture.dart';

/// Whether some of the text only fills the pages until the real one is ready.
const usesSampleText = {str(is_sample).lower()};

/// The books in order, with the name for a verse's reference and the group
/// they are listed under.
const bookNames = <String, ({{String name, String short, String group}})>{{
{nl.join(f'{dart(b["id"])}: (name: {dart(b["name"])}, short: {dart(b["short name"])}, group: {dart(b["group"])},),' for b in books)}
}};

/// Topics a person can filter verses and widgets by.
const topics = <String, String>{{
{nl.join(f'{dart(t["id"])}: {dart(t["name"])},' for t in topics)}
}};

const defaultTranslationId = {dart(main)};

const translationCatalog = <TranslationInfo>[
{nl.join(map(info, translations))}
];

/// Shown below every explanation.
const explanationCredit = {dart(flat(credits['explanation_credit']))};

const translationSources = {dart(credits['translation_sources'])};
const explanationSources = {dart(credits['explanation_sources'])};
''')
try:
    subprocess.run(['dart', 'format', target], check=True, stdout=subprocess.DEVNULL)
except FileNotFoundError:
    print('Now run: dart format lib/src/data/library.dart')


def choice(name, title, first, items):
    cases = ', '.join([*first, *(i['id'] for i in items)])
    labels = {'app': 'Same as the app', 'all': 'All topics'}
    rows = [f'    .{f}: {swift(labels[f])},' for f in first] + [f'    .{i["id"]}: {swift(i["name"])},' for i in items]
    return f'''enum {name}: String, AppEnum {{
  case {cases}

  static var typeDisplayRepresentation: TypeDisplayRepresentation = {swift(title)}
  static var caseDisplayRepresentations: [{name}: DisplayRepresentation] = [
{nl.join(rows)}
  ]
}}'''


first = widget[0]
# A choice between translations only makes sense when there is one.
several = len(translations) > 1
if several:
    translation_choice = choice('TranslationChoice', 'Translation', ['app'], inside) + '\n\n'
    translation_part = '''  @Parameter(title: "Translation", default: .app) var translation: TranslationChoice
'''
    translation_rule = 'translation == .app ? shared.translation : translation.rawValue'
else:
    translation_choice, translation_part, translation_rule = '', '', 'shared.translation'
block = f'''{translation_choice}{choice('TopicChoice', 'Topic', ['app', 'all'], topics)}

struct VerseWidgetIntent: WidgetConfigurationIntent {{
  static var title: LocalizedStringResource = "Verse"
  static var description = IntentDescription("Choose what the verse widget shows.")

{translation_part}  @Parameter(title: "Topic", default: .app) var topic: TopicChoice
  @Parameter(title: "Color", default: .app) var color: ColorChoice
  /// Not named `pace` like the choice before it, which widgets already on a
  /// Home Screen have kept as "once a day".
  @Parameter(title: "New verse", default: .app) var interval: IntervalChoice

  func translationId(_ shared: SharedChoices) -> String {{
    {translation_rule}
  }}
}}

private let defaultTranslation = {swift(main)}
private let translationLabels: [String: String] = [
{nl.join(f'  {swift(t["id"])}: {swift(t["abbreviation"])},' for t in inside)}
]

/// Shown for a moment, before the widget has read its verses.
private let sampleVerse = (
  id: {swift(first['id'])}, reference: {swift(first['ref'])},
  text: {swift(first['texts'][main])}
)
'''
path = f'{R}/ios/VerseWidget/VerseWidget.swift'
code = open(path, encoding='utf-8').read()
start, end = '// BEGIN CONTENT (written by tool/build_assets.py)\n', '// END CONTENT\n'
before, rest = code.split(start)
open(path, 'w', encoding='utf-8').write(before + start + block + end + rest.split(end)[1])

lengths = [len(c['note'].split()) for c in out] + [len(n[3].split()) for b in notes.values() for n in b]
print(f'{len(verses)} verses, {len(cards)} picked, {len(widget)} for the widgets, {len(passages)} passages, {len(books)} books, {len(translations)} translations')
print(f'Explanations have {min(lengths)} to {max(lengths)} words. 40 to 100 look best.')
for t in topics:
    print(f'  {t["name"]}: {sum(c["topic"] == t["id"] for c in cards)}')
if is_sample:
    print('Some of it is still sample text. The App Store upload is refused until all of it is replaced.')
