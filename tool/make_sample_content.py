"""Fill content/ with stand-in text, so that the app can be built before the real text is ready.

Usage: make_sample_content.py --replace    (overwrites everything in content/*.csv)
Nothing written here is scripture. Every text says "sample".
"""
import csv, os, sys

if sys.argv[1:] != ['--replace']:
    sys.exit(__doc__)
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.makedirs(root + '/content', exist_ok=True)

# How many verses each chapter has. The Gita is counted as 700 verses in all.
GITA = [47, 72, 43, 42, 29, 47, 30, 28, 34, 42, 55, 20, 34, 27, 20, 24, 28, 78]
BOOKS = [('BG', 'Bhagavad Gita', 'Gita', 'Gita', GITA), ('ISHA', 'Isha Upanishad', 'Isha Upanishad', 'Upanishads', [18])]
TOPICS = [('dharma', 'Dharma'), ('karma', 'Karma'), ('devotion', 'Devotion'), ('knowledge', 'Knowledge'),
          ('soul', 'Self'), ('peace', 'Peace'), ('detachment', 'Detachment'), ('faith', 'Faith'),
          ('service', 'Service'), ('courage', 'Courage')]
TRANSLATIONS = [
    ('one', 'Sample translation one', 'S1', 'The first translation', 'app'),
    ('two', 'Sample translation two', 'S2', 'The second translation', 'app'),
    ('three', 'Sample translation three', 'S3', 'One to download', 'download'),
]
START = {'one': 'Sample verse', 'two': 'Second sample verse', 'three': 'Third sample verse'}
CARDS = 300


def text(start, ref, i):
    """Short and long ones, in lines, as speech and in the middle of a sentence."""
    return [
        f'{start} for {ref}.',
        f'{start} for {ref}.\nThe real words will stand here.',
        f'“{start} for {ref}, set as speech.\nThe real words will stand here.”',
        f'{start} for {ref}, of the usual length.\nThe real words will stand here,\nin as many lines as they need.',
        f'{start} for {ref}, which runs on into the next one,',
        f'{start} for {ref}, as long as the longest ones.\nThese words only fill the page,\n'
        'so that the size of the letters can be judged\nbefore the real text is ready. None of it is scripture.',
    ][i % 6]


def explanation(ref, topic, i):
    more = [
        'It can say who is speaking, what has just happened and why the verse matters today.',
        'It can explain a word that a new reader would not know, and give an example from daily life.',
        'It can say what the verse asks of us, and end with one thought to carry through the day.',
    ][i % 3]
    return (f'This is a sample explanation for {ref}, under the topic {topic}. The real one will stand here, in plain '
            f'English. {more} About sixty to a hundred words fill this space well on every iPhone. Longer texts are '
            'set a little smaller, and with very large letters the page scrolls. Please replace this before the app '
            'goes to the App Store.')


def write(name, head, rows):
    with open(f'{root}/content/{name}.csv', 'w', encoding='utf-8-sig', newline='') as f:
        csv.writer(f).writerows([head, *rows])


places = [(b[0], c, v, f'{b[2]} {c}:{v}') for b in BOOKS for c, n in enumerate(b[4], 1) for v in range(1, n + 1)]
cards = {i * len(places) // CARDS: i for i in range(CARDS)}
rows = []
for i, (book, chapter, verse, ref) in enumerate(places):
    topic, note = '', ''
    if i in cards:
        topic, name = TOPICS[cards[i] % len(TOPICS)]
        note = explanation(ref, name, cards[i])
    rows.append([book, chapter, verse, topic, note, *(text(START[t[0]], ref, i) for t in TRANSLATIONS)])
write('verses', ['book', 'chapter', 'verse', 'topic', 'explanation', *(t[0] for t in TRANSLATIONS)], rows)
write('books', ['id', 'name', 'short name', 'group'], [b[:4] for b in BOOKS])
write('chapters', ['book', 'chapter', 'title'],
      [(b[0], c, f'Sample title of chapter {c}') for b in BOOKS for c in range(1, len(b[4]) + 1)])
write('topics', ['id', 'name'], TOPICS)
write('translations', ['id', 'name', 'abbreviation', 'description', 'where'], TRANSLATIONS)
write('credits', ['key', 'text'], [
    ('explanation_credit', 'Sample explanation'),
    ('translation_sources', 'Sample text: the names of the translators and the sources will stand here.'),
    ('explanation_sources', 'Sample text: who wrote the explanations, and what they are based on, will stand here.'),
])
print(len(rows), 'verses,', len(cards), 'cards')
