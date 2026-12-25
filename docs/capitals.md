# Capitals

`Flagify/Models/Capital.swift` has the capital of all 197 countries and the main town of 44
territories. The names and locations started from Natural Earth's
[populated places](https://www.naturalearthdata.com/?p=1544) 5.1.2, which is
[in the public domain](https://www.naturalearthdata.com/about/). The names were compared
with a second list, [mledoze/countries](https://github.com/mledoze/countries), and every
difference was looked up. Last checked in December 2026.

`scripts/build_capital_dots.py` turns the locations into `CapitalDots.json`. Run it whenever
the maps or the list change. It reports any capital that doesn't land on its own country.

## Where Natural Earth is out of date

| Country | It says | Used here | Source |
| --- | --- | --- | --- |
| Burundi | Bujumbura | Gitega, since January 2019 | [Wikipedia](https://en.wikipedia.org/wiki/Gitega) |
| Equatorial Guinea | Malabo | Ciudad de la Paz, by a decree of January 2026 that gives the state a year to move | [Infobae](https://www.infobae.com/america/agencias/2026/01/03/obiang-designa-la-ciudad-de-la-paz-como-nueva-capital-de-guinea-ecuatorial/) |
| Kazakhstan | Nur-Sultan | Astana, since September 2022 | [RFE/RL](https://www.rferl.org/a/kazakh-president-decree-renaming-capital-force/32041094.html) |
| Palau | Melekeok | Ngerulmud, which is in Melekeok State | [Wikipedia](https://en.wikipedia.org/wiki/Ngerulmud) |

Indonesia stays with Jakarta. Its Constitutional Court ruled in May 2026 that Nusantara only
becomes the capital by [a decree that hasn't come yet](https://www.thejakartapost.com/indonesia/2026/05/15/court-ruling-raises-further-questions-over-nusantaras-future).

## More than one capital

One is taught. The others count when typed, and are never offered as a wrong choice. Unless
noted, the source is Wikipedia's
[list of countries with multiple capitals](https://en.wikipedia.org/wiki/List_of_countries_with_multiple_capitals).

| Country | Taught | Also counts |
| --- | --- | --- |
| Benin | Porto-Novo | Cotonou |
| Bolivia | Sucre | La Paz |
| Burundi | Gitega | Bujumbura |
| Equatorial Guinea | Ciudad de la Paz | Malabo |
| Eswatini | Mbabane | Lobamba |
| Ivory Coast | Yamoussoukro | Abidjan |
| Malaysia | Kuala Lumpur | Putrajaya |
| Netherlands | Amsterdam | The Hague |
| South Africa | Pretoria | Cape Town, Bloemfontein |
| Sri Lanka | Sri Jayawardenepura Kotte | Colombo |
| Tanzania | Dodoma ([by law since 2018](https://tanzlii.org/en/akn/tz/act/2018/5/eng@2018-09-25)) | Dar es Salaam |
| Yemen | Sanaa | Aden |

## Shown in Explore, but not asked

- **Singapore, Monaco and Vatican City** are cities themselves.
- **Nauru** has [no official capital](https://en.wikipedia.org/wiki/Yaren). Explore shows
  Yaren, where the government sits.
- **Israel and Palestine** both claim Jerusalem, or part of it
  ([background](https://en.wikipedia.org/wiki/Status_of_Jerusalem)). Explore shows Jerusalem
  for Israel and East Jerusalem for Palestine, each with a note.
- **Territories.** Hong Kong, Macao, Gibraltar and Tokelau have no main town to tell apart,
  and Western Sahara is disputed, so those five show none. Montserrat shows
  [Brades](https://en.wikipedia.org/wiki/Brades), because Plymouth was buried by a volcano.

## Wrong choices

`bigCity` is a city that is easily taken for the capital, such as Sydney or Istanbul. It is
picked by hand, because lists of the largest cities disagree. In Normal it is always one of
the four choices.
