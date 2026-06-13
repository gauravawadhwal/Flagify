# Flagify 🌍

A simple, crisp iOS app for learning the flags of the world. You're shown a flag and
four country names — pick the right one. After answering, tap any country name to see
where it is on a map.

Built with **SwiftUI** and **MapKit**. The large quiz flag uses official flag images
from Wikimedia Commons (bundled in the app, so it works fully offline); the answer
buttons show flag emoji once you've guessed.

## Project layout

```
Flagify/
├── project.yml              # XcodeGen spec — the source of truth for the Xcode project
├── Flagify/
│   ├── FlagifyApp.swift      # App entry point
│   ├── Models/Country.swift  # Country data (name, flag emoji, coordinates)
│   ├── Game/QuizGame.swift    # Quiz logic & scoring
│   ├── Views/QuizView.swift       # Main game screen
│   ├── Views/CountryMapView.swift # Map sheet
│   └── Assets.xcassets/       # App icon + accent color
└── Flagify.xcodeproj/        # Generated — open this in Xcode
```

## Prerequisites

1. **Xcode** (free, from the Mac App Store). Required to build and run.
2. **XcodeGen** (already installed via Homebrew). Used to regenerate the Xcode project
   from `project.yml`. If you ever need it again: `brew install xcodegen`.

## Opening the project

The `.xcodeproj` is *generated* and not committed to git. To create it:

```bash
cd Flagify
xcodegen generate
open Flagify.xcodeproj
```

(If `Flagify.xcodeproj` already exists, just `open Flagify.xcodeproj`.)

## Running on the iOS Simulator

1. In Xcode's toolbar, pick a simulator (e.g. "iPhone 16") from the device dropdown.
2. Press the ▶︎ Run button (or ⌘R).

## Running on your own iPhone

You don't need a paid Apple Developer account — a free Apple ID works.

1. **Sign in:** Xcode → Settings → Accounts → "+" → Apple ID. Sign in.
2. **Set your team:** Select the **Flagify** project in the left sidebar → the
   **Flagify** target → **Signing & Capabilities** tab → set **Team** to your
   personal team ("Your Name (Personal Team)"). Leave "Automatically manage signing"
   checked.
   - If you see a bundle-ID conflict, change `PRODUCT_BUNDLE_IDENTIFIER` in
     `project.yml` to something unique (e.g. `com.yourname.Flagify`), then rerun
     `xcodegen generate`.
3. **Connect your iPhone** with a cable. Unlock it and tap **Trust** if prompted.
4. **Pick your iPhone** in Xcode's device dropdown (top toolbar).
5. **Run** (⌘R). The first build installs the app on your phone.
6. **Trust the developer cert** on the phone: Settings → General → VPN & Device
   Management → tap your Apple ID → **Trust**. Then launch the app from your home screen.

### Note on free signing
Apps signed with a free Apple ID expire after **7 days** — just re-run from Xcode to
refresh. A paid Apple Developer account ($99/yr) removes this limit.

## Adding more countries

Add entries to the `Country.all` array in `Flagify/Models/Country.swift`. Each needs a
name, flag emoji, ISO alpha-2 `code`, and approximate latitude/longitude. Then drop the
matching flag image into the asset catalog — the quickest way is:

```bash
cd Flagify/Flagify/Assets.xcassets/Flags
code=xx   # the new ISO alpha-2 code
mkdir -p "$code.imageset"
curl -fsSL "https://flagcdn.com/w1280/$code.png" -o "$code.imageset/$code.png"
printf '{\n  "images":[{"filename":"%s.png","idiom":"universal"}],\n  "info":{"author":"xcode","version":1}\n}\n' "$code" > "$code.imageset/Contents.json"
```
