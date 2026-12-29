"""Build everything the app and the widget show from the spreadsheets in content/.

Usage: build_assets.py
content/README.md explains the spreadsheets. Run this after changing them. It writes
  assets/texts/*.json      the translations that are inside the app
  downloads/*.json         the ones that can be downloaded
  assets/verses.json       the cards
  ios/VerseWidget/         verses.json, and the choices in VerseWidget.swift
  lib/src/data/library.dart
"""
import csv, hashlib, json, os, random, re, shutil, subprocess, sys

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
chapters = read('chapters', ['book', 'chapter', 'title'])
credits = {r['key']: r['text'] for r in read('credits', ['key', 'text'])}
verses = read('verses', ['book', 'chapter', 'verse', 'topic', 'explanation', *(t['id'] for t in translations)])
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
for b in books:
    if not library[b['id']]:
        bad(f'verses.csv has nothing for {b["name"]}')
for t in topics:
    if not any(r['topic'] == t['id'] for r in verses):
        bad(f'verses.csv has no verse for the topic {t["name"]}')
titles = {}
for r in chapters:
    if r['book'] not in short or not r['chapter'].isdecimal():
        bad(f'chapters.csv: {r["book"]} {r["chapter"]} is not a chapter')
    elif r['title']:
        titles[f'{r["book"]} {int(r["chapter"])}'] = r['title']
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
    for line in lines:
        out += [at, 1, 0]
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
    data = {'name': t['name'], 'titles': titles, 'layout': {}, 'books': {}}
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
out, widget = [], []
for r in cards:
    chapter, verse = int(r['chapter']), int(r['verse'])
    id, ref = f'{r["book"]}-{chapter}-{verse}', f'{short[r["book"]]} {chapter}:{verse}'
    out.append(dict(id=id, book=r['book'], chapter=chapter, verse=verse, ref=ref, topic=r['topic'],
                    note=flat(r['explanation'])))
    widget.append(dict(id=id, ref=ref, topic=r['topic'],
                       texts={t['id']: card_text(flat(r[t['id']] or r[main])) for t in inside}))
save(f'{R}/assets/verses.json', out, indent=1)
save(f'{R}/ios/VerseWidget/verses.json', widget, indent=1)

# Stand-in text always calls itself a sample, see make_sample_content.py.
everything = [*credits.values(), *titles.values(), *(v for t in translations for v in t.values()),
              *(v for r in verses for v in r.values())]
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
block = f'''{choice('TranslationChoice', 'Translation', ['app'], inside)}

{choice('TopicChoice', 'Topic', ['app', 'all'], topics)}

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

lengths = [len(c['note'].split()) for c in out]
print(f'{len(verses)} verses, {len(cards)} cards, {len(books)} books, {len(translations)} translations')
print(f'Explanations have {min(lengths)} to {max(lengths)} words. 60 to 100 look best.')
for t in topics:
    print(f'  {t["name"]}: {sum(c["topic"] == t["id"] for c in cards)}')
if is_sample:
    print('Some of it is still sample text. The App Store upload is refused until all of it is replaced.')
