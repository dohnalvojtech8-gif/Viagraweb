class_name Balance
## Všechna čísla, která ve hře dávají někomu sílu, na jednom místě.
## [S] = schváleno v balanc-hry.md, [N] = návrh, který se teprve ladí.
## Vzdálenosti jsou v herních jednotkách (100 jednotek = 1 metr ve scéně).

# --- Dark Horn ---------------------------------------------------------------
const DH_HP := 540.0                 # [S]
const DH_HP_PER_LEVEL := 95.0        # [S]
const DH_ATTACK := 50.0              # [S]
const DH_ATTACK_PER_LEVEL := 3.0     # [S]
const DH_SPEED := 330.0              # [S]
const DH_RANGE := 550.0              # [S]
const DH_ATTACK_PERIOD := 1.5        # [S] sekund mezi útoky
const DH_ATTACK_WINDUP := 0.28       # [S] nápřah, než střela vyletí
const DH_REGEN := 2.0                # [S] životů za sekundu
const DH_REGEN_PER_LEVEL := 0.2      # [S]

# Pasivní schopnost Dvojí proud: W označí, Q značku odpálí.
const DH_MARK_TIME := 4.0            # [S]
const DH_MARK_DAMAGE := 30.0         # [S] na 1. úrovni hrdiny
const DH_MARK_PER_LEVEL := 5.0       # [S]

## Pole mají jednu hodnotu pro každou úroveň schopnosti. Krajní hodnoty jsou
## schválené, mezistupně se dopočítávají rovnoměrně.
const ABILITIES := {
	"Q": {"name": "Rudý výboj", "ranks": 5, "damage": [80.0, 260.0], "cooldown": [6.0, 4.0],   # [S]
		"range": 1000.0, "width": 65.0, "speed": 1900.0, "cast": 0.22},                          # [S]
	"W": {"name": "Modrá tíha", "ranks": 5, "damage": [60.0, 220.0], "cooldown": [11.0, 9.0],  # [S]
		"slow": [0.25, 0.45],                                                                    # [S]
		"range": 850.0, "radius": 240.0, "delay": 0.35, "duration": 2.0, "ticks": 4, "cast": 0.2}, # [S]
	"E": {"name": "Pohlcení", "ranks": 5, "cooldown": [20.0, 14.0],                            # [S]
		"range": 500.0, "hidden": 0.45, "cast": 0.0},                                            # [S]
	"R": {"name": "Zatmění", "ranks": 3, "damage": [200.0, 450.0], "cooldown": [120.0, 80.0],  # [S]
		"range": 700.0, "radius": 340.0, "pull_time": 1.1, "pull_speed": 260.0, "cast": 0.3},    # [S]
}
const R_LEVELS := [6, 11, 16]        # [S]

# --- Úrovně, zlato a zkušenosti ----------------------------------------------
const MAX_LEVEL := 18                # [S]
const XP_FIRST := 260.0              # [S] z 1. na 2. úroveň
const XP_STEP := 90.0                # [S] o kolik víc stojí každá další
const XP_RADIUS := 1400.0            # [S] "poblíž"
const HERO_KILL_GOLD := 300.0        # [S]
const HERO_KILL_XP := 120.0          # [S]
const HERO_KILL_XP_PER_LEVEL := 40.0 # [S] podle úrovně poraženého
const FIRST_BLOOD_GOLD := 100.0      # [S] navíc za první zabití hrdiny v zápase
const STREAK_GOLD := [0.0, 50.0, 100.0, 150.0, 300.0]  # [S] navíc za 2. až 5. zabití v sérii
const STREAK_TIME := 10.0            # [S] do kdy musí přijít další zabití
const PENTA_TIME := 30.0             # [S] totéž pro páté zabití
const KILL_CREDIT_TIME := 10.0       # [S] dobije-li věž nebo minion
const RESPAWN_BASE := 6.0            # [S]
const RESPAWN_PER_LEVEL := 2.0       # [S]
const BASE_HEAL := 0.2               # [S] část max. životů za sekundu u místa oživení

# --- Výhled ------------------------------------------------------------------
const VISION_HERO := 1200.0          # [S] jak daleko odkrývá mapu
const VISION_MINION := 1000.0        # [S]
const VISION_STRUCTURE := 1200.0     # [S]

# --- Miniony -----------------------------------------------------------------
const FIRST_WAVE := 30.0             # [S]
const WAVE_EVERY := 30.0             # [S]
const SIEGE_EVERY := 3               # [S] každá kolikátá vlna má obléhacího
const MINION_SPEED := 325.0          # [S]
const MINION_HP_PER_WAVE := 0.02     # [S]
const MINION_DMG_PER_WAVE := 0.02    # [S]
const MINIONS := {                   # [S]
	"melee": {"count": 3, "hp": 470.0, "damage": 12.0, "period": 0.9, "range": 60.0, "gold": 21.0, "xp": 60.0, "radius": 45.0},
	"caster": {"count": 3, "hp": 300.0, "damage": 20.0, "period": 1.5, "range": 500.0, "gold": 14.0, "xp": 32.0, "radius": 40.0},
	"siege": {"count": 1, "hp": 850.0, "damage": 40.0, "period": 1.6, "range": 320.0, "gold": 60.0, "xp": 90.0, "radius": 60.0},
}

# --- Věže a jádro ------------------------------------------------------------
const TOWER_RANGE := 700.0           # [S]
const TOWER_PERIOD := 1.2            # [S]
const TOWER_HERO_RAMP := 0.25        # [S] o kolik zesílí každá další rána do téhož hrdiny
const TOWER_HERO_RAMP_MAX := 1.0     # [S]
const TOWER_GOLD := 200.0            # [S]
const TOWER_XP := 150.0              # [S]
const TOWERS := [                    # [S] od řeky k základně, poslední jsou dvě u jádra
	{"hp": 2200.0, "damage": 130.0},
	{"hp": 2400.0, "damage": 145.0},
	{"hp": 2600.0, "damage": 160.0},
	{"hp": 1900.0, "damage": 160.0},
]
const CORE_HP := 3200.0              # [S]

# --- Džungle -----------------------------------------------------------------
const CAMPS_START := 90.0            # [S]
const CAMP_RESPAWN := 135.0          # [S] po vyčištění
const CAMP_LEASH := 850.0            # [S] dál od tábora bestie hrdinu nehoní
const CAMP_HP_PER_MINUTE := 0.05     # [S] o kolik zesílí tábor s každou minutou zápasu
const CAMP_DMG_PER_MINUTE := 0.05    # [S]
const MONSTERS := {                  # [S]
	"small": {"count": 3, "hp": 260.0, "damage": 5.0, "period": 1.4, "range": 90.0, "speed": 340.0, "radius": 45.0, "gold": 25.0, "xp": 54.0},
	"blue": {"count": 1, "hp": 1000.0, "damage": 16.0, "period": 1.6, "range": 130.0, "speed": 340.0, "radius": 85.0, "gold": 100.0, "xp": 205.0},
	"red": {"count": 1, "hp": 1000.0, "damage": 16.0, "period": 1.6, "range": 130.0, "speed": 340.0, "radius": 85.0, "gold": 100.0, "xp": 205.0},
	"wanderer": {"count": 1, "hp": 900.0, "damage": 0.0, "period": 9.0, "range": 0.0, "speed": 110.0, "radius": 75.0, "gold": 70.0, "xp": 100.0},
	"lekron": {"count": 1, "hp": 9000.0, "damage": 120.0, "period": 2.4, "range": 700.0, "speed": 0.0, "radius": 190.0, "gold": 150.0, "xp": 300.0},
}
const BUFF_TIME := 90.0              # [S] modré i rudé posílení
const BLUE_COOLDOWN := 0.10          # [S] o kolik rychleji se obnovují schopnosti
const RED_SLOW := 0.10               # [S] zpomalení základním útokem
const RED_SLOW_TIME := 1.5           # [S] jak dlouho zpomalení po ráně trvá

const WANDERERS_START := 210.0       # [S]
const WANDERER_RESPAWN := 150.0      # [S]
const WANDERER_REVEAL := 60.0        # [S] jak dlouho je kus řeky odkrytý
const WANDERER_REVEAL_RADIUS := 1500.0  # [S]

const VENT_TIMES := [360.0, 660.0, 960.0]  # [S] výtrysky
const VENT_WARNING := 30.0           # [S]
const VENT_RADIUS := 450.0           # [S] kruh, ve kterém se hmota vstřebává
const VENT_CAPTURE := 15.0           # [S]
const VENT_DAMAGE := 0.03            # [S] celý tým, za každý výtrysk

const LEKRON_START := 1200.0         # [S]
const LEKRON_RESPAWN := 360.0        # [S]
const LEKRON_SLAM := 950.0           # [S] dosah úderu do země
const FORGE_TIME := 120.0            # [S] Lekronova výheň
const FORGE_ATTACK := 0.04           # [S] základní útoky hrdinů
const FORGE_MINION_HP := 0.20        # [S]
const FORGE_MINION_DMG := 0.15       # [S]
const FORGE_TOWER := 0.10            # [S] útoky na věže, hrdinové i miniony


## Hodnota mezi nejnižší a nejvyšší úrovní schopnosti.
static func at_rank(pair: Array, rank: int, ranks: int) -> float:
	if rank <= 1:
		return pair[0]
	return lerpf(pair[0], pair[1], float(rank - 1) / float(ranks - 1))


static func ability(slot: String, key: String, rank: int) -> float:
	return at_rank(ABILITIES[slot][key], rank, ABILITIES[slot]["ranks"])


static func xp_to_next(level: int) -> float:
	return XP_FIRST + XP_STEP * (level - 1)
