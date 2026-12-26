class_name Items
## Předměty v obchodě. Vše [S], schváleno 26. 12. 2026 v balanc-hry.md.

const SELL := 0.6                    ## část ceny, kterou vrátí prodej
const SLOTS := 6
const POTION_STACK := 5
const POTION_HEAL := 120.0
const POTION_TIME := 12.0
const CRIT_POWER := 1.75

const KINDS := {
	"magic": "Magické", "speed": "Útočné", "crit": "Kritické", "damage": "Damage", "health": "Health", "armor": "Armor",
	"resist": "Magic resist", "tank": "Tank", "pierce": "Magická penetrace", "support": "Support", "boots": "Boty a lektvary",
}
const KIND_COLOR := {
	"magic": Color(0.65, 0.4, 1.0), "speed": Color(0.4, 0.95, 0.9), "crit": Color(1.0, 0.3, 0.35), "damage": Color(1.0, 0.6, 0.25),
	"health": Color(0.95, 0.25, 0.3), "armor": Color(0.85, 0.65, 0.4), "resist": Color(0.4, 0.6, 1.0), "tank": Color(0.7, 0.75, 0.85),
	"pierce": Color(0.95, 0.45, 0.95), "support": Color(0.45, 1.0, 0.6), "boots": Color(0.8, 0.7, 0.55),
}

## Účinky: ability, rate, move, crit, lifesteal, spellsteal, crit_less, reflect, armor_pierce,
## resist_part jsou podíly; ostatní jsou body.
const ALL := {
	"stripek": {"name": "Střípek hmoty", "kind": "magic", "price": 400, "ability": 0.08},
	"ozvena": {"name": "Ozvěna Caela", "kind": "magic", "price": 2600, "from": "stripek", "ability": 0.30, "haste": 0.10},
	"srdce-hvezdy": {"name": "Srdce hvězdy", "kind": "magic", "price": 2900, "from": "stripek", "ability": 0.38, "spellsteal": 0.10},
	"ostri": {"name": "Lehké ostří", "kind": "speed", "price": 400, "rate": 0.10},
	"dech": {"name": "Dech Větrné brány", "kind": "speed", "price": 2500, "from": "ostri", "rate": 0.40, "move": 0.05},
	"rozparac": {"name": "Rozpárač", "kind": "speed", "price": 2700, "from": "ostri", "rate": 0.25, "bite": 0.03},
	"ostry-stripek": {"name": "Ostrý střípek", "kind": "crit", "price": 500, "crit": 0.08},
	"kolo": {"name": "Kolo osudu", "kind": "crit", "price": 2600, "from": "ostry-stripek", "crit": 0.25, "rate": 0.20},
	"rozsudek": {"name": "Rudý rozsudek", "kind": "crit", "price": 3000, "from": "ostry-stripek", "crit": 0.25, "attack": 30.0, "crit_power": 0.25},
	"hrot": {"name": "Kovaný hrot", "kind": "damage", "price": 400, "attack": 10.0},
	"prorazec": {"name": "Prorážeč", "kind": "damage", "price": 2700, "from": "hrot", "attack": 35.0, "armor_pierce": 0.25},
	"hnev": {"name": "Kovářův hněv", "kind": "damage", "price": 2800, "from": "hrot", "attack": 55.0, "lifesteal": 0.12},
	"krystal": {"name": "Rudý krystal", "kind": "health", "price": 400, "hp": 130.0},
	"srdce-haje": {"name": "Srdce háje", "kind": "health", "price": 2500, "from": "krystal", "hp": 550.0, "rest_heal": 0.01},
	"kamenne-jadro": {"name": "Kamenné jádro", "kind": "health", "price": 2700, "from": "krystal", "hp": 750.0},
	"plat": {"name": "Železný plát", "kind": "armor", "price": 350, "armor": 15.0},
	"hradba": {"name": "Hradba Popelova", "kind": "armor", "price": 2400, "from": "plat", "armor": 60.0, "hp": 200.0},
	"krunyr": {"name": "Trnový krunýř", "kind": "armor", "price": 2600, "from": "plat", "armor": 50.0, "crit_less": 0.25, "reflect": 0.15},
	"plast": {"name": "Tichý plášť", "kind": "resist", "price": 350, "resist": 15.0},
	"zavoj": {"name": "Závoj ticha", "kind": "resist", "price": 2400, "from": "plast", "resist": 60.0, "hp": 200.0},
	"stit": {"name": "Štít prázdnoty", "kind": "resist", "price": 2700, "from": "plast", "resist": 50.0, "hp": 250.0, "ward": 40.0},
	"odznak": {"name": "Strážný odznak", "kind": "tank", "price": 600, "hp": 80.0, "armor": 8.0, "resist": 8.0},
	"kotva": {"name": "Kotva tíhy", "kind": "tank", "price": 2700, "from": "odznak", "hp": 300.0, "armor": 25.0, "resist": 25.0, "drag": 0.10},
	"pevnost": {"name": "Pevnost", "kind": "tank", "price": 2900, "from": "odznak", "hp": 400.0, "armor": 35.0, "resist": 35.0},
	"tenky-hrot": {"name": "Tenký hrot", "kind": "pierce", "price": 500, "resist_flat": 8.0},
	"lovec": {"name": "Lovec štítů", "kind": "pierce", "price": 2300, "from": "tenky-hrot", "ability": 0.20, "resist_flat": 15.0},
	"klic": {"name": "Klíč prázdnoty", "kind": "pierce", "price": 2800, "from": "tenky-hrot", "ability": 0.20, "resist_part": 0.35},
	"mesec": {"name": "Měšec poutníka", "kind": "support", "price": 400, "hp": 50.0, "coins": 1.0},
	"roh": {"name": "Roh stáda", "kind": "support", "price": 2100, "from": "mesec", "hp": 200.0, "coins": 1.0, "aura": "guard"},
	"svetlo": {"name": "Světlo Solvarisu", "kind": "support", "price": 2200, "from": "mesec", "hp": 200.0, "coins": 1.0, "aura": "power"},
	"boty": {"name": "Boty", "kind": "boots", "price": 300, "speed": 25.0},
	"boty-vetru": {"name": "Boty větru", "kind": "boots", "price": 900, "from": "boty", "speed": 55.0},
	"kovane-boty": {"name": "Kované boty", "kind": "boots", "price": 1000, "from": "boty", "speed": 40.0, "armor": 20.0},
	"boty-ticha": {"name": "Boty ticha", "kind": "boots", "price": 1000, "from": "boty", "speed": 40.0, "resist": 20.0},
	"lektvar": {"name": "Lektvar", "kind": "boots", "price": 50},
}

const LABELS := {
	"attack": "Útok +%d", "hp": "Životy +%d", "armor": "Armor +%d", "resist": "Magic resist +%d", "speed": "Rychlost +%d",
	"ability": "Schopnosti +%d %% poškození", "rate": "Rychlost útoku +%d %%", "move": "Rychlost pohybu +%d %%", "crit": "Kritický zásah +%d %%",
	"haste": "Schopnosti se obnovují o %d %% rychleji", "spellsteal": "%d %% poškození schopností se ti vrátí jako životy",
	"lifesteal": "%d %% poškození útoků se ti vrátí jako životy", "bite": "Každý útok ubere hrdinovi navíc %d %% aktuálních životů",
	"rest_heal": "Mimo boj léčí %d %% životů za sekundu", "crit_less": "Kritické zásahy do tebe jsou o %d %% slabší",
	"reflect": "Vrací %d %% poškození útoků", "armor_pierce": "Ignoruje %d %% armoru", "resist_part": "Ignoruje %d %% magic resistu",
	"resist_flat": "Ignoruje %d magic resistu", "drag": "Soupeři do 350 kolem jsou o %d %% pomalejší",
}
const POINTS := ["attack", "hp", "armor", "resist", "speed", "resist_flat"]
const AURA_RADIUS := 800.0
const AURA_MOVE := 0.05
const AURA_GUARD := 10.0
const AURA_POWER := 0.06
const DRAG_RADIUS := 350.0


static func describe(id: String) -> Array[String]:
	var out: Array[String] = []
	var d: Dictionary = ALL[id]
	for key: String in LABELS:
		if d.has(key):
			out.append(LABELS[key] % roundi(d[key] if key in POINTS else d[key] * 100.0))
	if d.has("crit_power"):
		out.append("Kritický zásah dá 200 % místo 175 %")
	if d.has("ward"):
		out.append("Jednou za 40 s zruší jednu schopnost soupeře")
	if d.has("coins"):
		out.append("Z minionů poblíž padají mince, sebereš je tím, že přes ně přejdeš")
	if d.get("aura") == "guard":
		out.append("Spojenci do 800 mají +5 % rychlost pohybu, +10 armor a +10 magic resist")
	elif d.get("aura") == "power":
		out.append("Spojenci do 800 mají +6 % poškození")
	if id == "lektvar":
		out.append("Vyléčí 120 životů za 12 s. Na jedno místo se jich vejde 5.")
	return out


static func is_big(id: String) -> bool:
	return ALL[id].has("from")


## Cena po odečtení základního předmětu, který už hrdina má.
static func cost(id: String, owned: Array) -> int:
	var d: Dictionary = ALL[id]
	var base: String = d.get("from", "")
	return d["price"] - (ALL[base]["price"] if base in owned else 0)


## Proč předmět nejde koupit, nebo prázdný text.
static func problem(id: String, owned: Array, potions: int, gold: float) -> String:
	var d: Dictionary = ALL[id]
	if is_big(id) and id in owned:
		return "Tenhle předmět už máš"
	var uses: bool = d.get("from", "") in owned
	if d["kind"] == "boots" and id != "lektvar" and not uses:
		for o: String in owned:
			if o != "lektvar" and ALL[o]["kind"] == "boots":
				return "Můžeš mít jen jedny boty"
	if id == "lektvar" and "lektvar" in owned:
		if potions >= POTION_STACK:
			return "Víc lektvarů neuneseš"
	elif owned.size() >= SLOTS and not uses:
		return "Nemáš volné místo"
	if gold < cost(id, owned):
		return "Chybí ti %d zlata" % ceili(cost(id, owned) - gold)
	return ""


static func sum(owned: Array, key: String) -> float:
	var out := 0.0
	for id: String in owned:
		out += ALL[id].get(key, 0.0)
	return out
