# Daily Gita 4u

A Flutter app for iPhone, made like Daily Bible 4u: full-screen verses with an explanation to swipe
through, the full chapters they come from, Home Screen and Lock Screen widgets, and wallpapers.

The text is the whole Bhagavad Gita in Annie Besant's translation of 1922. The explanations are our own,
written with the help of AI. `content/README.md` says how to change them.

Everything is free. The only purchase is an optional tip, `gita_coffee`, which unlocks nothing
(`lib/src/services/coffee.dart`).

- `content/` holds all text, as spreadsheets. Run `tool/build_assets.py` after changing them.
- `lib/` is the app. `ios/VerseWidget/` is the widget, written in Swift.
- `tool/make_icon.py` draws the app icon.

## Build

`flutter test` runs anywhere. GitHub Actions builds the iPhone app on a Mac when the
"iPhone app" workflow is started by hand, and keeps the unsigned `.ipa` with that run.

| Setting (`--dart-define`) | Meaning |
| --- | --- |
| `SIMULATED_SHOP=true` | Pretend purchases for testing. Never use it for an App Store build. |
| `TEXT_HOST=https://…` | Folder that holds the downloadable translations. Empty turns downloads off. |

## Before the first upload

1. In the Apple account, make the app `com.dailygita4u.app`, its widget `com.dailygita4u.app.VerseWidget`, the App Group `group.com.dailygita4u.app` for both, and the consumable purchase `gita_coffee`.
2. Add the secrets `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` to this repository.
3. Start "Send to App Store Connect". That is enough for TestFlight.

## Before the App Store

1. The explanations are written with AI. Neehar approved launching with them on December 30, 2026.
2. The verse text may be used freely: the translation is from 1922, its author died in 1933, and Wikisource states that its typing adds no copyright (https://en.wikisource.org/wiki/Wikisource:Reusing_Wikisource_content, read on December 29, 2026).
3. The contact address and website are in `lib/src/contact.dart`. `tool/build_site.py` makes the pages, which are in the repository `neehararora.github.io`.
4. Start "Fill in the App Store page". It sends the texts in `docs/app-store-texts.md` and the pictures in `docs/store` to Apple, but never sends the app to review.

The app's code and design may be read here, but no license to reuse them is given.
