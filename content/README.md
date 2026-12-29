# The text of the app

Everything that people read comes from the spreadsheets in this folder. They hold sample text now. Open them in Excel, Numbers or Google Sheets, and save them as "CSV UTF-8". Keep the first row and the file names.

## verses.csv

One row for each verse, in order, with no verse missing inside a chapter.

| Column | What to write |
| --- | --- |
| `book`, `chapter`, `verse` | The place, such as `BG`, `2`, `47` |
| `one` | The verse in the first translation. Every verse needs this. |
| `two` | The verse in the second translation. May be empty. |
| `three` | One to download later. Hidden in the app until downloads have a home. May be empty. |
| `topic` | Only for a verse that gets a page of its own, to swipe to: an id from `topics.csv` |
| `explanation` | What the verse means. Needed when there is a topic. 60 to 100 words look best. |

A line break inside a cell starts a new line in the chapter.

The sample has 300 pages, 30 for each of the 10 topics, like the Bible app. More or fewer also work, except for a multiple of 37.

## The other files

- `books.csv`: the books, the short name for references such as "Gita 2:47", and the group they are listed under.
- `chapters.csv`: the title of each chapter. May be empty.
- `topics.csv`: the topics, in the order of the tabs.
- `translations.csv`: the names of the translations. `app` means inside the app, `download` means to download. The id is the name of the column in `verses.csv`.
- `credits.csv`: the line below each explanation, and the texts of the page Sources.

An id is written in simple letters without spaces. Do not change one after the app is in the App Store, because phones and widgets remember it.

## Then

Run `python3 tool/build_assets.py`. It checks everything first, says what is wrong and where, and then updates the app and the widget. Upload to the App Store is refused while any text still calls itself a sample.
