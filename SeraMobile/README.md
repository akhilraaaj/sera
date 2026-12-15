# Sera for iPhone

One dot per day for the year or a goal, as an app with Home Screen and Lock Screen widgets. iOS 17 or later.

<img src="app-preview.png" width="420" alt="The app showing the year and a sample goal"> <img src="preview.png" width="326" alt="Every widget size and style">

Previews are drawn on a Mac with sample goals, so controls look slightly different on iPhone.

## Run

You need a Mac with Xcode, and an iPhone with Developer Mode on.

1. Open `SeraMobile.xcodeproj` and connect your iPhone.
2. Under Signing & Capabilities, choose your own team for both `SeraMobile` and `SeraWidget`.
3. Unless you own the originals, use your own identifiers:
   - Bundle identifiers: `com.akhilraaaj.sera` and `com.akhilraaaj.sera.widget`. The widget's must start with the app's.
   - App Group: `group.com.akhilraaaj.sera`, in `Shared/GoalStorage.swift` and both files in `Config/`. All three must match, or the widget won't see your goals.
4. Pick your iPhone and press Run. If iOS blocks the app, trust your profile under Settings > General > VPN & Device Management.

With a free Apple account the app stops opening after 7 days. Run it again to renew it.

## Widgets

- Add one: long-press the Home Screen, then Edit > Add Widget > Sera.
- Choose the year or a goal: long-press the widget, then Edit Widget.
- Pick a style in the app to restyle every Home Screen widget, or give one widget its own under Edit Widget.

## Layout

- `App/`: shows the timelines; adds, edits and deletes goals
- `Widget/`: the widget, its refresh schedule and its settings
- `Shared/`: date maths, storage and drawing, used by both

Goals stay on the phone and don't sync with the Mac app.
