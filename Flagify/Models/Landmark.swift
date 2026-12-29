import Foundation

/// A sea, river, lake, mountain range or desert in Atlas mode.
///
/// Where each one is drawn comes from `scripts/build_landmarks.py`, which uses the same ids.
/// docs/landmarks.md has the choices behind the list and the names.
struct Landmark: Identifiable, Hashable {
    enum Kind: String, CaseIterable {
        case ocean, sea, river, lake, mountains, desert
    }

    let id: String
    let name: String
    let kind: Kind
    /// One line about it, for the card and after an answer.
    let fact: String
    /// Other names that count when typed.
    var aliases: [String] = []
    /// Whether Easy asks for it.
    var isFamous = false
    /// A larger landmark that it's part of, which would be an unfair wrong choice.
    var partOf: String?

    static func == (a: Landmark, b: Landmark) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

extension Landmark.Kind {
    var isWater: Bool {
        switch self {
        case .ocean, .sea, .river, .lake: true
        case .mountains, .desert: false
        }
    }

    /// Whether it is drawn under the land.
    var isSea: Bool { self == .ocean || self == .sea }

    var question: String {
        switch self {
        case .ocean: "Which ocean is lit up?"
        case .sea: "Which sea or gulf is lit up?"
        case .river: "Which river is lit up?"
        case .lake: "Which lake is lit up?"
        case .mountains: "Which mountains are lit up?"
        case .desert: "Which desert is lit up?"
        }
    }

    var title: String {
        switch self {
        case .ocean: "Ocean"
        case .sea: "Sea"
        case .river: "River"
        case .lake: "Lake"
        case .mountains: "Mountains"
        case .desert: "Desert"
        }
    }

    /// An SF Symbol.
    var icon: String {
        switch self {
        case .ocean, .sea: "water.waves"
        case .river: "point.topleft.down.to.point.bottomright.curvepath"
        case .lake: "drop.fill"
        case .mountains: "mountain.2.fill"
        case .desert: "sun.max.fill"
        }
    }
}

extension Landmark {
    /// "the Alps", but "Lake Chad" and "Hudson Bay".
    var nameInSentence: String {
        name.hasPrefix("Lake ") || name.hasSuffix(" Bay") ? name : "the \(name)"
    }

    /// What it is, for the card: the kind, or the exact word for a sea that is really a gulf.
    var typeName: String {
        guard kind == .sea else { return kind.title }
        if name.contains("Plata") { return "River mouth" }
        let words = ["Gulf", "Bay", "Channel"].filter { name.contains($0) }
        return words.first ?? (name.contains("Bight") ? "Bay" : kind.title)
    }

    static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static let all: [Landmark] = [
        // MARK: Oceans
        Landmark(id: "atlantic-ocean", name: "Atlantic Ocean", kind: .ocean,
                 fact: "The second-largest ocean, with the Americas on its western side", isFamous: true),
        Landmark(id: "pacific-ocean", name: "Pacific Ocean", kind: .ocean,
                 fact: "The largest and deepest ocean, larger than all the land on Earth", isFamous: true),
        Landmark(id: "indian-ocean", name: "Indian Ocean", kind: .ocean,
                 fact: "The third-largest ocean, and the warmest", isFamous: true),
        Landmark(id: "arctic-ocean", name: "Arctic Ocean", kind: .ocean,
                 fact: "The smallest and shallowest ocean, around the North Pole", isFamous: true),

        // MARK: Seas, gulfs and bays
        Landmark(id: "mediterranean-sea", name: "Mediterranean Sea", kind: .sea,
                 fact: "Joined to the Atlantic by the narrow Strait of Gibraltar", isFamous: true),
        Landmark(id: "adriatic-sea", name: "Adriatic Sea", kind: .sea,
                 fact: "The arm of the Mediterranean between Italy and the Balkans", partOf: "mediterranean-sea"),
        Landmark(id: "aegean-sea", name: "Aegean Sea", kind: .sea,
                 fact: "Full of islands, between Greece and Turkey", partOf: "mediterranean-sea"),
        Landmark(id: "north-sea", name: "North Sea", kind: .sea,
                 fact: "Between Great Britain, Norway and the Netherlands", isFamous: true),
        Landmark(id: "norwegian-sea", name: "Norwegian Sea", kind: .sea,
                 fact: "Off Norway, between the North Sea and the Arctic"),
        Landmark(id: "baltic-sea", name: "Baltic Sea", kind: .sea,
                 fact: "Nearly closed in by land, and far less salty than the ocean", isFamous: true),
        Landmark(id: "black-sea", name: "Black Sea", kind: .sea,
                 fact: "Opens towards the Mediterranean through the Bosporus at Istanbul", isFamous: true),
        Landmark(id: "bay-of-biscay", name: "Bay of Biscay", kind: .sea,
                 fact: "The stormy corner between France and Spain", aliases: ["Biscay"]),
        Landmark(id: "english-channel", name: "English Channel", kind: .sea,
                 fact: "Only about 33 km wide at the Strait of Dover", aliases: ["The Channel", "La Manche"],
                 isFamous: true),
        Landmark(id: "red-sea", name: "Red Sea", kind: .sea,
                 fact: "Between Africa and Arabia, with the Suez Canal at its northern end", isFamous: true),
        Landmark(id: "gulf-of-aden", name: "Gulf of Aden", kind: .sea,
                 fact: "Between Yemen and Somalia, leading into the Red Sea"),
        Landmark(id: "gulf-of-guinea", name: "Gulf of Guinea", kind: .sea,
                 fact: "Where the equator crosses the prime meridian"),
        Landmark(id: "mozambique-channel", name: "Mozambique Channel", kind: .sea,
                 fact: "Between Madagascar and mainland Africa"),
        Landmark(id: "persian-gulf", name: "Persian Gulf", kind: .sea,
                 fact: "Between Iran and Arabia. Arab countries call it the Arabian Gulf", aliases: ["Arabian Gulf"],
                 isFamous: true),
        Landmark(id: "arabian-sea", name: "Arabian Sea", kind: .sea,
                 fact: "The part of the Indian Ocean between Arabia and India"),
        Landmark(id: "bay-of-bengal", name: "Bay of Bengal", kind: .sea,
                 fact: "The largest bay in the world, on India's eastern side", aliases: ["Bengal"], isFamous: true),
        Landmark(id: "south-china-sea", name: "South China Sea", kind: .sea,
                 fact: "Several countries claim parts of it, and some use other names for it", isFamous: true),
        Landmark(id: "east-china-sea", name: "East China Sea", kind: .sea,
                 fact: "Between China, South Korea, Taiwan and Japan's southern islands"),
        Landmark(id: "yellow-sea", name: "Yellow Sea", kind: .sea,
                 fact: "Between China and Korea, and named after its yellowish silt"),
        Landmark(id: "sea-of-japan", name: "Sea of Japan", kind: .sea,
                 fact: "Between Japan, Korea and Russia. Koreans call it the East Sea", aliases: ["East Sea", "Japan Sea"],
                 isFamous: true),
        Landmark(id: "caribbean-sea", name: "Caribbean Sea", kind: .sea,
                 fact: "Between the Caribbean islands, Central America and South America", isFamous: true),
        Landmark(id: "gulf-of-mexico", name: "Gulf of Mexico", kind: .sea,
                 fact: "The US government has called it the Gulf of America since 2025", aliases: ["Gulf of America"],
                 isFamous: true),
        Landmark(id: "hudson-bay", name: "Hudson Bay", kind: .sea,
                 fact: "Canada's huge inland sea, which freezes over in winter", isFamous: true),
        Landmark(id: "baffin-bay", name: "Baffin Bay", kind: .sea,
                 fact: "Between Greenland and Canada's Baffin Island"),
        Landmark(id: "bering-sea", name: "Bering Sea", kind: .sea,
                 fact: "Between Alaska and the far east of Russia"),
        Landmark(id: "gulf-of-alaska", name: "Gulf of Alaska", kind: .sea,
                 fact: "The curve of the Pacific below Alaska"),
        Landmark(id: "gulf-of-california", name: "Gulf of California", kind: .sea,
                 fact: "Between Baja California and the rest of Mexico. Also the Sea of Cortez",
                 aliases: ["Sea of Cortez", "Sea of Cortes"]),
        Landmark(id: "rio-de-la-plata", name: "Río de la Plata", kind: .sea,
                 fact: "The wide river mouth between Buenos Aires and Montevideo",
                 aliases: ["River Plate", "Plate River", "La Plata"]),
        Landmark(id: "tasman-sea", name: "Tasman Sea", kind: .sea,
                 fact: "Between Australia and New Zealand, who call it the Ditch", isFamous: true),
        Landmark(id: "coral-sea", name: "Coral Sea", kind: .sea,
                 fact: "Off Queensland, with the Great Barrier Reef", isFamous: true),
        Landmark(id: "arafura-sea", name: "Arafura Sea", kind: .sea,
                 fact: "The shallow sea between Australia and western New Guinea"),
        Landmark(id: "timor-sea", name: "Timor Sea", kind: .sea,
                 fact: "Between Timor and northern Australia"),
        Landmark(id: "solomon-sea", name: "Solomon Sea", kind: .sea,
                 fact: "Between Papua New Guinea and the Solomon Islands"),
        Landmark(id: "great-australian-bight", name: "Great Australian Bight", kind: .sea,
                 fact: "The long open bay on Australia's south coast", aliases: ["Australian Bight"], isFamous: true),
        Landmark(id: "gulf-of-carpentaria", name: "Gulf of Carpentaria", kind: .sea,
                 fact: "The deep notch in Australia's north coast", aliases: ["Carpentaria"]),

        // MARK: Rivers
        Landmark(id: "nile", name: "Nile", kind: .river,
                 fact: "Often called the longest river. Flows north to the Mediterranean",
                 aliases: ["White Nile"], isFamous: true),
        Landmark(id: "congo", name: "Congo", kind: .river,
                 fact: "The world's deepest river, which crosses the equator twice", aliases: ["Zaire"], isFamous: true),
        Landmark(id: "niger", name: "Niger", kind: .river,
                 fact: "Bends through Mali and Niger to reach the sea in Nigeria"),
        Landmark(id: "zambezi", name: "Zambezi", kind: .river,
                 fact: "Drops over Victoria Falls on its way to the Indian Ocean", isFamous: true),
        Landmark(id: "orange", name: "Orange", kind: .river,
                 fact: "From Lesotho to the Atlantic, along Namibia's border with South Africa"),
        Landmark(id: "limpopo", name: "Limpopo", kind: .river,
                 fact: "South Africa's border with Botswana and Zimbabwe"),
        Landmark(id: "danube", name: "Danube", kind: .river,
                 fact: "Touches ten countries, more than any other river", isFamous: true),
        Landmark(id: "rhine", name: "Rhine", kind: .river,
                 fact: "From the Swiss Alps to the North Sea in the Netherlands", isFamous: true),
        Landmark(id: "volga", name: "Volga", kind: .river,
                 fact: "Europe's longest river, flowing into the Caspian Sea", isFamous: true),
        Landmark(id: "thames", name: "Thames", kind: .river,
                 fact: "Flows through Oxford and London to the North Sea", isFamous: true),
        Landmark(id: "seine", name: "Seine", kind: .river,
                 fact: "Flows through Paris to the English Channel", isFamous: true),
        Landmark(id: "loire", name: "Loire", kind: .river,
                 fact: "The longest river in France, known for its châteaux"),
        Landmark(id: "rhone", name: "Rhône", kind: .river,
                 fact: "From a Swiss glacier through Lake Geneva to the Mediterranean"),
        Landmark(id: "elbe", name: "Elbe", kind: .river,
                 fact: "From Czechia past Dresden and Hamburg to the North Sea"),
        Landmark(id: "po", name: "Po", kind: .river,
                 fact: "Italy's longest river, across the plains of the north"),
        Landmark(id: "dnieper", name: "Dnieper", kind: .river,
                 fact: "Ukrainians call it the Dnipro. Flows through Kyiv to the Black Sea",
                 aliases: ["Dnipro", "Dnepr"]),
        Landmark(id: "ganges", name: "Ganges", kind: .river,
                 fact: "Sacred to Hindus. Flows from the Himalayas to the Bay of Bengal", aliases: ["Ganga"],
                 isFamous: true),
        Landmark(id: "indus", name: "Indus", kind: .river,
                 fact: "Runs the length of Pakistan to the Arabian Sea"),
        Landmark(id: "brahmaputra", name: "Brahmaputra", kind: .river,
                 fact: "Crosses Tibet, then India and Bangladesh", aliases: ["Yarlung Tsangpo"]),
        Landmark(id: "yangtze", name: "Yangtze", kind: .river,
                 fact: "The longest river in Asia, reaching the sea by Shanghai", aliases: ["Yangzi", "Chang Jiang"],
                 isFamous: true),
        Landmark(id: "yellow-river", name: "Yellow River", kind: .river,
                 fact: "China's second-longest river, named after its silt", aliases: ["Huang He"], isFamous: true),
        Landmark(id: "mekong", name: "Mekong", kind: .river,
                 fact: "Flows through six countries, from China to Vietnam", aliases: ["Lancang"], isFamous: true),
        Landmark(id: "tigris", name: "Tigris", kind: .river,
                 fact: "Flows through Baghdad and joins the Euphrates before the sea"),
        Landmark(id: "euphrates", name: "Euphrates", kind: .river,
                 fact: "From Turkey through Syria and Iraq, with the Tigris to its east", isFamous: true),
        Landmark(id: "irrawaddy", name: "Irrawaddy", kind: .river,
                 fact: "Flows the length of Myanmar", aliases: ["Ayeyarwady"]),
        Landmark(id: "amur", name: "Amur", kind: .river,
                 fact: "A long stretch of the border between Russia and China", aliases: ["Heilong Jiang"]),
        Landmark(id: "mississippi", name: "Mississippi", kind: .river,
                 fact: "From Minnesota down past New Orleans to the sea", isFamous: true),
        Landmark(id: "missouri", name: "Missouri", kind: .river,
                 fact: "North America's longest river. Joins the Mississippi at St. Louis"),
        Landmark(id: "ohio", name: "Ohio", kind: .river,
                 fact: "From Pittsburgh to the Mississippi"),
        Landmark(id: "colorado", name: "Colorado", kind: .river,
                 fact: "Carved the Grand Canyon", isFamous: true),
        Landmark(id: "rio-grande", name: "Rio Grande", kind: .river,
                 fact: "The border between Texas and Mexico, where it's the Río Bravo", aliases: ["Rio Bravo"],
                 isFamous: true),
        Landmark(id: "yukon", name: "Yukon", kind: .river,
                 fact: "From Canada across Alaska to the Bering Sea"),
        Landmark(id: "mackenzie", name: "Mackenzie", kind: .river,
                 fact: "Canada's longest river, flowing north to the Arctic Ocean"),
        Landmark(id: "columbia", name: "Columbia", kind: .river,
                 fact: "From the Canadian Rockies to the Pacific near Portland"),
        Landmark(id: "st-lawrence", name: "St. Lawrence", kind: .river,
                 fact: "Carries the Great Lakes past Montreal to the Atlantic", aliases: ["Saint Lawrence"]),
        Landmark(id: "amazon", name: "Amazon", kind: .river,
                 fact: "Carries far more water than any other river", isFamous: true),
        Landmark(id: "orinoco", name: "Orinoco", kind: .river,
                 fact: "Curves through Venezuela to the Atlantic", isFamous: true),
        Landmark(id: "parana", name: "Paraná", kind: .river,
                 fact: "From Brazil past the Itaipu Dam to Argentina"),
        Landmark(id: "paraguay", name: "Paraguay", kind: .river,
                 fact: "Splits the country of the same name in two"),
        Landmark(id: "sao-francisco", name: "São Francisco", kind: .river,
                 fact: "The longest river that stays inside Brazil"),
        Landmark(id: "madeira", name: "Madeira", kind: .river,
                 fact: "The biggest of the rivers that feed the Amazon"),
        Landmark(id: "rio-negro", name: "Rio Negro", kind: .river,
                 fact: "Its dark water meets the Amazon at Manaus", aliases: ["Negro"]),
        Landmark(id: "murray", name: "Murray", kind: .river,
                 fact: "Australia's longest river, starting in the Australian Alps", isFamous: true),
        Landmark(id: "darling", name: "Darling", kind: .river,
                 fact: "Crosses outback New South Wales to join the Murray", aliases: ["Baaka"]),
        Landmark(id: "sepik", name: "Sepik", kind: .river,
                 fact: "Winds through the lowlands of northern New Guinea"),
        Landmark(id: "waikato", name: "Waikato", kind: .river,
                 fact: "New Zealand's longest river, flowing out of Lake Taupō"),

        // MARK: Lakes
        Landmark(id: "caspian-sea", name: "Caspian Sea", kind: .lake,
                 fact: "The world's largest lake, in spite of its name", isFamous: true),
        Landmark(id: "aral-sea", name: "Aral Sea", kind: .lake,
                 fact: "Once a huge lake, it has mostly dried up since the 1960s"),
        Landmark(id: "dead-sea", name: "Dead Sea", kind: .lake,
                 fact: "Its shore is the lowest land on Earth, and it's too salty for fish", isFamous: true),
        Landmark(id: "lake-victoria", name: "Lake Victoria", kind: .lake,
                 fact: "Africa's largest lake, and a source of the Nile", isFamous: true),
        Landmark(id: "lake-tanganyika", name: "Lake Tanganyika", kind: .lake,
                 fact: "The longest freshwater lake in the world"),
        Landmark(id: "lake-malawi", name: "Lake Malawi", kind: .lake,
                 fact: "Has more kinds of fish than any other lake. Also Lake Nyasa", aliases: ["Lake Nyasa"]),
        Landmark(id: "lake-chad", name: "Lake Chad", kind: .lake,
                 fact: "Shared by four countries, and far smaller than it was in the 1960s"),
        Landmark(id: "lake-ladoga", name: "Lake Ladoga", kind: .lake,
                 fact: "The largest lake that lies wholly in Europe"),
        Landmark(id: "lake-baikal", name: "Lake Baikal", kind: .lake,
                 fact: "The deepest and oldest lake in the world", isFamous: true),
        Landmark(id: "lake-superior", name: "Lake Superior", kind: .lake,
                 fact: "The largest of the Great Lakes", isFamous: true),
        Landmark(id: "lake-michigan", name: "Lake Michigan", kind: .lake,
                 fact: "The only Great Lake that is entirely in the United States", isFamous: true),
        Landmark(id: "lake-huron", name: "Lake Huron", kind: .lake,
                 fact: "The second-largest Great Lake, with thousands of islands"),
        Landmark(id: "lake-erie", name: "Lake Erie", kind: .lake,
                 fact: "The shallowest Great Lake, emptying over Niagara Falls"),
        Landmark(id: "lake-ontario", name: "Lake Ontario", kind: .lake,
                 fact: "The smallest Great Lake by area, with Toronto on its shore"),
        Landmark(id: "great-bear-lake", name: "Great Bear Lake", kind: .lake,
                 fact: "The largest lake entirely in Canada, on the Arctic Circle"),
        Landmark(id: "lake-winnipeg", name: "Lake Winnipeg", kind: .lake,
                 fact: "What is left of a giant lake from the ice age"),
        Landmark(id: "great-salt-lake", name: "Great Salt Lake", kind: .lake,
                 fact: "In Utah, and usually much saltier than the sea", aliases: ["Salt Lake"]),
        Landmark(id: "lake-titicaca", name: "Lake Titicaca", kind: .lake,
                 fact: "3,800 m up in the Andes, between Peru and Bolivia", isFamous: true),
        Landmark(id: "lake-maracaibo", name: "Lake Maracaibo", kind: .lake,
                 fact: "Open to the sea, and famous for its lightning storms"),
        Landmark(id: "lake-eyre", name: "Lake Eyre", kind: .lake,
                 fact: "Australia's largest lake when it floods. Also Kati Thanda",
                 aliases: ["Kati Thanda", "Kati Thanda Lake Eyre"], isFamous: true),
        Landmark(id: "lake-taupo", name: "Lake Taupō", kind: .lake,
                 fact: "Fills the crater of a giant volcano in New Zealand"),

        // MARK: Mountains
        Landmark(id: "atlas-mountains", name: "Atlas Mountains", kind: .mountains,
                 fact: "From Morocco to Tunisia, between the coast and the Sahara", isFamous: true),
        Landmark(id: "drakensberg", name: "Drakensberg", kind: .mountains,
                 fact: "Southern Africa's highest mountains, around Lesotho"),
        Landmark(id: "ethiopian-highlands", name: "Ethiopian Highlands", kind: .mountains,
                 fact: "Where the Blue Nile starts"),
        Landmark(id: "alps", name: "Alps", kind: .mountains,
                 fact: "Curve from France to Slovenia. The highest peak is Mont Blanc", isFamous: true),
        Landmark(id: "pyrenees", name: "Pyrenees", kind: .mountains,
                 fact: "The wall between France and Spain, with Andorra inside", isFamous: true),
        Landmark(id: "carpathians", name: "Carpathians", kind: .mountains,
                 fact: "The long arc from Slovakia through Ukraine to Romania"),
        Landmark(id: "apennines", name: "Apennines", kind: .mountains,
                 fact: "The backbone of Italy"),
        Landmark(id: "caucasus", name: "Caucasus", kind: .mountains,
                 fact: "Between the Black and Caspian seas. The highest peak is Elbrus", isFamous: true),
        Landmark(id: "urals", name: "Ural Mountains", kind: .mountains,
                 fact: "The traditional line between Europe and Asia", aliases: ["Urals"], isFamous: true),
        Landmark(id: "scandinavian-mountains", name: "Scandinavian Mountains", kind: .mountains,
                 fact: "Run the length of Norway, along the border with Sweden", aliases: ["Scandes"]),
        Landmark(id: "balkan-mountains", name: "Balkan Mountains", kind: .mountains,
                 fact: "Cross Bulgaria, and gave the Balkans their name", aliases: ["Balkans", "Stara Planina"]),
        Landmark(id: "himalayas", name: "Himalayas", kind: .mountains,
                 fact: "The highest mountains in the world, with Mount Everest", aliases: ["Himalaya"], isFamous: true),
        Landmark(id: "hindu-kush", name: "Hindu Kush", kind: .mountains,
                 fact: "Mostly in Afghanistan, reaching into Pakistan"),
        Landmark(id: "tian-shan", name: "Tian Shan", kind: .mountains,
                 fact: "The Heavenly Mountains of Kyrgyzstan and western China", aliases: ["Tien Shan"]),
        Landmark(id: "altai", name: "Altai Mountains", kind: .mountains,
                 fact: "Where Russia, China, Mongolia and Kazakhstan meet", aliases: ["Altay"]),
        Landmark(id: "zagros", name: "Zagros Mountains", kind: .mountains,
                 fact: "The longest mountain range in Iran"),
        Landmark(id: "rocky-mountains", name: "Rocky Mountains", kind: .mountains,
                 fact: "From western Canada to New Mexico", aliases: ["Rockies"], isFamous: true),
        Landmark(id: "appalachians", name: "Appalachians", kind: .mountains,
                 fact: "Much older than the Rockies, and worn lower by time", aliases: ["Appalachian Mountains"],
                 isFamous: true),
        Landmark(id: "sierra-nevada", name: "Sierra Nevada", kind: .mountains,
                 fact: "California's high mountains, with Yosemite", isFamous: true),
        Landmark(id: "cascade-range", name: "Cascade Range", kind: .mountains,
                 fact: "A line of volcanoes that includes Mount Rainier and Mount St. Helens", aliases: ["Cascades"]),
        Landmark(id: "alaska-range", name: "Alaska Range", kind: .mountains,
                 fact: "Has North America's highest peak, called Denali or Mount McKinley"),
        Landmark(id: "sierra-madre-occidental", name: "Sierra Madre Occidental", kind: .mountains,
                 fact: "Western Mexico's mountains, with the Copper Canyon", aliases: ["Sierra Madre"]),
        Landmark(id: "andes", name: "Andes", kind: .mountains,
                 fact: "The longest mountain range on land, through seven countries", isFamous: true),
        Landmark(id: "guiana-highlands", name: "Guiana Highlands", kind: .mountains,
                 fact: "Flat-topped mountains, with the world's highest waterfall, Angel Falls",
                 aliases: ["Guiana Shield", "Guayana Highlands"]),
        Landmark(id: "brazilian-highlands", name: "Brazilian Highlands", kind: .mountains,
                 fact: "The broad uplands that cover much of Brazil", aliases: ["Brazilian Plateau"]),
        Landmark(id: "great-dividing-range", name: "Great Dividing Range", kind: .mountains,
                 fact: "Runs down the whole east coast of Australia", aliases: ["Great Divide"], isFamous: true),
        Landmark(id: "southern-alps", name: "Southern Alps", kind: .mountains,
                 fact: "The spine of New Zealand's South Island", isFamous: true),
        Landmark(id: "new-guinea-highlands", name: "New Guinea Highlands", kind: .mountains,
                 fact: "The high spine of the world's second-largest island"),
        Landmark(id: "macdonnell-ranges", name: "MacDonnell Ranges", kind: .mountains,
                 fact: "Red ridges on either side of Alice Springs", aliases: ["McDonnell Ranges", "Tjoritja"]),

        // MARK: Deserts
        Landmark(id: "sahara", name: "Sahara", kind: .desert,
                 fact: "The largest hot desert in the world", isFamous: true),
        Landmark(id: "kalahari", name: "Kalahari Desert", kind: .desert,
                 fact: "Covers much of Botswana", isFamous: true),
        Landmark(id: "namib", name: "Namib Desert", kind: .desert,
                 fact: "Giant dunes along the coast of Namibia, which is named after it"),
        Landmark(id: "gobi", name: "Gobi Desert", kind: .desert,
                 fact: "A cold desert across Mongolia and northern China", isFamous: true),
        Landmark(id: "rub-al-khali", name: "Rub' al Khali", kind: .desert,
                 fact: "The Empty Quarter: the largest unbroken stretch of sand in the world",
                 aliases: ["Empty Quarter", "Rub al Khali"]),
        Landmark(id: "thar", name: "Thar Desert", kind: .desert,
                 fact: "On the border between India and Pakistan", aliases: ["Great Indian Desert"]),
        Landmark(id: "taklamakan", name: "Taklamakan Desert", kind: .desert,
                 fact: "Shifting sand in western China, ringed by mountains"),
        Landmark(id: "sonoran-desert", name: "Sonoran Desert", kind: .desert,
                 fact: "Where the giant saguaro cactus grows", aliases: ["Sonora"]),
        Landmark(id: "chihuahuan-desert", name: "Chihuahuan Desert", kind: .desert,
                 fact: "Mostly in Mexico, reaching into Texas and New Mexico", aliases: ["Chihuahua"]),
        Landmark(id: "atacama", name: "Atacama Desert", kind: .desert,
                 fact: "The driest desert outside the poles", isFamous: true),
        Landmark(id: "great-victoria-desert", name: "Great Victoria Desert", kind: .desert,
                 fact: "Australia's largest desert", isFamous: true),
        Landmark(id: "great-sandy-desert", name: "Great Sandy Desert", kind: .desert,
                 fact: "Red dunes in the north-west of Australia"),
        Landmark(id: "gibson-desert", name: "Gibson Desert", kind: .desert,
                 fact: "Between the Great Sandy and Great Victoria deserts"),
        Landmark(id: "simpson-desert", name: "Simpson Desert", kind: .desert,
                 fact: "Long parallel dunes near the middle of Australia")
    ]
}
