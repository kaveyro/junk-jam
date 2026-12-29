class_name Look
# How a figure looks: a plain dictionary of small numbers. Saved locally, sent to everybody, never trusted.
# The order of these lists is the format: only append. [id, English, German]
const BODY := [["potato", "Potato", "Kartoffel"], ["toaster", "Toaster", "Toaster"], ["sock", "Lost Sock", "Einzelsocke"], ["duck", "Rubber Duck", "Quietscheente"], ["cactus", "Cactus", "Kaktus"], ["bulb", "Bright Idea", "Glühbirne"], ["teapot", "Teapot", "Teekanne"], ["boot", "Old Boot", "Alter Stiefel"],
	["cone", "Traffic Cone", "Verkehrshütchen"], ["gnome", "Garden Gnome", "Gartenzwerg"], ["clock", "Alarm Clock", "Wecker"], ["cheese", "Cheese", "Käse"], ["pickle", "Pickle", "Gewürzgurke"], ["can", "Can of Peas", "Erbsendose"], ["plunger", "Plunger", "Pömpel"], ["lamp", "Granny's Lamp", "Omas Lampe"],
	["bin", "Dustbin", "Mülltonne"], ["watercan", "Watering Can", "Gießkanne"], ["glove", "Rubber Glove", "Putzhandschuh"], ["bread", "Buttered Bread", "Butterbrot"], ["pillow", "Pillow", "Sofakissen"], ["tv", "Old Telly", "Röhrenfernseher"], ["mug", "Mug of Cocoa", "Kakaobecher"], ["disco", "Disco Ball", "Discokugel"],
	["mop", "Mop", "Wischmopp"], ["cassette", "Cassette", "Kassette"], ["egg", "Breakfast Egg", "Frühstücksei"], ["roll", "Last Roll", "Letzte Rolle"], ["pig", "Piggy Bank", "Sparschwein"], ["jam", "Jam Jar", "Marmelade"], ["doll", "Nesting Doll", "Steckpuppe"], ["chicken", "Rubber Chicken", "Gummihuhn"]]
const PATTERN := [["plain", "Plain", "Einfarbig"], ["stripes", "Sailor", "Ringel"], ["pin", "Pinstripes", "Nadelstreifen"], ["dots", "Polka Dots", "Punkte"], ["zigzag", "Zigzag", "Zickzack"], ["checks", "Picnic", "Picknickdecke"], ["stars", "Stars", "Sterne"], ["hearts", "Hearts", "Herzen"],
	["splash", "Paint Accident", "Malunfall"], ["cow", "Cow", "Kuh"], ["candy", "Candy Cane", "Zuckerstange"], ["plaid", "Lumberjack", "Holzfäller"], ["dip", "Dipped", "Eingetunkt"]]
const EYES := [["round", "Googly", "Kulleraugen"], ["odd", "Odd Pair", "Ungleiches Paar"], ["sleepy", "Sleepy", "Verschlafen"], ["grumpy", "Grumpy", "Grantig"], ["lash", "Lashes", "Klimperwimpern"], ["glasses", "Glasses", "Brille"], ["monocle", "Monocle", "Monokel"], ["star", "Starstruck", "Sternchenaugen"],
	["heart", "In Love", "Verknallt"], ["cat", "Cat", "Katze"], ["goat", "Goat", "Ziege"], ["spiral", "Dizzy", "Hypnotisiert"], ["tiny", "Shocked", "Geschockt"], ["one", "Cyclops", "Zyklop"], ["three", "Three Is Better", "Drei sind besser"], ["tired", "Monday", "Montagmorgen"]]
const MOUTH := [["smile", "Smile", "Lächeln"], ["grin", "Big Grin", "Breites Grinsen"], ["buck", "Buck Teeth", "Hasenzähne"], ["oh", "Oh!", "Oh!"], ["stache", "Moustache", "Schnurrbart"], ["tongue", "Nyah!", "Ätsch!"], ["lips", "Kissy Lips", "Kussmund"], ["fangs", "Fangs", "Vampirzähne"], ["wobbly", "Wobbly", "Schlotterlippe"], ["teeth", "Missing Tooth", "Zahnlücke"], ["frown", "Bad Mood", "Miese Laune"], ["", "None", "Keiner"]]
const HANDS := [["ball", "Dots", "Punkte"], ["glove", "Cartoon Gloves", "Weiße Handschuhe"], ["box", "Boxing Gloves", "Boxhandschuhe"], ["fork", "Cutlery", "Besteck"], ["claw", "Crab Claws", "Krebsscheren"], ["foam", "Foam Fingers", "Schaumstofffinger"], ["mitt", "Oven Mitts", "Topfhandschuhe"], ["paw", "Paws", "Pfoten"]]
const FEET := [["ball", "Pebbles", "Kiesel"], ["sneaker", "Sneakers", "Turnschuhe"], ["boot", "Wellies", "Gummistiefel"], ["duck", "Duck Feet", "Entenfüße"], ["skate", "Roller Skates", "Rollschuhe"], ["bunny", "Bunny Slippers", "Hasenpuschen"], ["spring", "Springs", "Sprungfedern"], ["clown", "Clown Shoes", "Clownsschuhe"], ["bare", "Barefoot", "Barfuß"]]
const HAT := [["", "None", "Keiner"], ["top", "Top Hat", "Zylinder"], ["party", "Party Hat", "Partyhut"], ["crown", "Crown", "Krone"], ["prop", "Propeller Cap", "Propellermütze"], ["pot", "Cooking Pot", "Kochtopf"], ["egg", "Fried Egg", "Spiegelei"], ["paper", "Newspaper Hat", "Zeitungshut"], ["beanie", "Bobble Hat", "Bommelmütze"], ["cowboy", "Cowboy Hat", "Cowboyhut"], ["chef", "Chef's Hat", "Kochmütze"],
	["viking", "Viking Helmet", "Wikingerhelm"], ["sprout", "Flower", "Blümchen"], ["umbrella", "Cocktail Umbrella", "Cocktailschirm"], ["halo", "Halo", "Heiligenschein"], ["banana", "Banana Peel", "Bananenschale"], ["bow", "Bow", "Schleife"], ["duckling", "Birthday Duckling", "Geburtstagsküken"], ["cake", "Birthday Cake", "Geburtstagstorte"], ["antenna", "Feelers", "Fühler"], ["cone", "Traffic Cone", "Hütchen"]]
const BACK := [["", "None", "Nichts"], ["key", "Wind-up Key", "Aufziehschlüssel"], ["wings", "Angel Wings", "Engelsflügel"], ["bat", "Bat Wings", "Fledermausflügel"], ["pack", "Backpack", "Rucksack"], ["cape", "Cape", "Umhang"], ["rocket", "Rockets", "Raketen"], ["fish", "Fish Bones", "Fischgräte"], ["balloon", "Balloon", "Luftballon"], ["cutlery", "Crossed Cutlery", "Gekreuztes Besteck"], ["battery", "Battery", "Batterie"], ["snail", "Snail Shell", "Schneckenhaus"], ["guitar", "Guitar", "Gitarre"], ["tag", "Price Tag", "Preisschild"], ["flag", "Your Own Flag", "Eigene Fahne"]]
const CHEER := [["jump", "Jump for Joy", "Freudensprung"], ["spin", "Whirl", "Kreisel"], ["disco", "Disco Fever", "Discofieber"], ["flex", "Muscles", "Muskeln"], ["robot", "Robot", "Roboter"], ["bang", "Headbanger", "Headbanger"], ["hands", "Handstand", "Handstand"], ["floss", "Hip Swing", "Hüftschwung"], ["guitar", "Air Guitar", "Luftgitarre"], ["bow", "Thank You, Thank You", "Danke, danke"]]
const COLORS := [Color("#fff6e4"), Color("#2b2430"), Color("#ee4b3a"), Color("#ff8a2a"), Color("#f7c325"), Color("#a7d13c"), Color("#2e9a57"), Color("#1f8a83"), Color("#4cc9e0"), Color("#2f6fe0"), Color("#5a3fb0"), Color("#b06be8"), Color("#ff7fb6"), Color("#a5304f"), Color("#8a5a35"), Color("#a7a3ab")]
const KEYS := {"body": 32, "c1": 16, "c2": 16, "pattern": 13, "eyes": 16, "mouth": 12, "hands": 8, "feet": 9, "hat": 21, "back": 15, "cheer": 10}      # key -> how many choices
const LISTS := {"body": BODY, "pattern": PATTERN, "eyes": EYES, "mouth": MOUTH, "hands": HANDS, "feet": FEET, "hat": HAT, "back": BACK, "cheer": CHEER}
const TITLE := {"body": ["Junk", "Krempel"], "c1": ["Colour 1", "Farbe 1"], "c2": ["Colour 2", "Farbe 2"], "pattern": ["Pattern", "Muster"], "eyes": ["Eyes", "Augen"], "mouth": ["Mouth", "Mund"], "hands": ["Hands", "Hände"], "feet": ["Feet", "Füße"], "hat": ["Head", "Kopf"], "back": ["Back", "Rücken"], "cheer": ["Victory dance", "Siegestanz"]}
const PAIRS := [[0, 2], [4, 9], [2, 0], [8, 12], [5, 10], [3, 7], [12, 0], [1, 4], [7, 4], [10, 5], [0, 9], [13, 4], [6, 0], [9, 3], [11, 5], [14, 0], [4, 1], [8, 13], [0, 6], [2, 8]]      # colours that like each other

static func clean(x: Variant) -> Dictionary:      # whatever arrives becomes a valid look
	var d := {}
	for k: String in KEYS:
		var v: Variant = x.get(k, 0) if x is Dictionary else 0
		d[k] = clampi(int(v), 0, KEYS[k] - 1) if v is int or v is float and is_finite(v) and absf(v) < 1000.0 else 0
	if x is Dictionary and x.get("art") is String and x.art.length() in range(4, 2900): d["art"] = x.art      # the painted flag, see Paint.pack
	return d

static func random(r: RandomNumberGenerator = null) -> Dictionary:      # nonsense with taste
	var n := func(k: int) -> int: return r.randi() % k if r else randi() % k
	var d := {}
	for k: String in KEYS: d[k] = n.call(KEYS[k])
	var p: Array = PAIRS[n.call(PAIRS.size())]; d.c1 = p[0]; d.c2 = p[1]
	if n.call(10) < 3: d.pattern = 0
	if n.call(10) < 3: d.eyes = n.call(2)
	if n.call(10) < 2: d.hat = 0
	if n.call(10) < 5: d.back = 0
	if d.mouth == 11: d.mouth = 1
	return d

static func id(k: String, i: int) -> String: return LISTS[k][i][0]
static func title(k: String, i: int) -> String: return L.t(LISTS[k][i][1], LISTS[k][i][2]) if LISTS.has(k) else str(i + 1)
static func again(old: Dictionary) -> Dictionary:      # a new random look keeps the painted flag
	var d := random()
	if old.has("art"):
		d["art"] = old.art
		if old.back == FLAG: d.back = FLAG
	return d
const FLAG := 14
