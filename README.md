<p align="center">
  <img src="docs/icon.png" width="112" alt="Relate icon">
</p>

<h1 align="center">Relate</h1>

<p align="center">
  A private place on your iPhone for the things you want to remember about the people you care about.<br>
  <a href="https://apps.apple.com/it/app/relate/id6809106237">Download on the App Store</a>
</p>

---

## Why I made it

Personal CRMs already exist: Dex, Monica, Clay and a few others. I tried them, and the problem is always the same. They want you to log every call, every coffee, every message, and after two weeks you stop doing it. At that point the app is just one more inbox that makes you feel guilty.

I wanted the opposite. An app for relationships shouldn't turn them into admin work, so Relate only keeps what you'd actually want to remember: a reminder to ask your friend how the exam went, your mother's birthday, the book you promised to bring someone. No account, no server, no subscription.

## What it does

- Uses the contacts already on your iPhone, so there's nothing to import
- Reminders tied to a person, with local notifications
- Important dates per contact: birthdays from Contacts plus your own anniversaries, monthly or yearly
- An "emotional tank" badge on every avatar. You set it by hand with a red to green slider, and it tells you at a glance who you've been neglecting
- A Home with your favorites, the next reminders and the closest dates, that adapts when the text size is very large
- Italian and English

## How it's built

- SwiftUI on iOS 26, iPhone only, about 8,800 lines of Swift and no third-party packages
- `ContactRepository` wraps the Contacts framework, and `RelationshipStore` is the single source of truth for everything the UI shows
- Relate's own data (reminders, dates, notes, favorites) is encoded as JSON and stays on the device
- Notifications are scheduled locally with `UNUserNotificationCenter`, there's no backend at all
- Translations live in a String Catalog (`Localizable.xcstrings`)
- `Scripts/check-emotional-tank.sh` checks that the emotional tank values survive encoding and older saved data, using isolated preferences instead of the app's real data

## Run it

Open `Relate.xcodeproj` with Xcode 26, choose your development team and run it on a simulator or on your iPhone.

## Status

Version 1.0 was approved by Apple in September 2026. It works, and there are still a few bugs I know about.

## License

The code is here to be read. All rights reserved: please don't publish copies of the app.
