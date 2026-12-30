# Landmarks

`Flagify/Models/Landmark.swift` lists the seas, rivers, lakes, mountains and deserts that Atlas
mode shows under **Landmarks**, each with one line about it. Their shapes come from
[Natural Earth](https://www.naturalearthdata.com) 5.1.2 (public domain) through
`scripts/build_landmarks.py`, which writes `Landmarks.json`. Run it again after changing the
list or the maps. It reports ids that are only in one of the two places.

## Which ones

Only the best known: 17 to 35 on a continent. Easy asks for those marked `isFamous`.

A landmark is on every continent where it matters, so the Mediterranean is on the maps of
Europe and Africa, and the Caucasus on those of Europe and Asia. `MAPS` in the script has the
lists.

## Where they end

- **Seas** follow Natural Earth's lines. Smaller waters without a name of their own on a map
  light up with the ocean they open onto. The Mediterranean includes the Adriatic and the
  Aegean; each of those is never offered as a wrong answer for the other.
- **Mountains and deserts** don't end at a line, so their edges are soft and only roughly right.
- **Rivers:** the Nile is drawn from Lake Victoria (the White Nile), the Congo includes the
  Lualaba, and the Brahmaputra starts in Tibet.
- Natural Earth gives the Paraguay and the lower Paraná one number, and files part of the Snake
  as the Columbia. The script puts both right.

## The edge of the map

The countries' maps end where the last country does, which cuts through the Urals and the
Caucasus. The landmarks have a frame of their own (`widen` in the script) that shows each of them
whole and clear of the edge. Oceans don't count, and a sea widens it by `SEA_REACH` at most.
Zoomed in, the map can also go a little over that frame (`give` in `LandmarkMap.bounds`), so that
something near the edge comes closer to the middle. `BEYOND` in `build_map_shapes.py` keeps enough
land around the maps for that.

## Country names

On the map to look around on, the landmarks have their names from the start. Those of the
countries, small and grey, come in as soon as the map is zoomed in, where there is room.

In the game, a few countries around the lit-up landmark can be named. That is on by default in
Easy, and the Countries button on the map switches it for Easy or for the other two levels.
`CountryHints` in the app picks them:

- **Which:** up to five that the landmark crosses or borders, the large and well-known ones
  first. If there is room for fewer than three, the closest of their neighbours fill in.
- **Not the answer:** a country whose name contains it is left out, such as Brazil for the
  Brazilian Highlands and Nigeria for the Niger.
- **Where:** on the country itself, or in the sea beside an island, and never on the landmark,
  on another name, under a button or over the edge. A country without room has to wait.
- **Zooming in** or moving the map names every other country with room for its name in view,
  but still not one that gives the answer away.

## Names while zooming

A name has one place on the whole map, chosen so that no two ever touch. Zoomed in, that
place is often off screen, or still has no room. So whenever the map has moved, each country
or landmark in view without its name gets a place in the part that is on screen, in smaller
letters if it needs them (`VisibleNames`). A name stays put for as long as it fits, and never goes where a
neighbour would seem to be the one that is named.

## Names that people disagree about

The game teaches one and accepts the others when typed. The card says so.

| Taught | Also counts | Why |
| --- | --- | --- |
| Persian Gulf | Arabian Gulf | Arab countries use the second name |
| Sea of Japan | East Sea | Korea uses the second name |
| Gulf of Mexico | Gulf of America | The US government has used the second name since January 2025 |
| Dnieper | Dnipro | The Ukrainian name |
| Lake Eyre | Kati Thanda | The official name is Kati Thanda–Lake Eyre |
| English Channel | La Manche | The French name |

- **South China Sea:** several countries claim parts of it, and some have their own names for it.
- **Denali:** the US government went back to Mount McKinley in 2025, so the line about the Alaska
  Range gives both.
- **The Caspian Sea, the Aral Sea and the Dead Sea** count as lakes.
