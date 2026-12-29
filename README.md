# Daily Gita 4u

A Flutter app for iPhone, made like Daily Bible 4u: full-screen verses with an explanation to swipe
through, the full chapters they come from, Home Screen and Lock Screen widgets, and wallpapers.

**The verses and explanations are sample text.** `content/README.md` says how to replace them.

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

1. Replace the sample text.
2. Fill in the contact address and website in `lib/src/contact.dart`. The app hides "Help and contact" until then. `tool/build_site.py` makes the pages.
3. In the Apple account, make the app `com.dailygita4u.app`, its widget `com.dailygita4u.app.VerseWidget`, the App Group `group.com.dailygita4u.app` for both, and the consumable purchase `gita_coffee`.
4. Add the secrets `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` to this repository.
5. Start "Send to App Store Connect". The App Store texts are in `docs/app-store-texts.md`.

The app's code and design may be read here, but no license to reuse them is given.
