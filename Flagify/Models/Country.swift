import Foundation

/// A country, or a territory in Atlas mode, with its flag emoji and an approximate map
/// location (centroid).
struct Country: Identifiable, Equatable, Hashable {
    var id: String { name }
    let name: String
    let flag: String          // emoji, used on the answer buttons
    let code: String          // ISO 3166-1 alpha-2, also the flag image asset name
    let latitude: Double
    let longitude: Double
    /// Set for places that aren't countries of their own.
    var territory: Territory? = nil
}

extension Country {
    /// Every sovereign country in the quiz pool (UN members + a few widely
    /// recognized states). Generated from the Google canonical country dataset;
    /// each `code` matches a bundled flag image in Assets.xcassets/Flags.
    static let all: [Country] = [
        Country(name: "Afghanistan", flag: "🇦🇫", code: "af", latitude: 33.9391, longitude: 67.7100),
        Country(name: "Albania", flag: "🇦🇱", code: "al", latitude: 41.1533, longitude: 20.1683),
        Country(name: "Algeria", flag: "🇩🇿", code: "dz", latitude: 28.0339, longitude: 1.6596),
        Country(name: "Andorra", flag: "🇦🇩", code: "ad", latitude: 42.5462, longitude: 1.6016),
        Country(name: "Angola", flag: "🇦🇴", code: "ao", latitude: -11.2027, longitude: 17.8739),
        Country(name: "Antigua and Barbuda", flag: "🇦🇬", code: "ag", latitude: 17.0608, longitude: -61.7964),
        Country(name: "Argentina", flag: "🇦🇷", code: "ar", latitude: -38.4161, longitude: -63.6167),
        Country(name: "Armenia", flag: "🇦🇲", code: "am", latitude: 40.0691, longitude: 45.0382),
        Country(name: "Australia", flag: "🇦🇺", code: "au", latitude: -25.2744, longitude: 133.7751),
        Country(name: "Austria", flag: "🇦🇹", code: "at", latitude: 47.5162, longitude: 14.5501),
        Country(name: "Azerbaijan", flag: "🇦🇿", code: "az", latitude: 40.1431, longitude: 47.5769),
        Country(name: "Bahamas", flag: "🇧🇸", code: "bs", latitude: 25.0343, longitude: -77.3963),
        Country(name: "Bahrain", flag: "🇧🇭", code: "bh", latitude: 25.9304, longitude: 50.6378),
        Country(name: "Bangladesh", flag: "🇧🇩", code: "bd", latitude: 23.6850, longitude: 90.3563),
        Country(name: "Barbados", flag: "🇧🇧", code: "bb", latitude: 13.1939, longitude: -59.5432),
        Country(name: "Belarus", flag: "🇧🇾", code: "by", latitude: 53.7098, longitude: 27.9534),
        Country(name: "Belgium", flag: "🇧🇪", code: "be", latitude: 50.5039, longitude: 4.4699),
        Country(name: "Belize", flag: "🇧🇿", code: "bz", latitude: 17.1899, longitude: -88.4976),
        Country(name: "Benin", flag: "🇧🇯", code: "bj", latitude: 9.3077, longitude: 2.3158),
        Country(name: "Bhutan", flag: "🇧🇹", code: "bt", latitude: 27.5142, longitude: 90.4336),
        Country(name: "Bolivia", flag: "🇧🇴", code: "bo", latitude: -16.2902, longitude: -63.5887),
        Country(name: "Bosnia and Herzegovina", flag: "🇧🇦", code: "ba", latitude: 43.9159, longitude: 17.6791),
        Country(name: "Botswana", flag: "🇧🇼", code: "bw", latitude: -22.3285, longitude: 24.6849),
        Country(name: "Brazil", flag: "🇧🇷", code: "br", latitude: -14.2350, longitude: -51.9253),
        Country(name: "Brunei", flag: "🇧🇳", code: "bn", latitude: 4.5353, longitude: 114.7277),
        Country(name: "Bulgaria", flag: "🇧🇬", code: "bg", latitude: 42.7339, longitude: 25.4858),
        Country(name: "Burkina Faso", flag: "🇧🇫", code: "bf", latitude: 12.2383, longitude: -1.5616),
        Country(name: "Burundi", flag: "🇧🇮", code: "bi", latitude: -3.3731, longitude: 29.9189),
        Country(name: "Cambodia", flag: "🇰🇭", code: "kh", latitude: 12.5657, longitude: 104.9910),
        Country(name: "Cameroon", flag: "🇨🇲", code: "cm", latitude: 7.3697, longitude: 12.3547),
        Country(name: "Canada", flag: "🇨🇦", code: "ca", latitude: 56.1304, longitude: -106.3468),
        Country(name: "Cape Verde", flag: "🇨🇻", code: "cv", latitude: 16.0021, longitude: -24.0132),
        Country(name: "Central African Republic", flag: "🇨🇫", code: "cf", latitude: 6.6111, longitude: 20.9394),
        Country(name: "Chad", flag: "🇹🇩", code: "td", latitude: 15.4542, longitude: 18.7322),
        Country(name: "Chile", flag: "🇨🇱", code: "cl", latitude: -35.6751, longitude: -71.5430),
        Country(name: "China", flag: "🇨🇳", code: "cn", latitude: 35.8617, longitude: 104.1954),
        Country(name: "Colombia", flag: "🇨🇴", code: "co", latitude: 4.5709, longitude: -74.2973),
        Country(name: "Comoros", flag: "🇰🇲", code: "km", latitude: -11.8750, longitude: 43.8722),
        Country(name: "Costa Rica", flag: "🇨🇷", code: "cr", latitude: 9.7489, longitude: -83.7534),
        Country(name: "Croatia", flag: "🇭🇷", code: "hr", latitude: 45.1000, longitude: 15.2000),
        Country(name: "Cuba", flag: "🇨🇺", code: "cu", latitude: 21.5218, longitude: -77.7812),
        Country(name: "Cyprus", flag: "🇨🇾", code: "cy", latitude: 35.1264, longitude: 33.4299),
        Country(name: "Czechia", flag: "🇨🇿", code: "cz", latitude: 49.8175, longitude: 15.4730),
        Country(name: "Denmark", flag: "🇩🇰", code: "dk", latitude: 56.2639, longitude: 9.5018),
        Country(name: "Djibouti", flag: "🇩🇯", code: "dj", latitude: 11.8251, longitude: 42.5903),
        Country(name: "Dominica", flag: "🇩🇲", code: "dm", latitude: 15.4150, longitude: -61.3710),
        Country(name: "Dominican Republic", flag: "🇩🇴", code: "do", latitude: 18.7357, longitude: -70.1627),
        Country(name: "DR Congo", flag: "🇨🇩", code: "cd", latitude: -4.0383, longitude: 21.7587),
        Country(name: "Ecuador", flag: "🇪🇨", code: "ec", latitude: -1.8312, longitude: -78.1834),
        Country(name: "Egypt", flag: "🇪🇬", code: "eg", latitude: 26.8206, longitude: 30.8025),
        Country(name: "El Salvador", flag: "🇸🇻", code: "sv", latitude: 13.7942, longitude: -88.8965),
        Country(name: "Equatorial Guinea", flag: "🇬🇶", code: "gq", latitude: 1.6508, longitude: 10.2679),
        Country(name: "Eritrea", flag: "🇪🇷", code: "er", latitude: 15.1794, longitude: 39.7823),
        Country(name: "Estonia", flag: "🇪🇪", code: "ee", latitude: 58.5953, longitude: 25.0136),
        Country(name: "Eswatini", flag: "🇸🇿", code: "sz", latitude: -26.5225, longitude: 31.4659),
        Country(name: "Ethiopia", flag: "🇪🇹", code: "et", latitude: 9.1450, longitude: 40.4897),
        Country(name: "Fiji", flag: "🇫🇯", code: "fj", latitude: -16.5782, longitude: 179.4144),
        Country(name: "Finland", flag: "🇫🇮", code: "fi", latitude: 61.9241, longitude: 25.7482),
        Country(name: "France", flag: "🇫🇷", code: "fr", latitude: 46.2276, longitude: 2.2137),
        Country(name: "Gabon", flag: "🇬🇦", code: "ga", latitude: -0.8037, longitude: 11.6094),
        Country(name: "Gambia", flag: "🇬🇲", code: "gm", latitude: 13.4432, longitude: -15.3101),
        Country(name: "Georgia", flag: "🇬🇪", code: "ge", latitude: 42.3154, longitude: 43.3569),
        Country(name: "Germany", flag: "🇩🇪", code: "de", latitude: 51.1657, longitude: 10.4515),
        Country(name: "Ghana", flag: "🇬🇭", code: "gh", latitude: 7.9465, longitude: -1.0232),
        Country(name: "Greece", flag: "🇬🇷", code: "gr", latitude: 39.0742, longitude: 21.8243),
        Country(name: "Grenada", flag: "🇬🇩", code: "gd", latitude: 12.2628, longitude: -61.6042),
        Country(name: "Guatemala", flag: "🇬🇹", code: "gt", latitude: 15.7835, longitude: -90.2308),
        Country(name: "Guinea", flag: "🇬🇳", code: "gn", latitude: 9.9456, longitude: -9.6966),
        Country(name: "Guinea-Bissau", flag: "🇬🇼", code: "gw", latitude: 11.8037, longitude: -15.1804),
        Country(name: "Guyana", flag: "🇬🇾", code: "gy", latitude: 4.8604, longitude: -58.9302),
        Country(name: "Haiti", flag: "🇭🇹", code: "ht", latitude: 18.9712, longitude: -72.2852),
        Country(name: "Honduras", flag: "🇭🇳", code: "hn", latitude: 15.2000, longitude: -86.2419),
        Country(name: "Hungary", flag: "🇭🇺", code: "hu", latitude: 47.1625, longitude: 19.5033),
        Country(name: "Iceland", flag: "🇮🇸", code: "is", latitude: 64.9631, longitude: -19.0208),
        Country(name: "India", flag: "🇮🇳", code: "in", latitude: 20.5937, longitude: 78.9629),
        Country(name: "Indonesia", flag: "🇮🇩", code: "id", latitude: -0.7893, longitude: 113.9213),
        Country(name: "Iran", flag: "🇮🇷", code: "ir", latitude: 32.4279, longitude: 53.6880),
        Country(name: "Iraq", flag: "🇮🇶", code: "iq", latitude: 33.2232, longitude: 43.6793),
        Country(name: "Ireland", flag: "🇮🇪", code: "ie", latitude: 53.4129, longitude: -8.2439),
        Country(name: "Israel", flag: "🇮🇱", code: "il", latitude: 31.0461, longitude: 34.8516),
        Country(name: "Italy", flag: "🇮🇹", code: "it", latitude: 41.8719, longitude: 12.5674),
        Country(name: "Ivory Coast", flag: "🇨🇮", code: "ci", latitude: 7.5400, longitude: -5.5471),
        Country(name: "Jamaica", flag: "🇯🇲", code: "jm", latitude: 18.1096, longitude: -77.2975),
        Country(name: "Japan", flag: "🇯🇵", code: "jp", latitude: 36.2048, longitude: 138.2529),
        Country(name: "Jordan", flag: "🇯🇴", code: "jo", latitude: 30.5852, longitude: 36.2384),
        Country(name: "Kazakhstan", flag: "🇰🇿", code: "kz", latitude: 48.0196, longitude: 66.9237),
        Country(name: "Kenya", flag: "🇰🇪", code: "ke", latitude: -0.0236, longitude: 37.9062),
        Country(name: "Kiribati", flag: "🇰🇮", code: "ki", latitude: -3.3704, longitude: -168.7340),
        Country(name: "Kosovo", flag: "🇽🇰", code: "xk", latitude: 42.6026, longitude: 20.9030),
        Country(name: "Kuwait", flag: "🇰🇼", code: "kw", latitude: 29.3117, longitude: 47.4818),
        Country(name: "Kyrgyzstan", flag: "🇰🇬", code: "kg", latitude: 41.2044, longitude: 74.7661),
        Country(name: "Laos", flag: "🇱🇦", code: "la", latitude: 19.8563, longitude: 102.4955),
        Country(name: "Latvia", flag: "🇱🇻", code: "lv", latitude: 56.8796, longitude: 24.6032),
        Country(name: "Lebanon", flag: "🇱🇧", code: "lb", latitude: 33.8547, longitude: 35.8623),
        Country(name: "Lesotho", flag: "🇱🇸", code: "ls", latitude: -29.6100, longitude: 28.2336),
        Country(name: "Liberia", flag: "🇱🇷", code: "lr", latitude: 6.4281, longitude: -9.4295),
        Country(name: "Libya", flag: "🇱🇾", code: "ly", latitude: 26.3351, longitude: 17.2283),
        Country(name: "Liechtenstein", flag: "🇱🇮", code: "li", latitude: 47.1660, longitude: 9.5554),
        Country(name: "Lithuania", flag: "🇱🇹", code: "lt", latitude: 55.1694, longitude: 23.8813),
        Country(name: "Luxembourg", flag: "🇱🇺", code: "lu", latitude: 49.8153, longitude: 6.1296),
        Country(name: "Madagascar", flag: "🇲🇬", code: "mg", latitude: -18.7669, longitude: 46.8691),
        Country(name: "Malawi", flag: "🇲🇼", code: "mw", latitude: -13.2543, longitude: 34.3015),
        Country(name: "Malaysia", flag: "🇲🇾", code: "my", latitude: 4.2105, longitude: 101.9758),
        Country(name: "Maldives", flag: "🇲🇻", code: "mv", latitude: 3.2028, longitude: 73.2207),
        Country(name: "Mali", flag: "🇲🇱", code: "ml", latitude: 17.5707, longitude: -3.9962),
        Country(name: "Malta", flag: "🇲🇹", code: "mt", latitude: 35.9375, longitude: 14.3754),
        Country(name: "Marshall Islands", flag: "🇲🇭", code: "mh", latitude: 7.1315, longitude: 171.1845),
        Country(name: "Mauritania", flag: "🇲🇷", code: "mr", latitude: 21.0079, longitude: -10.9408),
        Country(name: "Mauritius", flag: "🇲🇺", code: "mu", latitude: -20.3484, longitude: 57.5522),
        Country(name: "Mexico", flag: "🇲🇽", code: "mx", latitude: 23.6345, longitude: -102.5528),
        Country(name: "Micronesia", flag: "🇫🇲", code: "fm", latitude: 7.4256, longitude: 150.5508),
        Country(name: "Moldova", flag: "🇲🇩", code: "md", latitude: 47.4116, longitude: 28.3699),
        Country(name: "Monaco", flag: "🇲🇨", code: "mc", latitude: 43.7503, longitude: 7.4128),
        Country(name: "Mongolia", flag: "🇲🇳", code: "mn", latitude: 46.8625, longitude: 103.8467),
        Country(name: "Montenegro", flag: "🇲🇪", code: "me", latitude: 42.7087, longitude: 19.3744),
        Country(name: "Morocco", flag: "🇲🇦", code: "ma", latitude: 31.7917, longitude: -7.0926),
        Country(name: "Mozambique", flag: "🇲🇿", code: "mz", latitude: -18.6657, longitude: 35.5296),
        Country(name: "Myanmar", flag: "🇲🇲", code: "mm", latitude: 21.9140, longitude: 95.9562),
        Country(name: "Namibia", flag: "🇳🇦", code: "na", latitude: -22.9576, longitude: 18.4904),
        Country(name: "Nauru", flag: "🇳🇷", code: "nr", latitude: -0.5228, longitude: 166.9315),
        Country(name: "Nepal", flag: "🇳🇵", code: "np", latitude: 28.3949, longitude: 84.1240),
        Country(name: "Netherlands", flag: "🇳🇱", code: "nl", latitude: 52.1326, longitude: 5.2913),
        Country(name: "New Zealand", flag: "🇳🇿", code: "nz", latitude: -40.9006, longitude: 174.8860),
        Country(name: "Nicaragua", flag: "🇳🇮", code: "ni", latitude: 12.8654, longitude: -85.2072),
        Country(name: "Niger", flag: "🇳🇪", code: "ne", latitude: 17.6078, longitude: 8.0817),
        Country(name: "Nigeria", flag: "🇳🇬", code: "ng", latitude: 9.0820, longitude: 8.6753),
        Country(name: "North Korea", flag: "🇰🇵", code: "kp", latitude: 40.3399, longitude: 127.5101),
        Country(name: "North Macedonia", flag: "🇲🇰", code: "mk", latitude: 41.6086, longitude: 21.7453),
        Country(name: "Norway", flag: "🇳🇴", code: "no", latitude: 60.4720, longitude: 8.4689),
        Country(name: "Oman", flag: "🇴🇲", code: "om", latitude: 21.5126, longitude: 55.9233),
        Country(name: "Pakistan", flag: "🇵🇰", code: "pk", latitude: 30.3753, longitude: 69.3451),
        Country(name: "Palau", flag: "🇵🇼", code: "pw", latitude: 7.5150, longitude: 134.5825),
        Country(name: "Palestine", flag: "🇵🇸", code: "ps", latitude: 31.9522, longitude: 35.2332),
        Country(name: "Panama", flag: "🇵🇦", code: "pa", latitude: 8.5380, longitude: -80.7821),
        Country(name: "Papua New Guinea", flag: "🇵🇬", code: "pg", latitude: -6.3150, longitude: 143.9555),
        Country(name: "Paraguay", flag: "🇵🇾", code: "py", latitude: -23.4425, longitude: -58.4438),
        Country(name: "Peru", flag: "🇵🇪", code: "pe", latitude: -9.1900, longitude: -75.0152),
        Country(name: "Philippines", flag: "🇵🇭", code: "ph", latitude: 12.8797, longitude: 121.7740),
        Country(name: "Poland", flag: "🇵🇱", code: "pl", latitude: 51.9194, longitude: 19.1451),
        Country(name: "Portugal", flag: "🇵🇹", code: "pt", latitude: 39.3999, longitude: -8.2245),
        Country(name: "Qatar", flag: "🇶🇦", code: "qa", latitude: 25.3548, longitude: 51.1839),
        Country(name: "Republic of the Congo", flag: "🇨🇬", code: "cg", latitude: -0.2280, longitude: 15.8277),
        Country(name: "Romania", flag: "🇷🇴", code: "ro", latitude: 45.9432, longitude: 24.9668),
        Country(name: "Russia", flag: "🇷🇺", code: "ru", latitude: 61.5240, longitude: 105.3188),
        Country(name: "Rwanda", flag: "🇷🇼", code: "rw", latitude: -1.9403, longitude: 29.8739),
        Country(name: "Saint Kitts and Nevis", flag: "🇰🇳", code: "kn", latitude: 17.3578, longitude: -62.7830),
        Country(name: "Saint Lucia", flag: "🇱🇨", code: "lc", latitude: 13.9094, longitude: -60.9789),
        Country(name: "Saint Vincent and the Grenadines", flag: "🇻🇨", code: "vc", latitude: 12.9843, longitude: -61.2872),
        Country(name: "Samoa", flag: "🇼🇸", code: "ws", latitude: -13.7590, longitude: -172.1046),
        Country(name: "San Marino", flag: "🇸🇲", code: "sm", latitude: 43.9424, longitude: 12.4578),
        Country(name: "Saudi Arabia", flag: "🇸🇦", code: "sa", latitude: 23.8859, longitude: 45.0792),
        Country(name: "Senegal", flag: "🇸🇳", code: "sn", latitude: 14.4974, longitude: -14.4524),
        Country(name: "Serbia", flag: "🇷🇸", code: "rs", latitude: 44.0165, longitude: 21.0059),
        Country(name: "Seychelles", flag: "🇸🇨", code: "sc", latitude: -4.6796, longitude: 55.4920),
        Country(name: "Sierra Leone", flag: "🇸🇱", code: "sl", latitude: 8.4606, longitude: -11.7799),
        Country(name: "Singapore", flag: "🇸🇬", code: "sg", latitude: 1.3521, longitude: 103.8198),
        Country(name: "Slovakia", flag: "🇸🇰", code: "sk", latitude: 48.6690, longitude: 19.6990),
        Country(name: "Slovenia", flag: "🇸🇮", code: "si", latitude: 46.1512, longitude: 14.9955),
        Country(name: "Solomon Islands", flag: "🇸🇧", code: "sb", latitude: -9.6457, longitude: 160.1562),
        Country(name: "Somalia", flag: "🇸🇴", code: "so", latitude: 5.1521, longitude: 46.1996),
        Country(name: "South Africa", flag: "🇿🇦", code: "za", latitude: -30.5595, longitude: 22.9375),
        Country(name: "South Korea", flag: "🇰🇷", code: "kr", latitude: 35.9078, longitude: 127.7669),
        Country(name: "South Sudan", flag: "🇸🇸", code: "ss", latitude: 6.8770, longitude: 31.3070),
        Country(name: "Spain", flag: "🇪🇸", code: "es", latitude: 40.4637, longitude: -3.7492),
        Country(name: "Sri Lanka", flag: "🇱🇰", code: "lk", latitude: 7.8731, longitude: 80.7718),
        Country(name: "Sudan", flag: "🇸🇩", code: "sd", latitude: 12.8628, longitude: 30.2176),
        Country(name: "Suriname", flag: "🇸🇷", code: "sr", latitude: 3.9193, longitude: -56.0278),
        Country(name: "Sweden", flag: "🇸🇪", code: "se", latitude: 60.1282, longitude: 18.6435),
        Country(name: "Switzerland", flag: "🇨🇭", code: "ch", latitude: 46.8182, longitude: 8.2275),
        Country(name: "Syria", flag: "🇸🇾", code: "sy", latitude: 34.8021, longitude: 38.9968),
        Country(name: "São Tomé and Príncipe", flag: "🇸🇹", code: "st", latitude: 0.1864, longitude: 6.6131),
        Country(name: "Taiwan", flag: "🇹🇼", code: "tw", latitude: 23.6978, longitude: 120.9605),
        Country(name: "Tajikistan", flag: "🇹🇯", code: "tj", latitude: 38.8610, longitude: 71.2761),
        Country(name: "Tanzania", flag: "🇹🇿", code: "tz", latitude: -6.3690, longitude: 34.8888),
        Country(name: "Thailand", flag: "🇹🇭", code: "th", latitude: 15.8700, longitude: 100.9925),
        Country(name: "Timor-Leste", flag: "🇹🇱", code: "tl", latitude: -8.8742, longitude: 125.7275),
        Country(name: "Togo", flag: "🇹🇬", code: "tg", latitude: 8.6195, longitude: 0.8248),
        Country(name: "Tonga", flag: "🇹🇴", code: "to", latitude: -21.1790, longitude: -175.1982),
        Country(name: "Trinidad and Tobago", flag: "🇹🇹", code: "tt", latitude: 10.6918, longitude: -61.2225),
        Country(name: "Tunisia", flag: "🇹🇳", code: "tn", latitude: 33.8869, longitude: 9.5375),
        Country(name: "Turkey", flag: "🇹🇷", code: "tr", latitude: 38.9637, longitude: 35.2433),
        Country(name: "Turkmenistan", flag: "🇹🇲", code: "tm", latitude: 38.9697, longitude: 59.5563),
        Country(name: "Tuvalu", flag: "🇹🇻", code: "tv", latitude: -7.1095, longitude: 177.6493),
        Country(name: "Uganda", flag: "🇺🇬", code: "ug", latitude: 1.3733, longitude: 32.2903),
        Country(name: "Ukraine", flag: "🇺🇦", code: "ua", latitude: 48.3794, longitude: 31.1656),
        Country(name: "United Arab Emirates", flag: "🇦🇪", code: "ae", latitude: 23.4241, longitude: 53.8478),
        Country(name: "United Kingdom", flag: "🇬🇧", code: "gb", latitude: 55.3781, longitude: -3.4360),
        Country(name: "United States", flag: "🇺🇸", code: "us", latitude: 37.0902, longitude: -95.7129),
        Country(name: "Uruguay", flag: "🇺🇾", code: "uy", latitude: -32.5228, longitude: -55.7658),
        Country(name: "Uzbekistan", flag: "🇺🇿", code: "uz", latitude: 41.3775, longitude: 64.5853),
        Country(name: "Vanuatu", flag: "🇻🇺", code: "vu", latitude: -15.3767, longitude: 166.9592),
        Country(name: "Vatican City", flag: "🇻🇦", code: "va", latitude: 41.9029, longitude: 12.4534),
        Country(name: "Venezuela", flag: "🇻🇪", code: "ve", latitude: 6.4238, longitude: -66.5897),
        Country(name: "Vietnam", flag: "🇻🇳", code: "vn", latitude: 14.0583, longitude: 108.2772),
        Country(name: "Yemen", flag: "🇾🇪", code: "ye", latitude: 15.5527, longitude: 48.5164),
        Country(name: "Zambia", flag: "🇿🇲", code: "zm", latitude: -13.1339, longitude: 27.8493),
        Country(name: "Zimbabwe", flag: "🇿🇼", code: "zw", latitude: -19.0154, longitude: 29.1549),
    ]
}

// MARK: - Difficulty metadata (used by Hard mode)

extension Country {
    /// How recognizable the flag is (5 = household name, 1 = obscure).
    /// Hard mode biases toward the low-fame flags. Anything unlisted defaults to 3.
    var fame: Int { Self.fameByCode[code] ?? 3 }

    /// A visual-similarity group; flags in the same family are easily confused.
    /// Hard mode draws the wrong answers from the same family when possible.
    var family: String? { Self.familyByCode[code] }

    private static let fameByCode: [String: Int] = [
        // very famous
        "br": 5, "ca": 5, "cn": 5, "fr": 5, "de": 5, "in": 5, "it": 5, "jp": 5,
        "ru": 5, "za": 5, "es": 5, "ch": 5, "gb": 5, "us": 5,
        // well known
        "au": 4, "gr": 4, "ie": 4, "il": 4, "mx": 4, "nl": 4, "nz": 4, "pl": 4,
        "sa": 4, "kr": 4, "se": 4, "tr": 4, "ua": 4, "jm": 4,
        // lesser known
        "cz": 2, "hu": 2, "is": 2, "id": 2, "iq": 2, "my": 2, "ma": 2, "ng": 2,
        "pe": 2, "ph": 2, "ro": 2, "th": 2, "bd": 2, "et": 2, "gh": 2, "lb": 2,
        "lk": 2, "ve": 2, "tn": 2, "uy": 2,
        // obscure
        "kz": 1, "jo": 1, "kw": 1, "mn": 1, "qa": 1, "rs": 1, "sk": 1, "bg": 1,
        "kh": 1, "ec": 1, "bo": 1, "pa": 1, "cr": 1
    ]

    private static let familyByCode: [String: String] = [
        // Nordic crosses
        "dk": "nordic", "fi": "nordic", "is": "nordic", "no": "nordic", "se": "nordic",
        // Gran Colombia (yellow–blue–red horizontal)
        "co": "granColombia", "ec": "granColombia", "ve": "granColombia",
        // Pan-Slavic (white–blue–red)
        "ru": "panSlav", "rs": "panSlav", "sk": "panSlav", "hr": "panSlav",
        // Vertical tricolors
        "fr": "vTricolor", "it": "vTricolor", "ie": "vTricolor", "be": "vTricolor", "ro": "vTricolor",
        // Pan-Arab (red / white / black / green)
        "eg": "arab", "iq": "arab", "jo": "arab", "kw": "arab", "ae": "arab",
        // Red field, white crescent + star
        "tr": "crescentRed", "tn": "crescentRed",
        // Red field with a central symbol
        "cn": "redSymbol", "vn": "redSymbol", "ma": "redSymbol",
        // Red & white bands
        "id": "redWhiteBand", "pl": "redWhiteBand", "sg": "redWhiteBand",
        // Sky-blue & white with a sun
        "ar": "skyBlue", "uy": "skyBlue",
        // Pan-African (red–yellow–green)
        "et": "panAfrican", "gh": "panAfrican", "bo": "panAfrican",
        // Commonwealth blue ensigns (Union Jack canton + stars)
        "au": "ukEnsign", "nz": "ukEnsign"
    ]
}
