import Foundation

/// The built-in option lists.
///
/// A template slot like `<camera angle>` is looked up here by its normalised
/// name. Users can add to or override any of these per-slot, and unknown slot
/// names simply start empty with a prompt to fill them in.
enum SlotCatalog {

    // MARK: - Lookup

    /// Canonical lists, keyed by normalised slot name.
    static let lists: [String: [String]] = [

        // ── People ────────────────────────────────────────────────────────
        "hair color": [
            "jet black", "raven blue-black", "chestnut brown", "ash brown", "honey blonde",
            "platinum blonde", "strawberry blonde", "copper red", "auburn", "ginger",
            "silver white", "salt and pepper", "pastel pink", "bubblegum pink", "lavender",
            "periwinkle", "mint green", "seafoam", "teal", "electric blue",
            "deep violet", "burgundy", "sunset orange", "golden ombré", "split-dyed black and red",
            "rainbow streaked", "iridescent opal", "dark chocolate with caramel highlights",
        ],
        "hair style": [
            "long and loose", "high ponytail", "twin tails", "messy bun", "braided crown",
            "french braid", "space buns", "blunt bob", "chin-length bob with bangs", "pixie cut",
            "undercut", "shoulder-length waves", "beach waves", "tight curls", "afro",
            "box braids", "dreadlocks", "hime cut", "wolf cut", "shaggy layers",
            "slicked back", "side-swept", "half-up half-down", "windswept", "wet and tousled",
        ],
        "eye color": [
            "deep brown", "amber", "hazel", "olive green", "emerald green",
            "sea glass green", "ice blue", "cobalt blue", "steel grey", "slate",
            "violet", "wine red", "gold", "heterochromatic blue and gold", "black",
        ],
        "expression": [
            "a soft smile", "a wide grin", "a smirk", "a quiet, thoughtful look", "wide-eyed wonder",
            "a faraway stare", "eyes closed, content", "laughing", "a weary half-smile", "startled",
            "fierce determination", "gentle melancholy", "mischievous", "serene", "deadpan",
            "blushing", "mid-yawn", "crying softly", "beaming", "unimpressed",
        ],
        "pose": [
            "sitting cross-legged", "sitting on the edge with legs dangling", "lying back on the grass",
            "standing with hands in pockets", "leaning against a wall", "mid-stride, walking away",
            "spinning, skirt flaring", "crouched low", "arms stretched overhead", "hugging their knees",
            "looking back over one shoulder", "hands cupped around a mug", "reaching toward the sky",
            "resting their chin on one hand", "arms folded", "kneeling", "balanced on one foot",
            "curled up asleep", "mid-jump", "riding a bicycle no-handed", "holding an umbrella",
            "seen from behind, facing the horizon", "perched on a railing", "stretching after a nap",
        ],
        "outfit": [
            "an oversized knit sweater", "a school uniform with a pleated skirt", "a sundress",
            "a hooded raincoat", "a denim jacket over a tee", "a silk slip dress",
            "a linen shirt rolled to the elbows", "a puffer coat", "overalls",
            "a yukata", "a hanfu", "a sari", "an embroidered kaftan", "a trench coat",
            "a tracksuit", "a sailor blouse", "a patchwork cardigan", "a wool peacoat",
            "a sheer blouse with a high collar", "a flight suit", "a lab coat",
            "a beaded shawl", "a tailored three-piece suit", "a hand-knitted scarf and mittens",
            "a sleeveless turtleneck", "layered tulle", "a cropped bomber jacket",
        ],
        "fabric": [
            "soft cotton", "raw linen", "heavy wool", "cashmere", "crushed velvet",
            "silk charmeuse", "organza", "tulle", "chiffon", "denim",
            "corduroy", "waxed canvas", "leather", "suede", "shearling",
            "satin", "brocade", "lace", "jacquard", "boucle",
            "ribbed knit", "cable knit", "seersucker", "oilskin", "quilted nylon",
            "handwoven ikat", "raw silk with visible slubs",
        ],
        "accessory": [
            "round wire glasses", "cat-eye glasses", "oversized headphones", "a woven tote bag",
            "a single pearl earring", "a stack of thin bracelets", "a pocket watch on a chain",
            "a wide-brimmed straw hat", "a beret", "a beanie pulled low", "a silk hair ribbon",
            "fingerless gloves", "a camera on a worn leather strap", "a paper lantern",
            "a sprig of dried lavender behind one ear", "mismatched socks", "a locket",
            "a knitted scarf trailing in the wind", "a battered leather satchel", "a parasol",
        ],

        // ── Place ─────────────────────────────────────────────────────────
        "place": [
            "a rooftop above a sleeping city", "an empty train platform", "a sunlit library",
            "a tide pool at low tide", "the edge of a wheat field", "a greenhouse full of ferns",
            "a narrow alley hung with laundry", "a bus stop in the rain", "a lighthouse balcony",
            "a hot spring in the mountains", "a shrine's stone steps", "a pier at dusk",
            "a crowded night market", "a laundromat at 2am", "the top of a hill overlooking the sea",
            "a flooded rice paddy", "a snow-covered bridge", "a bamboo grove",
            "a cathedral of rusting cranes", "an abandoned amusement park", "a riverbank under willows",
            "a cramped bookshop with ladders", "a desert highway rest stop", "a cable car mid-ascent",
            "a canal in a quiet old town", "the roof of a parked car", "a field of windmills",
            "a mossy forest where light falls in shafts", "a crumbling seaside hotel", "an orbital station's window",
        ],
        "background": [
            "a wall of blooming wisteria", "distant mountains fading into haze", "neon signage reflected in puddles",
            "an endless staircase", "scattered cherry blossoms", "a wall of old televisions",
            "telephone wires crossing the sky", "a wheat field bending in the wind", "drifting paper lanterns",
            "a flock of birds turning at once", "bokeh city lights", "falling snow",
            "chalk drawings on wet pavement", "a rusted shipwreck", "fog rolling in low",
        ],
        "time of day": [
            "dawn", "blue hour", "early morning", "mid-morning", "high noon",
            "lazy afternoon", "golden hour", "sunset", "twilight", "dusk",
            "early evening", "deep night", "3am", "just before a storm breaks", "the moment the streetlights flicker on",
        ],
        "weather": [
            "clear and still", "high thin clouds", "overcast and soft", "light drizzle",
            "a steady downpour", "a thunderstorm", "heavy fog", "mist clinging to the ground",
            "falling snow", "a blizzard", "swirling cherry blossom petals", "a dust-laden wind",
            "humid and heavy", "crisp and cold", "the first warm day of spring",
        ],
        "season": ["early spring", "late spring", "high summer", "the end of summer", "early autumn", "deep autumn", "first frost", "midwinter", "the thaw"],

        // ── Look ──────────────────────────────────────────────────────────
        "art style": [
            "90s anime cel animation", "modern anime, crisp lineart", "Studio Ghibli-like painted backgrounds",
            "shoujo manga with screentones", "ukiyo-e woodblock print", "watercolour with bleeding edges",
            "gouache illustration", "oil painting with visible impasto", "charcoal sketch",
            "ink and wash", "children's picture-book illustration", "art nouveau poster",
            "bauhaus geometric", "risograph two-colour print", "lithograph",
            "stained glass", "papercut diorama", "claymation still",
            "low-poly 3D render", "octane-rendered 3D", "pixel art, 32×32",
            "vaporwave", "brutalist collage", "technical blueprint", "soft airbrushed 80s sci-fi paperback cover",
        ],
        "medium": [
            "pencil on paper", "ballpoint pen", "watercolour on cold-press", "acrylic on canvas",
            "oil on board", "digital painting", "vector illustration", "screen print",
            "etching", "woodcut", "pastel on toned paper", "gouache",
            "airbrush", "collage of torn paper", "embroidery on linen", "cyanotype",
        ],
        "lighting": [
            "soft diffused daylight", "hard noon sun with sharp shadows", "golden backlight with lens flare",
            "rim lighting", "a single candle", "cold fluorescent overheads",
            "neon glow from a shopfront", "moonlight through a window", "firelight",
            "the blue wash of a phone screen", "dappled light through leaves", "stage spotlight in darkness",
            "light filtered through rain-streaked glass", "bioluminescent glow", "an open fridge in a dark kitchen",
            "sunbeams through dust", "the flicker of a failing bulb", "high-key and almost shadowless",
            "low-key, mostly silhouette", "caustic light reflected off water",
        ],
        "color palette": [
            "warm sepia and cream", "muted sage and clay", "soft pastel pinks and blues",
            "high-contrast black, white and a single red", "teal and orange", "dusty rose and gold",
            "midnight blue and silver", "autumnal rust, ochre and olive", "mint, lemon and lilac",
            "monochrome indigo", "bleached desert neutrals", "deep jewel tones",
            "neon magenta and cyan on black", "faded 70s film colours", "oxblood and brass",
            "glacial whites and pale blues", "moss, bark and mushroom", "candy-bright primaries",
            "greyscale with a single gold accent", "cherry blossom pink against grey concrete",
        ],
        "texture": [
            "visible canvas weave", "halftone dots", "film grain", "paper fibre",
            "crosshatching", "dry brush streaks", "watercolour granulation", "scanned photocopy artefacts",
            "chromatic aberration", "soft bloom", "scratched film emulsion", "glossy and smooth",
        ],
        "material": [
            "weathered oak", "hammered copper", "sea glass", "unglazed ceramic",
            "brushed steel", "cracked porcelain", "woven rattan", "frosted acrylic",
            "oxidised brass", "river stone", "resin with suspended flowers", "polished obsidian",
            "raw concrete", "mother of pearl", "rusted iron", "handmade paper",
        ],

        // ── Camera ────────────────────────────────────────────────────────
        "camera angle": [
            "eye level", "low angle looking up", "high angle looking down", "a bird's-eye view",
            "a worm's-eye view", "dutch tilt", "over the shoulder", "a three-quarter view",
            "straight-on profile", "shot from behind", "reflected in a mirror", "framed through a doorway",
            "seen through a rain-covered window", "from inside looking out", "a top-down flat lay",
        ],
        "shot type": [
            "extreme close-up", "close-up", "a tight portrait crop", "medium shot",
            "a cowboy shot", "full body", "a wide establishing shot", "an extreme wide shot",
            "a two-shot", "an over-the-shoulder shot", "a macro detail", "a long lens compression shot",
        ],
        "lens": [
            "14mm ultra-wide", "24mm wide", "35mm", "50mm", "85mm portrait",
            "135mm telephoto", "200mm compressed", "a macro lens", "a tilt-shift lens",
            "a fisheye", "an anamorphic lens with oval bokeh", "a vintage lens with soft corners",
        ],
        "composition": [
            "centred and symmetrical", "rule of thirds", "golden spiral", "a strong leading diagonal",
            "heavy negative space", "tightly framed and claustrophobic", "layered foreground, midground and background",
            "framed by an arch", "a reflection doubling the subject", "silhouetted against the light",
            "the subject small in a vast landscape", "radial symmetry",
        ],
        "film stock": [
            "Portra 400", "Ektachrome", "Velvia, oversaturated", "Tri-X pushed to 1600",
            "Ilford HP5", "expired film with colour shifts", "Polaroid SX-70",
            "cross-processed slide film", "cinestill with halated highlights", "16mm reversal stock",
        ],

        // ── Feel ──────────────────────────────────────────────────────────
        "mood": [
            "wistful", "serene", "lonely but not sad", "quietly hopeful", "nostalgic",
            "dreamlike", "uneasy", "tender", "triumphant", "melancholy",
            "cosy and safe", "restless", "reverent", "playful", "bittersweet",
            "charged, like before a storm", "weightless", "suspended in time", "defiant", "exhausted and relieved",
        ],
        "genre": [
            "slice of life", "magical realism", "cyberpunk", "solarpunk", "cottagecore",
            "dark academia", "space opera", "high fantasy", "folk horror", "noir",
            "post-apocalyptic but green", "steampunk", "mythic", "retrofuturist", "ghost story",
        ],
        "era": [
            "the late Bronze Age", "Heian-era Japan", "Edo-period Japan", "Renaissance Florence",
            "Victorian London", "the Belle Époque", "the 1920s", "the 1950s",
            "the 1970s", "the late 1980s", "the Y2K era", "the near future",
            "a hundred years from now", "a far future that forgot its own history",
        ],

        // ── Things ────────────────────────────────────────────────────────
        "creature": [
            "a nine-tailed fox", "a moss-covered golem", "a paper crane come to life", "a deep-sea leviathan",
            "a hummingbird-sized dragon", "a koi the size of a bus", "a spirit made of lantern light",
            "a many-eyed deer", "a clockwork owl", "a shapeshifting cat", "a cloud whale",
            "a mushroom familiar", "a wolf with constellations in its fur", "a stone-shelled tortoise carrying a forest",
        ],
        "animal": [
            "a tabby cat", "a black cat", "a shiba inu", "a crow", "a heron",
            "a red fox", "a hare", "a snow leopard", "a barn owl", "a goat",
            "a hummingbird", "a fat carp", "a dragonfly", "a tortoise", "a flock of sparrows",
        ],
        "flower": [
            "wisteria", "cherry blossom", "hydrangea", "peony", "camellia",
            "cosmos", "lupine", "foxglove", "sunflower", "chrysanthemum",
            "lily of the valley", "jasmine", "poppy", "iris", "forget-me-not",
            "wild rose", "lotus", "dandelion gone to seed",
        ],
        "food": [
            "a bowl of ramen", "a stack of pancakes", "melon pan", "a sliced peach",
            "dumplings in a bamboo steamer", "shaved ice with syrup", "a bento box",
            "a loaf of bread torn open", "mochi on a stick", "a toasted sandwich",
            "a pot of stew", "strawberries in a chipped bowl", "taiyaki", "a tin of sardines", "cold soba",
        ],
        "drink": ["green tea in a chipped cup", "iced coffee sweating in the heat", "hot cocoa with melting marshmallows", "a melon soda float", "mulled wine", "cold barley tea", "a glass bottle of milk", "sake in a ceramic flask"],
        "vehicle": [
            "a rusting bicycle", "a single-carriage train", "a wooden rowboat", "a tram",
            "a cargo airship", "a battered pickup truck", "a scooter with a crate strapped on",
            "a paper boat", "a sail-powered ice sledge", "a one-person submarine",
            "a hot air balloon", "an overnight ferry", "a mech with a cracked canopy",
        ],
        "profession": [
            "a lighthouse keeper", "a cartographer", "a travelling bookbinder", "a beekeeper",
            "a radio operator", "a night baker", "a clockmaker", "a botanist",
            "a stage magician past their prime", "a deep-sea welder", "an orchard keeper",
            "a train conductor", "a ferry pilot", "a street musician", "an archivist of lost films",
        ],
        "fantasy class": [
            "a hedge witch", "a storm cleric", "a knife-fighting rogue", "an oath-bound paladin",
            "a bone druid", "a clockwork artificer", "a dream-walking bard", "a ranger with no arrows left",
            "a tide-sworn sorcerer", "a monk of the open road", "a cartomancer", "a grave-tender",
        ],
        "material detail": [
            "intricate gold filigree", "hand-stitched seams", "chipped paint",
            "visible brush strokes", "water stains", "patched and re-patched cloth",
            "frost crystals", "spider silk", "peeling wallpaper", "sun-bleached edges",
        ],
    ]

    /// Alternative names people naturally type, mapped to canonical keys.
    static let synonyms: [String: String] = [
        "haircolour": "hair color", "hair colour": "hair color", "hair": "hair color",
        "hairstyle": "hair style", "hair cut": "hair style", "haircut": "hair style",
        "eyecolour": "eye color", "eye colour": "eye color", "eyes": "eye color",
        "clothing": "outfit", "clothes": "outfit", "cloth": "fabric", "clothing material": "fabric",
        "textile": "fabric", "garment": "outfit", "wardrobe": "outfit", "costume": "outfit",
        "location": "place", "setting": "place", "scene": "place", "environment": "place", "where": "place",
        "palette": "color palette", "colour palette": "color palette", "colors": "color palette",
        "colours": "color palette", "color scheme": "color palette", "colorway": "color palette",
        "style": "art style", "artstyle": "art style", "aesthetic": "art style", "illustration style": "art style",
        "angle": "camera angle", "camera": "camera angle", "view": "camera angle", "perspective": "camera angle",
        "shot": "shot type", "framing": "shot type", "crop": "shot type",
        "light": "lighting", "lights": "lighting", "illumination": "lighting",
        "feeling": "mood", "emotion": "mood", "tone": "mood", "atmosphere": "mood", "vibe": "mood",
        "face": "expression", "facial expression": "expression", "look": "expression",
        "posture": "pose", "position": "pose", "action": "pose", "doing": "pose",
        "time": "time of day", "hour": "time of day", "tod": "time of day",
        "period": "era", "year": "era", "decade": "era", "epoch": "era",
        "monster": "creature", "beast": "creature", "animal companion": "animal", "pet": "animal",
        "plant": "flower", "flowers": "flower", "bloom": "flower",
        "meal": "food", "dish": "food", "snack": "food",
        "beverage": "drink", "transport": "vehicle", "ride": "vehicle",
        "job": "profession", "occupation": "profession", "work": "profession",
        "class": "fantasy class", "archetype": "fantasy class", "role": "fantasy class",
        "film": "film stock", "stock": "film stock", "camera film": "film stock",
        "focal length": "lens", "optics": "lens",
        "surface": "texture", "finish": "texture", "substance": "material",
        "weather conditions": "weather", "climate": "weather", "sky": "weather",
        "backdrop": "background", "behind": "background",
        "layout": "composition", "frame": "composition",
    ]

    /// Normalises a raw slot name for lookup: lowercase, trimmed, inner
    /// whitespace collapsed, and underscores/hyphens treated as spaces.
    static func normalize(_ raw: String) -> String {
        let swapped = raw.replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
        let parts = swapped.lowercased().split(whereSeparator: { $0.isWhitespace })
        return parts.joined(separator: " ")
    }

    /// The canonical key a slot name resolves to, if any.
    static func canonicalKey(for raw: String) -> String? {
        let key = normalize(raw)
        if lists[key] != nil { return key }
        if let mapped = synonyms[key], lists[mapped] != nil { return mapped }
        // Try a singular form: "places" -> "place".
        if key.hasSuffix("s") {
            let singular = String(key.dropLast())
            if lists[singular] != nil { return singular }
            if let mapped = synonyms[singular], lists[mapped] != nil { return mapped }
        }
        return nil
    }

    /// Built-in options for a slot name, or an empty array when unrecognised.
    static func options(for raw: String) -> [String] {
        guard let key = canonicalKey(for: raw) else { return [] }
        return lists[key] ?? []
    }

    /// Every canonical slot name, for the "insert a slot" picker.
    static var allKeys: [String] { lists.keys.sorted() }

    /// Total number of built-in options, shown in Settings as a flex.
    static var totalOptionCount: Int { lists.values.reduce(0) { $0 + $1.count } }
}
