class_name HeroData
## Všech sedmnáct hrdinů: základní hodnoty a čísla schopností.
## [S] = schváleno v balanc-hry.md, [N] = návrh v hra/navrh-cisel-hrdinu.md.
## Dvojice čísel platí pro nejnižší a nejvyšší stupeň schopnosti.
## aim: jak se schopnost míří (line, circle, cone, dash, self, ally, foe).
## use: k čemu ji používají počítačem řízení hráči.

const BY_ROLE := {
	"Toplaner": ["bastin", "gromar", "brenna"],
	"Jungler": ["kiril", "taron", "murgan"],
	"Midlaner": ["dark-horn", "naela", "ishara", "nymera"],
	"AD carry": ["vandal", "saimon", "liora"],
	"Support": ["ramona", "dexa", "orsek", "rosnar"],
}

## Fáze zápasu, ve které je hrdina silný: od úrovně, do úrovně, bonus k poškození.
const PHASES := {                     # [S]
	"early": [1, 6, 0.06, "začátek zápasu"],
	"mid": [7, 12, 0.06, "střed zápasu"],
	"late": [13, 18, 0.12, "konec zápasu"],
}

const HEROES := {
	"dark-horn": {
		"name": "Dark Horn", "role": "Midlaner", "title": "Arcimág pohlcený stínem", "phase": "mid",
		"play": "Mág na dálku. Má velké poškození, ale málo životů.",
		"hp": 540.0, "hp_level": 95.0, "attack": 50.0, "attack_level": 3.0, "speed": 330.0, "range": 550.0,  # [S]
		"period": 1.5, "windup": 0.28, "shot": 1500.0, "regen": 2.0, "regen_level": 0.2,                      # [S]
		"radius": 55.0, "height": 2.75, "color": Color(0.55, 0.3, 1.0),
		"items": ["ozvena", "boty-ticha", "srdce-hvezdy", "klic", "lovec", "zavoj"],
		"P": {"name": "Dvojí proud", "text": "Modrá zasažené soupeře označí a červená značku odpálí, což přidá poškození.",
			"time": 4.0, "base": 30.0, "level": 5.0},                                                            # [S]
		"Q": {"name": "Rudý výboj", "text": "Výboj z pravé ruky zraní prvního soupeře v cestě a odpálí na něm modrou značku.",
			"aim": "line", "use": "hit", "icon": "bolt", "color": Color(1.0, 0.25, 0.32),
			"damage": [80.0, 260.0], "cooldown": [6.0, 4.0], "range": 1000.0, "width": 65.0, "speed": 1900.0, "cast": 0.22},  # [S]
		"W": {"name": "Modrá tíha", "text": "Pole těžké gravitace zraňuje, zpomaluje a označuje soupeře.",
			"aim": "circle", "use": "hit", "icon": "vortex", "color": Color(0.3, 0.62, 1.0),
			"damage": [60.0, 220.0], "cooldown": [11.0, 9.0], "slow": [0.25, 0.45],                              # [S]
			"range": 850.0, "radius": 240.0, "delay": 0.35, "duration": 2.0, "ticks": 4, "cast": 0.2},           # [S]
		"E": {"name": "Pohlcení", "text": "Stíny tě na chvíli skryjí a přenesou o kus dál. Přitom tě nejde zasáhnout.",
			"aim": "dash", "use": "away", "icon": "dash", "color": Color(0.55, 0.35, 0.9),
			"cooldown": [20.0, 14.0], "range": 500.0, "hidden": 0.45, "cast": 0.0},                              # [S]
		"R": {"name": "Hladové zatmění", "text": "Temná koule 3 s pohlcuje soupeřovy střely a kouzelná pole a soupeře zpomaluje. Pak vybuchne tím silněji, čím víc snědla.",
			"aim": "circle", "use": "ult", "icon": "eclipse", "color": Color(0.85, 0.5, 1.0),
			"damage": [180.0, 400.0], "most": [250.0, 450.0], "part": 0.6, "slow": 0.3, "duration": 3.0, "cooldown": [120.0, 80.0],
			"range": 900.0, "radius": 400.0,                                                                       # [S]
			"cast": 0.3},                                                                                          # [N]
	},
	"naela": {
		"name": "Naela", "role": "Midlaner", "title": "Vládkyně padající vody", "phase": "early",
		"play": "Mágyně, která soupeře vyhodí do vzduchu a jednoho umí stáhnout do hlubiny.",
		"hp": 530.0, "hp_level": 93.0, "attack": 50.0, "attack_level": 3.0, "speed": 330.0, "range": 550.0,  # [N]
		"period": 1.5, "windup": 0.28, "shot": 1500.0, "regen": 2.0, "regen_level": 0.2,                      # [N]
		"radius": 55.0, "height": 2.3, "color": Color(0.25, 0.75, 1.0),
		"items": ["ozvena", "boty-ticha", "srdce-hvezdy", "lovec", "klic", "srdce-haje"],
		"P": {"name": "Vzestup", "text": "Každá třetí schopnost je silnější.", "every": 3, "bonus": 0.35},    # [N]
		"Q": {"name": "Vodní kopí", "text": "Kopí z vody zasáhne první dva soupeře v cestě.",
			"aim": "line", "use": "hit", "icon": "spear", "color": Color(0.35, 0.8, 1.0),
			"damage": [75.0, 245.0], "cooldown": [6.5, 4.5], "range": 950.0, "width": 60.0, "speed": 1800.0, "cast": 0.22},   # [N]
		"W": {"name": "Stoupající proud", "text": "Voda vytryskne ze země a vyhodí soupeře do vzduchu.",
			"aim": "circle", "use": "hit", "icon": "geyser", "color": Color(0.45, 0.9, 1.0),
			"damage": [65.0, 215.0], "cooldown": [14.0, 11.0], "air": [0.7, 1.1], "range": 850.0, "radius": 190.0, "delay": 0.6, "cast": 0.2},  # [N]
		"E": {"name": "Vír", "text": "Vodní vír tě přenese o kus dál.",
			"aim": "dash", "use": "away", "icon": "dash", "color": Color(0.3, 0.6, 0.95),
			"cooldown": [18.0, 13.0], "range": 450.0, "speed": 1300.0, "cast": 0.0},                             # [N]
		"R": {"name": "Utopení", "text": "Stáhne jednoho soupeře do hlubiny. Po tu dobu jste tam jen vy dva a nikdo jiný do souboje nemůže zasáhnout.",
			"aim": "foe", "use": "ult", "icon": "depth", "color": Color(0.2, 0.45, 1.0),
			"damage": [220.0, 420.0], "cooldown": [120.0, 90.0], "time": [2.5, 3.5], "range": 650.0, "cast": 0.3},  # [N]
	},
	"nymera": {
		"name": "Nymera", "role": "Midlaner", "title": "Paní přílivu", "phase": "mid",
		"play": "Mágyně kontroly. Sbírá Příliv jako člověk a jako mořský drak ho spotřebovává.",
		"hp": 540.0, "hp_level": 94.0, "attack": 50.0, "attack_level": 3.0, "speed": 330.0, "range": 550.0,  # [N]
		"period": 1.5, "windup": 0.28, "shot": 1500.0, "regen": 2.0, "regen_level": 0.2,                      # [N]
		"radius": 55.0, "height": 2.3, "color": Color(0.2, 0.85, 0.8),
		"items": ["ozvena", "boty-ticha", "srdce-hvezdy", "lovec", "klic", "srdce-haje"],
		"P": {"name": "Rytmus přílivu", "text": "Schopnosti v lidské podobě sbírají Příliv. Zásahy hrdinů tvoří vodní proudy, se třemi je další proměna silnější.",
			"cast": 12.0, "hit": 8.0, "spend": 6.0, "drain": 5.0, "keep": 6.0,                                   # [N]
			"dragon_range": -200.0, "dragon_attack": 10.0, "dragon_speed": 0.08, "dragon_less": 0.12},           # [N]
		"Q": {"name": "Vodní jehla", "text": "Úzká a rychlá střela zasáhne prvního soupeře v cestě.",
			"aim": "line", "use": "hit", "icon": "spear", "color": Color(0.2, 0.85, 0.8),
			"damage": [70.0, 230.0], "cooldown": [6.0, 4.5], "range": 1050.0, "width": 45.0, "speed": 2200.0, "cast": 0.2},  # [N]
		"W": {"name": "Perlová clona", "text": "Vodní štít na sobě nebo na spojenci.",
			"aim": "ally", "use": "help", "icon": "shield", "color": Color(0.55, 0.9, 0.95),
			"shield": [60.0, 200.0], "time": 2.5, "cooldown": [15.0, 11.0], "range": 700.0, "cast": 0.0},        # [N]
		"E": {"name": "Zlom vlny", "text": "Označí místo vodou. Po chvíli tam udeří vlna a zpomalí.",
			"aim": "circle", "use": "hit", "icon": "geyser", "color": Color(0.15, 0.65, 0.85),
			"damage": [55.0, 175.0], "cooldown": [12.0, 9.0], "slow": [0.35, 0.55], "slow_time": 1.5,            # [N]
			"range": 850.0, "radius": 200.0, "delay": 0.8, "cast": 0.2},                                         # [N]
		"R": {"name": "Převzetí přílivu", "text": "Od 6. úrovně. Při 60 Přílivu se po krátké prodlevě promění v draka a vlna kolem zpomalí soupeře.",
			"aim": "self", "use": "ultself", "icon": "depth", "color": Color(0.1, 0.55, 0.75),
			"damage": [90.0, 190.0], "cooldown": [60.0, 45.0], "radius": 420.0, "slow": 0.4, "slow_time": 1.0,   # [N]
			"need": 60.0, "cost": 20.0, "bonus": 0.35, "push": 200.0, "cast": 0.6},                              # [N]
		"beast": {
			"Q": {"name": "Příboj", "text": "Široká vlna zraní a odstrčí všechny soupeře v cestě.",
				"aim": "line", "use": "hit", "icon": "quake", "color": Color(0.2, 0.85, 0.8),
				"damage": [80.0, 250.0], "cooldown": [7.0, 5.5], "range": 750.0, "width": 150.0, "speed": 1400.0, "push": 150.0, "cast": 0.25},  # [N]
			"W": {"name": "Vířivý krunýř", "text": "Na chvíli sníží poškození ze strany, kterou míříš.",
				"aim": "line", "use": "power", "icon": "vortex", "color": Color(0.55, 0.9, 0.95),
				"less": [0.4, 0.6], "time": 2.5, "cooldown": [14.0, 10.0], "range": 250.0, "width": 90.0, "cast": 0.0},  # [N]
			"E": {"name": "Podvodní skluz", "text": "Ponoří se a přesune. Přitom ji nejde zasáhnout, zdí ale neprojde.",
				"aim": "dash", "use": "away", "icon": "dash", "color": Color(0.15, 0.65, 0.85),
				"cooldown": [16.0, 12.0], "range": 450.0, "speed": 1100.0, "cast": 0.0},                         # [N]
			"R": {"name": "Velký proud", "text": "Mohutný proud odnese soupeře z cesty a Nymera se vrátí do lidské podoby.",
				"aim": "line", "use": "hit", "icon": "beam", "color": Color(0.1, 0.55, 0.75),
				"damage": [120.0, 280.0], "cooldown": [60.0, 45.0], "range": 1000.0, "width": 220.0, "speed": 1500.0, "push": 320.0, "cast": 0.3},  # [N]
		},
	},
	"ishara": {
		"name": "Ishara", "role": "Midlaner", "title": "Vládkyně dne a noci", "phase": "mid",
		"play": "Mágyně velkých ploch. Střídá den, který pálí, a noc, která zpomaluje.",
		"hp": 535.0, "hp_level": 93.0, "attack": 49.0, "attack_level": 3.0, "speed": 330.0, "range": 575.0,  # [N]
		"period": 1.5, "windup": 0.28, "shot": 1500.0, "regen": 2.0, "regen_level": 0.2,                      # [N]
		"radius": 55.0, "height": 2.3, "color": Color(1.0, 0.75, 0.3),
		"items": ["ozvena", "boty-ticha", "lovec", "srdce-hvezdy", "klic", "srdce-haje"],
		"P": {"name": "Den a noc", "text": "Po každé schopnosti se střídá den a noc. Ve dne schopnosti pálí, v noci zpomalují.",
			"base": 12.0, "level": 4.0, "time": 3.0, "slow": 0.2, "slow_time": 1.5},                             # [N]
		"Q": {"name": "Paprsek", "text": "Paprsek zasáhne všechny soupeře v řadě.",
			"aim": "line", "use": "hit", "icon": "beam", "color": Color(1.0, 0.8, 0.35),
			"damage": [70.0, 230.0], "cooldown": [7.0, 5.0], "range": 950.0, "width": 70.0, "cast": 0.3},        # [N]
		"W": {"name": "Soumrak", "text": "Pole soumraku zraňuje všechny soupeře uvnitř.",
			"aim": "circle", "use": "hit", "icon": "vortex", "color": Color(0.95, 0.55, 0.35),
			"damage": [65.0, 215.0], "cooldown": [12.0, 9.0], "range": 850.0, "radius": 230.0, "delay": 0.3, "duration": 2.5, "ticks": 5, "cast": 0.2},  # [N]
		"E": {"name": "Stín poledne", "text": "Na okamžik zmizíš a zrychlíš.",
			"aim": "self", "use": "away", "icon": "shadow", "color": Color(0.6, 0.45, 0.9),
			"cooldown": [20.0, 15.0], "time": [1.0, 1.6], "speed_up": 0.25, "cast": 0.0},                        # [N]
		"R": {"name": "Zlom dne", "text": "Slunce zasáhne velkou plochu a za chvíli na stejné místo dopadne měsíc.",
			"aim": "circle", "use": "ult", "icon": "sunmoon", "color": Color(1.0, 0.65, 0.25),
			"damage": [150.0, 320.0], "again": [100.0, 220.0], "cooldown": [120.0, 85.0],
			"range": 1100.0, "radius": 400.0, "delay": 0.8, "gap": 1.8, "cast": 0.3},                            # [N]
	},
	"bastin": {
		"name": "Bastin", "role": "Toplaner", "title": "Válečník, který se nikdy nevzdá", "phase": "mid",
		"play": "Bojovník zblízka. Čím méně má životů, tím hůř se poráží.",
		"hp": 680.0, "hp_level": 105.0, "attack": 64.0, "attack_level": 3.5, "speed": 340.0, "range": 150.0,  # [S]
		"period": 1.4, "windup": 0.3, "shot": 0.0, "regen": 3.0, "regen_level": 0.3,                           # [N]
		"radius": 65.0, "height": 2.5, "color": Color(1.0, 0.45, 0.2),
		"items": ["hnev", "kovane-boty", "hradba", "kamenne-jadro", "zavoj", "pevnost"],
		"P": {"name": "Nezlomný", "text": "Čím méně máš životů, tím menší poškození dostáváš.", "most": 0.25},  # [N]
		"Q": {"name": "Drtivý úder", "text": "Silná rána kladivem před sebe.",
			"aim": "cone", "use": "hit", "icon": "hammer", "color": Color(1.0, 0.5, 0.25),
			"damage": [70.0, 230.0], "cooldown": [8.0, 6.0],                                                      # [S]
			"range": 320.0, "angle": 100.0, "cast": 0.25},                                                        # [N]
		"W": {"name": "Zatnuté zuby", "text": "Část utrženého poškození se ti po dobu 3 s vrací jako životy.",
			"aim": "self", "use": "guard", "icon": "heal", "color": Color(0.95, 0.3, 0.3),
			"back": [0.2, 0.4], "time": 3.0, "cooldown": [16.0, 12.0], "cast": 0.0},                              # [S]
		"E": {"name": "Průraz", "text": "Vrhneš se vpřed a odhodíš prvního soupeře.",
			"aim": "dash", "use": "engage", "icon": "charge", "color": Color(1.0, 0.65, 0.3),
			"damage": [60.0, 200.0], "cooldown": [14.0, 10.0],                                                    # [S]
			"range": 480.0, "speed": 1400.0, "push": 260.0, "cast": 0.0},                                         # [N]
		"R": {"name": "Jizvy", "text": "4 s utrží o 20 % méně a pamatuje si až 6 schopností, které ho zasáhly. Pak je hodí zpátky po těch, kdo je seslali, a rozrazí okolí.",
			"aim": "self", "use": "last", "icon": "scars", "color": Color(1.0, 0.62, 0.3),
			"damage": [100.0, 250.0], "part": [0.6, 0.9], "less": 0.2, "time": 4.0, "most": 6, "radius": 350.0, "cooldown": [110.0, 80.0],  # [S]
			"speed": 1500.0, "width": 70.0, "range": 1600.0, "cast": 0.0},                                         # [N]
	},
	"gromar": {
		"name": "Gromar", "role": "Toplaner", "title": "Klíčník Dur Kharonu", "phase": "mid",
		"play": "Obrovský tank. Staví zdi, rozráží souboje a vyhazuje soupeře do vzduchu.",
		"hp": 720.0, "hp_level": 112.0, "attack": 60.0, "attack_level": 3.2, "speed": 325.0, "range": 150.0,  # [N]
		"period": 1.6, "windup": 0.35, "shot": 0.0, "regen": 3.0, "regen_level": 0.3,                          # [N]
		"radius": 80.0, "height": 3.0, "color": Color(1.0, 0.35, 0.15),
		"items": ["hradba", "kovane-boty", "kamenne-jadro", "zavoj", "kotva", "pevnost"],
		"P": {"name": "Kamenná kůže", "text": "Mimo boj ti naroste štít z kamene.", "part": 0.08, "wait": 8.0},  # [N]
		"Q": {"name": "Otřes", "text": "Úder do země pošle vpřed otřes, který zraní a zpomalí.",
			"aim": "line", "use": "hit", "icon": "quake", "color": Color(1.0, 0.5, 0.2),
			"damage": [65.0, 205.0], "cooldown": [9.0, 7.0], "slow": [0.25, 0.4], "slow_time": 1.5,
			"range": 650.0, "width": 110.0, "speed": 1300.0, "cast": 0.3},                                        # [N]
		"W": {"name": "Brána", "text": "Postaví kamennou zeď, přes kterou nikdo neprojde.",
			"aim": "circle", "use": "wall", "icon": "wall", "color": Color(0.8, 0.6, 0.45),
			"time": [2.5, 3.5], "cooldown": [22.0, 17.0], "range": 700.0, "radius": 230.0, "cast": 0.25},         # [N]
		"E": {"name": "Těžký krok", "text": "Rozběhneš se a prvního soupeře odtlačíš.",
			"aim": "dash", "use": "engage", "icon": "charge", "color": Color(1.0, 0.6, 0.35),
			"damage": [60.0, 190.0], "cooldown": [15.0, 11.0], "range": 520.0, "speed": 1050.0, "push": 320.0, "cast": 0.0},  # [N]
		"R": {"name": "Dech hory", "text": "Vyhodí všechny soupeře kolem do vzduchu a zem pod nimi začne hořet.",
			"aim": "self", "use": "ult", "icon": "volcano", "color": Color(1.0, 0.3, 0.1), "radius": 430.0,
			"damage": [160.0, 340.0], "air": [0.9, 1.3], "burn": [20.0, 50.0], "duration": 4.0, "cooldown": [120.0, 90.0], "cast": 0.35},  # [N]
	},
	"brenna": {
		"name": "Brenna", "role": "Toplaner", "title": "Kovářka z Lekronovy výhně", "phase": "late",
		"play": "Bojovnice, která se útoky rozžhaví a přepíná mezi čepelemi a kladivem.",
		"hp": 650.0, "hp_level": 102.0, "attack": 63.0, "attack_level": 3.5, "speed": 340.0, "range": 150.0,  # [N]
		"period": 1.35, "windup": 0.27, "shot": 0.0, "regen": 2.6, "regen_level": 0.25,                        # [N]
		"radius": 60.0, "height": 2.4, "color": Color(1.0, 0.55, 0.15),
		"items": ["hnev", "kovane-boty", "rozparac", "kamenne-jadro", "zavoj", "hradba"],
		"P": {"name": "Žár", "text": "Útoky tě rozžhavují. Když jsi rozžhavená, máš větší poškození.",
			"per_attack": 20.0, "hot": 60.0, "cool": 12.0, "bonus": 0.10},                                        # [N]
		"Q": {"name": "Překování", "text": "Přepíná rychlé čepele a těžké kladivo.",
			"aim": "self", "use": "switch", "icon": "forge", "color": Color(1.0, 0.6, 0.2),
			"rate": [0.20, 0.40], "power": [12.0, 48.0], "cooldown": [5.0, 3.0], "cast": 0.0},                     # [N]
		"W": {"name": "Kalení", "text": "Na chvíli dostáváš menší poškození.",
			"aim": "self", "use": "guard", "icon": "shield", "color": Color(0.5, 0.75, 1.0),
			"less": [0.25, 0.40], "time": 2.5, "cooldown": [16.0, 12.0], "cast": 0.0},                             # [N]
		"E": {"name": "Řetěz", "text": "Řetěz se zachytí o prvního soupeře a přitáhne tě k němu.",
			"aim": "line", "use": "engage", "icon": "chain", "color": Color(0.9, 0.7, 0.45),
			"damage": [60.0, 200.0], "cooldown": [14.0, 10.0], "range": 620.0, "width": 60.0, "speed": 2000.0, "cast": 0.15},  # [N]
		"R": {"name": "Mistrovské dílo", "text": "Vykove obří zbraň, která má větší dosah i sílu a zasahuje i okolí cíle.",
			"aim": "self", "use": "ultself", "icon": "sword", "color": Color(1.0, 0.75, 0.3),
			"power": [20.0, 60.0], "reach": 90.0, "splash": 0.4, "time": 8.0, "cooldown": [110.0, 80.0], "cast": 0.0},  # [N]
	},
	"kiril": {
		"name": "Kiril", "role": "Jungler", "title": "Zabiják z hlubin", "phase": "early",
		"play": "Jungler. Je rychlý a smrtící, ale křehký.",
		"hp": 600.0, "hp_level": 98.0, "attack": 62.0, "attack_level": 3.3, "speed": 345.0, "range": 125.0,   # [S]
		"period": 1.3, "windup": 0.24, "shot": 0.0, "regen": 2.4, "regen_level": 0.25,                         # [N]
		"radius": 55.0, "height": 2.3, "color": Color(0.3, 0.9, 0.85),
		"items": ["prorazec", "boty-vetru", "hnev", "srdce-hvezdy", "rozparac", "srdce-haje"],
		"P": {"name": "Z hlubiny", "text": "První útok ze zálohy zraní víc.", "base": 30.0, "level": 7.0, "wait": 5.0},  # [N]
		"Q": {"name": "Dvojí řez", "text": "Dva rychlé seky, oba silnější proti osamocenému soupeři.",
			"aim": "cone", "use": "hit", "icon": "slashes", "color": Color(0.4, 0.95, 0.9),
			"damage": [65.0, 225.0], "cooldown": [7.0, 5.0],                                                       # [S]
			"range": 280.0, "angle": 110.0, "alone": 0.3, "alone_radius": 500.0, "cast": 0.15},                    # [N]
		"W": {"name": "Ponor", "text": "Rozpustíš se do stínové kaluže, jsi neviditelný a rychlejší.",
			"aim": "self", "use": "stealth", "icon": "shadow", "color": Color(0.3, 0.55, 0.7),
			"time": [1.5, 2.5], "cooldown": [18.0, 14.0],                                                          # [S]
			"speed_up": 0.3, "cast": 0.0},                                                                         # [N]
		"E": {"name": "Příliv", "text": "Skočíš k soupeři. Když zabiješ hrdinu, obnova skončí nejpozději do 2 s.",
			"aim": "foe", "use": "engage", "icon": "leap", "color": Color(0.3, 0.75, 0.95),
			"damage": [60.0, 200.0], "cooldown": [14.0, 10.0],                                                     # [S]
			"range": 500.0, "speed": 1600.0, "reset": 2.0, "cast": 0.0},                                           # [N]
		"R": {"name": "Potopa", "text": "Zaplaví velký kruh. Soupeři ve vodě jsou vidět a pomalejší, Kiril je v ní neviditelný a rychlejší. Po útoku se na okamžik ukáže.",
			"aim": "circle", "use": "ult", "icon": "flood", "color": Color(0.25, 0.75, 1.0),
			"damage": [120.0, 260.0], "duration": [5.0, 7.0], "slow": 0.15, "speed_up": 0.2, "shown": 0.8, "radius": 700.0, "cooldown": [120.0, 90.0],  # [S]
			"range": 400.0, "cast": 0.25},                                                                         # [N]
	},
	"taron": {
		"name": "Taron", "role": "Jungler", "title": "Bojovník se sedmi ozvěnami", "phase": "mid",
		"play": "Jungler, kterému pomáhají ozvěny jeho předků z rozbitého času.",
		"hp": 620.0, "hp_level": 100.0, "attack": 60.0, "attack_level": 3.4, "speed": 345.0, "range": 150.0,  # [N]
		"period": 1.35, "windup": 0.27, "shot": 0.0, "regen": 2.6, "regen_level": 0.25,                        # [N]
		"radius": 60.0, "height": 2.4, "color": Color(1.0, 0.8, 0.45),
		"items": ["hnev", "boty-vetru", "prorazec", "kamenne-jadro", "rozparac", "zavoj"],
		"P": {"name": "Ozvěna", "text": "Každý třetí útok zopakuje tvůj dvojník.", "every": 3, "part": 0.4},     # [N]
		"Q": {"name": "Sek", "text": "Široký sek mečem před sebe.",
			"aim": "cone", "use": "hit", "icon": "slash", "color": Color(1.0, 0.85, 0.5),
			"damage": [70.0, 225.0], "cooldown": [8.0, 6.0], "range": 320.0, "angle": 120.0, "cast": 0.2},         # [N]
		"W": {"name": "Vzpomínka", "text": "Vrátí část životů, o které jsi přišel za poslední 3 s.",
			"aim": "self", "use": "guard", "icon": "heal", "color": Color(0.9, 0.9, 0.6),
			"back": [0.35, 0.55], "time": 3.0, "cooldown": [18.0, 14.0], "cast": 0.0},                             # [N]
		"E": {"name": "Krok časem", "text": "Rychlý přesun. Druhým stiskem do 3 s se vrátíš tam, odkud jsi vyrazil.",
			"aim": "dash", "use": "engage", "icon": "dash", "color": Color(1.0, 0.75, 0.4),
			"cooldown": [16.0, 12.0], "range": 420.0, "speed": 1500.0, "back_time": 3.0, "cast": 0.0},             # [N]
		"R": {"name": "Záznam", "text": "Dvojník začne tam, kde jsi byl před 4 s, a zopakuje celou tvoji cestu, útoky i Sek. Nejde zabít.",
			"aim": "self", "use": "ult", "icon": "echoes", "color": Color(1.0, 0.9, 0.6), "radius": 520.0,
			"part": [0.5, 0.8], "time": 4.0, "cooldown": [110.0, 80.0],                                            # [S]
			"cast": 0.1},                                                                                          # [N]
	},
	"murgan": {
		"name": "Murgan", "role": "Jungler", "title": "Bestie z Kořenova", "phase": "early",
		"play": "Jungler, který vyčenichá zraněné a vyrazí na ně zpod země.",
		"hp": 630.0, "hp_level": 104.0, "attack": 57.0, "attack_level": 3.2, "speed": 345.0, "range": 125.0,  # [N]
		"period": 1.35, "windup": 0.26, "shot": 0.0, "regen": 2.8, "regen_level": 0.3,                         # [N]
		"radius": 65.0, "height": 2.2, "color": Color(0.35, 0.9, 0.6),
		"items": ["kamenne-jadro", "boty-vetru", "hnev", "hradba", "zavoj", "pevnost"],
		"P": {"name": "Čich", "text": "Ke zraněným soupeřům běžíš rychleji.", "speed_up": 0.15, "below": 0.5, "radius": 1500.0},  # [N]
		"Q": {"name": "Drápy", "text": "Dva rychlé seky drápy.",
			"aim": "cone", "use": "hit", "icon": "claws", "color": Color(0.5, 1.0, 0.7),
			"damage": [60.0, 225.0], "cooldown": [7.5, 5.5], "range": 280.0, "angle": 110.0, "cast": 0.15},        # [N]
		"W": {"name": "Pod zem", "text": "Zahrabeš se, nikdo tě nevidí a jsi rychlejší.",
			"aim": "self", "use": "stealth", "icon": "burrow", "color": Color(0.6, 0.45, 0.3),
			"time": [2.0, 3.0], "cooldown": [18.0, 14.0], "speed_up": 0.25, "cast": 0.0},                          # [N]
		"E": {"name": "Výpad", "text": "Vyrazíš ze země a vyhodíš soupeře do vzduchu.",
			"aim": "circle", "use": "engage", "icon": "leap", "color": Color(0.45, 0.85, 0.5),
			"damage": [60.0, 190.0], "air": [0.7, 1.0], "cooldown": [15.0, 11.0], "range": 480.0, "radius": 190.0, "speed": 1200.0, "cast": 0.0},  # [N]
		"R": {"name": "Propad", "text": "Zem se zřítí, zraní a omráčí. Jáma zůstane minutu: projít nejde, přeskočit a přestřelit ano. Nejde udělat u věží, v základně, ani tam, kde by úplně zavřela cestu.",
			"aim": "circle", "use": "ult", "icon": "pit", "color": Color(0.45, 1.0, 0.6),
			"damage": [150.0, 350.0], "stun": 0.75, "delay": 0.8, "life": 60.0, "range": 600.0, "radius": 280.0, "cooldown": [130.0, 100.0],  # [S]
			"cast": 0.3},                                                                                          # [N]
	},
	"vandal": {
		"name": "Vandal", "role": "AD carry", "title": "Střelec s temnohmotným dělem", "phase": "late",
		"play": "AD carry. Střílí pomalu, ale z velké dálky.",
		"hp": 560.0, "hp_level": 98.0, "attack": 58.0, "attack_level": 3.2, "speed": 325.0, "range": 575.0,   # [S]
		"period": 1.55, "windup": 0.3, "shot": 1700.0, "regen": 2.0, "regen_level": 0.2,                       # [N]
		"radius": 55.0, "height": 2.4, "color": Color(0.35, 0.95, 0.95),
		"items": ["hnev", "boty-vetru", "kolo", "rozsudek", "prorazec", "dech"],
		"P": {"name": "Přetlak", "text": "Každý čtvrtý výstřel vybuchne.", "every": 4, "base": 25.0, "level": 5.0, "radius": 250.0},  # [N]
		"Q": {"name": "Průstřel", "text": "Střela projde všemi soupeři v řadě.",
			"aim": "line", "use": "hit", "icon": "arrow", "color": Color(0.4, 1.0, 1.0),
			"damage": [60.0, 220.0], "cooldown": [9.0, 7.0],                                                        # [S]
			"range": 1100.0, "width": 70.0, "speed": 2000.0, "cast": 0.25},                                         # [N]
		"W": {"name": "Gravitační nálož", "text": "Nálož přitáhne soupeře k sobě a vybuchne.",
			"aim": "circle", "use": "hit", "icon": "vortex", "color": Color(0.6, 0.4, 1.0),
			"damage": [50.0, 190.0], "cooldown": [16.0, 12.0],                                                      # [S]
			"range": 850.0, "radius": 260.0, "pull_time": 0.6, "pull_speed": 380.0, "cast": 0.2},                   # [N]
		"E": {"name": "Zpětný ráz", "text": "Výstřel zraní soupeře před tebou a tebe odhodí dozadu.",
			"aim": "cone", "use": "away", "icon": "recoil", "color": Color(1.0, 0.7, 0.35),
			"damage": [40.0, 160.0], "cooldown": [18.0, 14.0],                                                      # [S]
			"range": 420.0, "angle": 70.0, "back": 450.0, "speed": 1300.0, "cast": 0.0},                            # [N]
		"R": {"name": "Díra ve světě", "text": "Otevře dvě spojené díry. Střely a schopnosti vletí jednou a vyletí druhou, Vandalovy zesílí. První díru určí stisk, druhou puštění klávesy.",
			"aim": "circle", "use": "ult", "icon": "rift", "color": Color(0.75, 0.45, 1.0), "two": true,
			"damage": [120.0, 280.0], "bonus": [0.25, 0.45], "time": [6.0, 8.0], "apart": 1600.0, "radius": 200.0, "cooldown": [110.0, 80.0],  # [S]
			"range": 1600.0, "cast": 0.25},                                                                        # [N]
	},
	"saimon": {
		"name": "Saimon", "role": "AD carry", "title": "Pirát z Větrné brány", "phase": "late",
		"play": "AD carry. Je rychlý a pořád v pohybu.",
		"hp": 550.0, "hp_level": 96.0, "attack": 55.0, "attack_level": 3.1, "speed": 330.0, "range": 525.0,   # [N]
		"period": 1.4, "windup": 0.24, "shot": 1900.0, "regen": 2.0, "regen_level": 0.2,                       # [N]
		"radius": 55.0, "height": 2.4, "color": Color(0.4, 0.95, 0.85),
		"items": ["kolo", "boty-vetru", "hnev", "rozsudek", "dech", "prorazec"],
		"P": {"name": "Dvojí spoušť", "text": "Po každé schopnosti vystřelíš při dalším útoku z obou pistolí najednou.", "part": 0.5},  # [N]
		"Q": {"name": "Odražená střela", "text": "Kulka zasáhne soupeře a odrazí se na dalšího za ním.",
			"aim": "line", "use": "hit", "icon": "bounce", "color": Color(0.45, 1.0, 0.85),
			"damage": [60.0, 210.0], "cooldown": [8.0, 6.0], "bounce": 0.7, "bounce_range": 550.0,
			"range": 850.0, "width": 60.0, "speed": 2100.0, "cast": 0.18},                                          # [N]
		"W": {"name": "Palba za běhu", "text": "Na chvíli zrychlíš a střílíš, aniž by ses musel zastavit.",
			"aim": "self", "use": "power", "icon": "guns", "color": Color(1.0, 0.8, 0.4),
			"rate": [0.2, 0.5], "speed_up": 0.1, "time": 4.0, "cooldown": [16.0, 12.0], "cast": 0.0},               # [N]
		"E": {"name": "Hák", "text": "Přitáhneš se lanem k nejbližší stěně nebo věži ve směru, kam míříš.",
			"aim": "dash", "use": "away", "icon": "hook", "color": Color(0.85, 0.7, 0.5),
			"cooldown": [18.0, 13.0], "range": 750.0, "speed": 1700.0, "cast": 0.0},                                # [N]
		"R": {"name": "Bouře olova", "text": "Roztočíš se a zasypeš střelami všechny kolem. Můžeš se přitom hýbat, jen pomaleji.",
			"aim": "self", "use": "ult", "icon": "storm", "color": Color(0.75, 0.5, 1.0), "radius": 520.0,
			"drag": 0.3,                                                                                            # [S]
			"damage": [270.0, 540.0], "ticks": 9, "duration": 3.0, "cooldown": [110.0, 80.0], "cast": 0.1},         # [N]
	},
	"liora": {
		"name": "Liora", "role": "AD carry", "title": "Lučištnice z Ysmery", "phase": "late",
		"play": "AD carry s nejdelším dosahem, když stojí na místě. Klade pasti a odkrývá mapu.",
		"hp": 540.0, "hp_level": 94.0, "attack": 57.0, "attack_level": 3.2, "speed": 325.0, "range": 575.0,   # [N]
		"period": 1.5, "windup": 0.28, "shot": 1800.0, "regen": 2.0, "regen_level": 0.2,                       # [N]
		"radius": 55.0, "height": 2.35, "color": Color(0.6, 1.0, 0.45),
		"items": ["hnev", "boty-vetru", "kolo", "rozsudek", "prorazec", "dech"],
		"P": {"name": "Zakořenění", "text": "Když stojíš na místě, roste ti dosah útoku.", "per_second": 50.0, "most": 150.0},  # [N]
		"Q": {"name": "Trojitý šíp", "text": "Vystřelí vějíř tří šípů. Každého soupeře zraní jen jeden.",
			"aim": "line", "use": "hit", "icon": "arrows", "color": Color(0.7, 1.0, 0.5),
			"damage": [60.0, 215.0], "cooldown": [8.5, 6.5], "range": 900.0, "width": 45.0, "speed": 1900.0, "spread": 13.0, "cast": 0.22},  # [N]
		"W": {"name": "Semínko", "text": "Semínko světla odkryje vybrané místo na mapě.",
			"aim": "circle", "use": "scout", "icon": "eye", "color": Color(0.85, 1.0, 0.6),
			"time": [15.0, 35.0], "cooldown": [22.0, 16.0], "range": 1500.0, "radius": 600.0, "cast": 0.15},        # [N]
		"E": {"name": "Kořeny", "text": "Past, která prvního soupeře zraní a přikove k zemi. Zmizí po minutě.",
			"aim": "circle", "use": "trap", "icon": "roots", "color": Color(0.5, 0.85, 0.4),
			"damage": [50.0, 170.0], "root": [1.0, 1.7], "cooldown": [15.0, 11.0], "range": 700.0, "radius": 110.0,
			"arm": 0.6, "life": 60.0, "most": 3, "cast": 0.2},                                                      # [N]
		"R": {"name": "Věčný strom", "text": "Zasadí strom, který střílí po soupeřích a každou minutu dosáhne dál. Stojí, dokud ho někdo nepokácí, nový roste od začátku. Věže nezraňuje.",
			"aim": "circle", "use": "plant", "icon": "tree", "color": Color(0.8, 1.0, 0.45),
			"hp": [900.0, 2100.0], "damage": [40.0, 100.0], "period": 1.5, "reach": 500.0, "reach_minute": 60.0, "reach_most": 1200.0,
			"bounty": 100.0, "range": 600.0, "cooldown": [150.0, 110.0],                                           # [S]
			"radius": 70.0, "cast": 0.35},                                                                         # [N]
	},
	"ramona": {
		"name": "Ramona", "role": "Support", "title": "Napůl člověk, napůl antilopa", "phase": "mid",
		"play": "Podpora. Chrání spoluhráče a nejvíc pomáhá svému střelci.",
		"hp": 570.0, "hp_level": 90.0, "attack": 48.0, "attack_level": 2.8, "speed": 335.0, "range": 500.0,   # [S]
		"period": 1.6, "windup": 0.28, "shot": 1400.0, "regen": 2.2, "regen_level": 0.2,                       # [N]
		"radius": 65.0, "height": 2.5, "color": Color(0.4, 0.95, 0.5),
		"items": ["roh", "boty-ticha", "srdce-haje", "zavoj", "hradba", "pevnost"],
		"P": {"name": "Lehký krok", "text": "Poblíž spojenců běháš rychleji.", "speed_up": 0.08, "radius": 800.0},  # [N]
		"Q": {"name": "Úder kopyt", "text": "Vlna z kopyt zraní a zpomalí prvního soupeře v cestě.",
			"aim": "line", "use": "hit", "icon": "quake", "color": Color(0.6, 0.95, 0.5),
			"damage": [60.0, 200.0], "slow": [0.2, 0.35], "cooldown": [9.0, 7.0],                                   # [S]
			"slow_time": 1.5, "range": 800.0, "width": 80.0, "speed": 1500.0, "cast": 0.22},                        # [N]
		"W": {"name": "Dar háje", "text": "Vyléčí spoluhráče a dá mu štít.",
			"aim": "ally", "use": "help", "icon": "heal", "color": Color(0.4, 1.0, 0.55),
			"heal": [50.0, 150.0], "shield": [50.0, 170.0], "cooldown": [12.0, 9.0],                                # [S]
			"time": 3.0, "range": 750.0, "cast": 0.15},                                                             # [N]
		"E": {"name": "Prokletí mumie", "text": "Promění prvního zasaženého soupeře na okamžik v nehybnou mumii.",
			"aim": "line", "use": "hit", "icon": "mummy", "color": Color(0.9, 0.85, 0.6),
			"stun": [1.0, 1.8], "cooldown": [18.0, 14.0],                                                           # [S]
			"range": 750.0, "width": 65.0, "speed": 1300.0, "cast": 0.25},                                          # [N]
		"R": {"name": "Požehnání stáda", "text": "Tvůj střelec je na chvíli rychlejší a silnější, dostane štít a obnovují se mu životy.",
			"aim": "ally", "use": "helpult", "icon": "antlers", "color": Color(0.7, 1.0, 0.5),
			"shield": [150.0, 350.0], "regen": [20.0, 40.0], "speed_up": 0.1, "power": 0.1, "time": 6.0, "cooldown": [110.0, 80.0],  # [S]
			"range": 1200.0, "cast": 0.2},                                                                          # [N]
	},
	"dexa": {
		"name": "Dexa", "role": "Support", "title": "Štít Solvarisu", "phase": "early",
		"play": "Support a tank. Stojí vpředu a schytává rány za ostatní.",
		"hp": 640.0, "hp_level": 104.0, "attack": 54.0, "attack_level": 2.8, "speed": 335.0, "range": 150.0,  # [N]
		"period": 1.5, "windup": 0.3, "shot": 0.0, "regen": 2.8, "regen_level": 0.3,                           # [N]
		"radius": 60.0, "height": 2.4, "color": Color(1.0, 0.85, 0.4),
		"items": ["svetlo", "kovane-boty", "hradba", "zavoj", "kotva", "pevnost"],
		"P": {"name": "Záře", "text": "Spojenci těsně za tebou dostávají menší poškození.", "less": 0.1, "radius": 450.0},  # [N]
		"Q": {"name": "Úder štítem", "text": "Zraní a na okamžik omráčí soupeře před tebou.",
			"aim": "cone", "use": "hit", "icon": "shieldbash", "color": Color(1.0, 0.85, 0.45),
			"damage": [60.0, 180.0], "stun": [0.7, 1.1], "cooldown": [11.0, 8.0], "range": 300.0, "angle": 90.0, "cast": 0.2},  # [N]
		"W": {"name": "Sluneční hradba", "text": "Postaví zeď světla, která zastaví soupeřovy střely.",
			"aim": "circle", "use": "screen", "icon": "wall", "color": Color(1.0, 0.9, 0.55),
			"time": [2.5, 4.0], "cooldown": [22.0, 17.0], "range": 350.0, "radius": 260.0, "cast": 0.1},            # [N]
		"E": {"name": "Přispěchání", "text": "Skočíš ke spojenci a oba dostanete štít.",
			"aim": "ally", "use": "helpjump", "icon": "leap", "color": Color(1.0, 0.8, 0.5), "others": true,
			"shield": [60.0, 170.0], "time": 2.5, "cooldown": [16.0, 12.0], "range": 650.0, "speed": 1500.0, "cast": 0.0},  # [N]
		"R": {"name": "Poslední světlo", "text": "Omráčí všechny soupeře kolem tebe a spojence na chvíli ochrání.",
			"aim": "self", "use": "ult", "icon": "sunburst", "color": Color(1.0, 0.95, 0.6), "radius": 430.0,
			"damage": [130.0, 270.0], "stun": [1.1, 1.6], "less": 0.3, "time": 3.0, "cooldown": [125.0, 95.0], "cast": 0.35},  # [N]
	},
	"orsek": {
		"name": "Orsek", "role": "Support", "title": "Obchodník s černými perlami", "phase": "late",
		"play": "Podpora. Půjčuje štíty, vyměňuje si místo se spojenci a vydělává na pomoci.",
		"hp": 560.0, "hp_level": 91.0, "attack": 48.0, "attack_level": 2.7, "speed": 335.0, "range": 500.0,   # [N]
		"period": 1.6, "windup": 0.28, "shot": 1400.0, "regen": 2.2, "regen_level": 0.2,                       # [N]
		"radius": 58.0, "height": 2.3, "color": Color(0.7, 0.4, 1.0),
		"items": ["roh", "boty-ticha", "srdce-haje", "zavoj", "hradba", "pevnost"],
		"P": {"name": "Dobrý obchod", "text": "Když schopností pomůžeš spojenci, dostaneš trochu zlata.", "gold": 10.0, "wait": 6.0},  # [N]
		"Q": {"name": "Černá perla", "text": "Perla zraní a zpomalí prvního soupeře v cestě.",
			"aim": "line", "use": "hit", "icon": "pearl", "color": Color(0.7, 0.45, 1.0),
			"damage": [65.0, 205.0], "slow": [0.2, 0.35], "slow_time": 1.5, "cooldown": [8.5, 6.5],
			"range": 850.0, "width": 65.0, "speed": 1600.0, "cast": 0.22},                                          # [N]
		"W": {"name": "Půjčka", "text": "Dá spojenci štít. Když štít vydrží, vyléčí ho.",
			"aim": "ally", "use": "help", "icon": "shield", "color": Color(0.8, 0.6, 1.0),
			"shield": [60.0, 190.0], "heal": [40.0, 120.0], "time": 3.0, "cooldown": [12.0, 9.0], "range": 750.0, "cast": 0.15},  # [N]
		"E": {"name": "Výměna", "text": "Vyměníš si místo se spojencem.",
			"aim": "ally", "use": "swap", "icon": "swap", "color": Color(0.5, 0.7, 1.0), "others": true,
			"cooldown": [22.0, 16.0], "range": 750.0, "cast": 0.2},                                                 # [N]
		"R": {"name": "Smlouva", "text": "Soupeř má 2,5 s na volbu: dá Orsekovi zlato, nebo ztratí životy. Kdo nevybere nebo zlato nemá, platí životy.",
			"aim": "foe", "use": "ult", "icon": "contract", "color": Color(0.85, 0.65, 1.0),
			"gold": [150.0, 300.0], "price": [220.0, 460.0], "time": 2.5, "range": 700.0, "cooldown": [110.0, 80.0],  # [S]
			"cast": 0.15},                                                                                         # [N]
	},
	"rosnar": {
		"name": "Rosnar", "role": "Support", "title": "Květ z Kořenova", "phase": "early",
		"play": "Podpora na blízko. Chytá soupeře úponky a ostny si připravuje místo k boji.",
		"hp": 610.0, "hp_level": 100.0, "attack": 52.0, "attack_level": 2.8, "speed": 330.0, "range": 150.0,  # [S]
		"period": 1.5, "windup": 0.32, "shot": 0.0,                                                            # [S]
		"regen": 2.6, "regen_level": 0.25,                                                                     # [N]
		"radius": 65.0, "height": 2.7, "color": Color(0.5, 0.85, 0.3),
		"items": ["roh", "boty-ticha", "srdce-haje", "hradba", "zavoj", "pevnost"],
		"P": {"name": "Semínko", "text": "Po smrti po tobě zůstane semínko. Když u něj spojenec 3 sekundy vydrží, oživíš se o 30 % dřív.",
			"time": 3.0, "part": 0.3,                                                                               # [S]
			"radius": 170.0},                                                                                       # [N]
		"Q": {"name": "Úponek", "text": "Úponek z temné hmoty zraní a znehybní prvního, koho zasáhne. Druhým stiskem se k němu přitáhneš.",
			"aim": "line", "use": "hit", "icon": "vine", "color": Color(0.68, 0.3, 1.0),
			"damage": [60.0, 200.0], "root": [0.9, 1.4], "cooldown": [14.0, 10.0], "range": 900.0, "window": 1.5,   # [S]
			"width": 65.0, "speed": 1600.0, "pull": 1700.0, "cast": 0.24},                                          # [N]
		"W": {"name": "Ostny", "text": "Kolem tebe vyrostou ostny, které soupeře zraní a zpomalí. Dají se nastřádat dvakrát.",
			"aim": "self", "use": "hit", "icon": "thorns", "color": Color(0.55, 0.8, 0.25),
			"damage": [50.0, 170.0], "slow": 0.5, "slow_time": 1.5, "cooldown": [12.0, 9.0],
			"radius": 260.0, "duration": 3.0, "charges": 2, "keep": 10.0,                                           # [S]
			"range": 260.0, "delay": 0.0, "cast": 0.12},                                                            # [N]
		"E": {"name": "Svázaní", "text": "Sváže dva soupeře kořenem. Když se od sebe příliš vzdálí, trhne je k sobě a zraní.",
			"aim": "foe", "use": "hit", "icon": "bond", "color": Color(0.95, 0.35, 0.4),
			"damage": [50.0, 150.0], "time": 4.0, "apart": 500.0, "cooldown": [18.0, 14.0], "range": 750.0,         # [S]
			"cast": 0.2},                                                                                           # [N]
		"R": {"name": "Hladová zahrada", "text": "Všude, kde v posledních 10 sekundách rostly tvoje ostny, vykvete obří květ a chytí nejbližšího soupeře. Další květ mu dá poloviční poškození.",
			"aim": "self", "use": "ult", "icon": "bloom", "color": Color(1.0, 0.25, 0.35), "radius": 600.0,
			"damage": [100.0, 220.0], "root": [0.8, 1.2], "next": 0.5, "cooldown": [120.0, 90.0],                   # [S]
			"delay": 0.45, "life": 2.2, "cast": 0.25},                                                              # [N]
	},
}


static func of(id: String) -> Dictionary:
	return HEROES[id]


static func ranks(slot: String) -> int:
	return 3 if slot == "R" else 5


## Hodnota na daném stupni. Pevné číslo platí pro všechny stupně stejně.
static func value(skill: Dictionary, key: String, slot: String, rank: int) -> float:
	var v: Variant = skill.get(key, 0.0)
	return Balance.at_rank(v, rank, ranks(slot)) if v is Array else float(v)


static func random_for(role: String, rng: RandomNumberGenerator, avoid := "") -> String:
	var list: Array = BY_ROLE[role].duplicate()
	list.erase(avoid)
	return list[rng.randi() % list.size()]
