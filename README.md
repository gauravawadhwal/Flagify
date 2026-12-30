# Flagify 🌍

A crisp little iOS app for learning the flags of the world. Three ways to play:

- **Flags** — you're shown a flag and four country names; tap the right one. After
  answering, tap any country name to see where it is on a map. Tap a flag to open it
  full screen and zoom in.
- **Voice** — a hands-free quickfire round. A flag appears, you *say* the country out
  loud, and on-device speech recognition checks your answer and jumps to the next one.
  Stuck? **Hint** shows the continent, then the first letter.
- **Atlas** — pick a continent and look around: tap a country to see its name and flag. Then
  play, and name each one as it lights up until the whole map is filled in. Territories such
  as French Guiana and Greenland are in here too, with their owner in brackets. Switch from
  **Countries** to **Capitals** to look around and play with the capitals instead, or to
  **Landmarks** for the great rivers, mountains, deserts, seas and oceans.

Each mode is a tab. The button at the top right sets the difficulty (**Easy / Normal /
Hard**) for all of them. The app covers all **197 sovereign countries**, and Atlas adds
**49 territories**. The flag images are bundled in, so it works fully offline.

Built with **SwiftUI**, **MapKit**, and Apple's **Speech** framework.

## Features

- 🎴 Multiple-choice flag quiz with a tap-to-map reveal
- 🔍 Full-screen flags you can pinch or double-tap to zoom, for the question and, once
  you've answered, for every option
- 🎙️ Hands-free voice quiz — guesses recognized **on-device** and matched phonetically,
  so "Chilly" still counts for Chile and "America" counts for the United States
- 🎚️ Easy / Normal / Hard difficulty, shared across every mode (Hard leans toward
  obscure flags, and asks you to type the names on the map)
- 📖 An atlas of every continent: countries are named wherever there is room, on the part of
  them you can see, and you can hide the names to test yourself
- 🧭 Continent map game: green for right first time, yellow for right after a miss, and
  missed ones come back until the map is full. The map moves to each place by
  itself, and you can pinch, drag or double-tap to look around. The smallest places
  also get a zoomed-in circle
- ⭐ Every capital on the map, a way to test yourself on them, and a game that asks for the
  capital of each country. In Normal, a city like Sydney or Istanbul is among the choices; in
  Hard you type it
- 🏔️ 149 landmarks: tap a river, lake, sea, mountain range or desert to see what it is, or
  name each one as it lights up. A few countries around it can be named as a help
- 🗺️ Map view of any country via MapKit
- 📦 Real flag images from Wikimedia Commons, bundled for offline use
- ✅ Unit-tested core logic (matcher, difficulty pools, map game, country data)

## Tech & tooling

- **SwiftUI** (`@Observable` state), **MapKit**, **Speech** + **AVAudioEngine**
- iOS 17+ deployment target
- **XcodeGen** — the Xcode project is generated from `project.yml`, which is the source
  of truth. The `.xcodeproj` itself is *not* committed.

## Project layout

```
Flagify/
├── project.yml                  # XcodeGen spec — source of truth for the Xcode project
├── Flagify/
│   ├── FlagifyApp.swift          # App entry point
│   ├── Models/
│   │   ├── Country.swift          # 197 countries: name, flag emoji, ISO code, coordinates
│   │   ├── Territory.swift        # 49 territories for Atlas mode, with their owners
│   │   ├── Capital.swift          # Capitals and territories' main towns, with coordinates
│   │   ├── CapitalDot.swift       # Loads where they go on the maps
│   │   ├── ContinentMap.swift     # Loads each continent's outlines
│   │   ├── Landmark.swift         # Seas, rivers, lakes, mountains and deserts, with a line on each
│   │   └── LandmarkMap.swift      # Loads their shapes, and finds the one under a finger
│   ├── Game/
│   │   ├── Difficulty.swift       # Easy/Normal/Hard pools + Hard-mode weighting
│   │   ├── QuizGame.swift         # Tap-quiz state & scoring
│   │   ├── AudioQuizModel.swift   # Voice-quiz state machine
│   │   ├── MapExploreModel.swift  # The open continent and country in the atlas
│   │   ├── MapQuizModel.swift     # Map-quiz rounds, marks & options
│   │   ├── MapSubject.swift       # Countries, capitals or landmarks
│   │   ├── CapitalQuestion.swift  # Which capitals are asked, the choices & typed answers
│   │   ├── LandmarkQuizModel.swift # Landmark rounds, like MapQuizModel
│   │   ├── LandmarkQuestion.swift # Which landmarks are asked, the choices & typed answers
│   │   └── GuessMatcher.swift     # Matching of spoken and typed guesses
│   ├── Speech/SpeechRecognizer.swift  # Speech framework wrapper (protocol-based)
│   ├── Views/                     # ContentView, QuizView, AudioQuizView, CountryMapView,
│   │                              # MapQuizView, MapExploreView, ContinentMapView, MapCamera,
│   │                              # MapLabel, MapRoundParts, CapitalMarks, LandmarkLayer,
│   │                              # LandmarkQuizView, CountryHints, FlagDetailView, GameHeader,
│   │                              # GameStyles
│   ├── Resources/                 # MapShapes.json, CapitalDots.json and Landmarks.json —
│   │                              # generated, don't edit by hand
│   ├── PrivacyInfo.xcprivacy      # What the app tells Apple about saved data
│   └── Assets.xcassets/           # Flag images, app icon, accent color
├── FlagifyTests/                 # XCTest unit tests
├── scripts/build_map_shapes.py   # Builds MapShapes.json from Natural Earth data
├── scripts/build_capital_dots.py # Builds CapitalDots.json; run it after the one above
├── scripts/build_landmarks.py    # Builds Landmarks.json; run it after the first one too
└── Flagify.xcodeproj/            # Generated by XcodeGen — not committed
```

## Getting started

### Prerequisites

1. **Xcode** (free, from the Mac App Store).
2. **XcodeGen** — `brew install xcodegen`.

### Open the project

The `.xcodeproj` is generated, so create it first:

```bash
xcodegen generate
open Flagify.xcodeproj
```

> Re-run `xcodegen generate` whenever you **add or remove** a Swift file. Editing
> existing files or adding image assets doesn't require it.

### Run on the iOS Simulator

1. In Xcode's toolbar, pick a simulator (e.g. "iPhone 17") from the device dropdown.
2. Press ▶︎ Run (⌘R).

### Run on your own iPhone (free Apple ID)

You don't need a paid Apple Developer account.

1. **Sign in:** Xcode → Settings → Accounts → "+" → Apple ID.
2. **Set your team:** select the **Flagify** project → the **Flagify** target →
   **Signing & Capabilities** → set **Team** to your personal team. Leave
   "Automatically manage signing" checked.
   - If you hit a bundle-ID conflict, change `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml`
     to something unique (e.g. `com.yourname.Flagify`) and re-run `xcodegen generate`.
3. **Connect your iPhone** with a cable; unlock it and tap **Trust** if prompted.
4. **Pick your iPhone** in Xcode's device dropdown.
5. **Run** (⌘R) — the first build installs the app.
6. **Trust the developer cert:** on the phone, Settings → General → VPN & Device
   Management → tap your Apple ID → **Trust**. Then launch from the home screen.

> **Free-signing note:** apps signed with a free Apple ID expire after **7 days** —
> just re-run from Xcode to refresh. A paid account ($99/yr) removes this limit.

## Running the tests

In Xcode press **⌘U**, or from the command line:

```bash
xcodebuild test -project Flagify.xcodeproj -scheme Flagify \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

The suite covers the guess matcher (aliases, phonetic near-misses, negatives), the
difficulty pools and weights, the map game and its outlines, and country-data integrity
(unique codes, valid coordinates, well-formed difficulty sets).

## Adding more countries

Add an entry to `Country.all` in `Flagify/Models/Country.swift` (name, flag emoji, ISO
alpha-2 `code`, latitude/longitude), then drop in the matching flag image:

```bash
cd Flagify/Assets.xcassets/Flags
code=xx   # the new ISO alpha-2 code
mkdir -p "$code.imageset"
curl -fsSL "https://flagcdn.com/w1280/$code.png" -o "$code.imageset/$code.png"
printf '{\n  "images":[{"filename":"%s.png","idiom":"universal"}],\n  "info":{"author":"xcode","version":1}\n}\n' "$code" > "$code.imageset/Contents.json"
```

The map game needs an outline too, so rebuild those with the new entry in place (see
below).

## Territories

Atlas mode also has places that aren't countries of their own. They are in
`Flagify/Models/Territory.swift`, written like "French Guiana (France)", and Flags and
Voice leave them out.

- **Which ones:** those with an ISO 3166 code of their own where people live permanently.
  Codes that cover islands far apart are split up, so Ascension and Saba each have their own
  entry. Svalbard stays part of Norway, because it is far off the map of Europe.
- **Status:** each has a line on how it is governed, shown when you tap it or answer it.
- **Flags:** a territory without an official flag of its own shows its owner's, which is most
  of the French ones. Martinique has had its own since 2023.
- **Western Sahara** is marked "disputed" instead of having an owner, and shows no flag. Its
  whole area is drawn, including the larger part that Morocco controls.

## Capitals

`Flagify/Models/Capital.swift` lists them. Where a country has several, the game teaches one
and accepts the others when typed. [docs/capitals.md](docs/capitals.md) has the choices and
their sources, and says which countries the game leaves out.

## Landmarks

`Flagify/Models/Landmark.swift` lists them. [docs/landmarks.md](docs/landmarks.md) says how they
were chosen, where the shapes come from, and which names people disagree about.

## Map outlines

`scripts/build_map_shapes.py` turns Natural Earth's 1:10m outlines into
`Flagify/Resources/MapShapes.json`. You only need it to change the maps; the commands are
at the top of the script. It makes these choices, which are easy to change there:

- **Continents** follow Natural Earth, which matches the UN's regions: Russia is in
  Europe; Turkey, Cyprus and the Caucasus are in Asia; Egypt is in Africa. Central America
  and the Caribbean are in North America. Christmas Island and the Cocos Islands are the
  exception: they are in Asia, because they lie off Indonesia.
- **Borders** are Natural Earth's, which show who controls the land today, with these
  exceptions: Crimea is drawn as Ukraine, Somaliland as Somalia, Northern Cyprus as Cyprus,
  and the part of Western Sahara that Morocco controls as Western Sahara.
- **Land that isn't in the game**, such as South Georgia and the British bases on Cyprus, is
  drawn in grey.
- **Projection:** each continent has its own equal-area map, so countries keep their true
  relative sizes.

## Credits

- Flag images from [flagcdn.com](https://flagcdn.com) (Wikimedia Commons). Those of the
  territories come from Wikimedia Commons too, by way of
  [country-flags](https://github.com/hampusborgos/country-flags),
  [region-flags](https://github.com/fonttools/region-flags) and
  [iso3166-flags](https://github.com/amckenna41/iso3166-flags).
- Country outlines and landmarks made with [Natural Earth](https://www.naturalearthdata.com) (public
  domain).
- Country names and coordinates derived from Google's public
  [canonical countries dataset](https://github.com/google/dspl).
