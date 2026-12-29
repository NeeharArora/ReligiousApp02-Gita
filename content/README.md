# The text of the app

Everything that people read comes from the spreadsheets in this folder. Open them in Excel, Numbers or Google Sheets, and save them as "CSV UTF-8". Keep the first row and the file names.

The verses are Annie Besant's translation of 1922. The explanations are our own, written with the help of AI, and **no person has reviewed them yet**.

## verses.csv

One row for each verse, in order, with no verse missing inside a chapter.

| Column | What to write |
| --- | --- |
| `book`, `chapter`, `verse` | The place, such as `BG`, `2`, `47` |
| `topic` | Only for a picked verse: an id from `topics.csv` |
| `explanation` | Only for a picked verse: what it means. 40 to 100 words look best. |
| `speaker` | Who begins to speak in this verse |
| `widget` | Marks a verse that makes sense alone, for widgets that use the whole Gita |
| `besant` | The verse |

A line break inside a cell starts a new line in the chapter.

## passages.csv

An explanation for each group of verses, so that every verse has one. The groups must cover each chapter without a gap.

## The other files

- `books.csv`: the book, and the short name for references such as "Gita 2:47".
- `chapters.csv`: the title of each chapter, and an unnumbered opening line. Only chapter 13 has one.
- `topics.csv`: the topics, in the order of the tabs.
- `translations.csv`: the names of the translations. The id is the name of the column in `verses.csv`. With one translation, the app shows no choice.
- `credits.csv`: the line below each explanation, and the texts of the page Sources.

An id is written in simple letters without spaces. Do not change one after the app is in the App Store, because phones and widgets remember it.

## Then

Run `python3 tool/build_assets.py`. It checks everything first, says what is wrong and where, and then updates the app and the widget. Upload to the App Store is refused while any text still calls itself a sample.
