# 5v5

MOBA pro Windows v enginu [Godot 4.8](https://godotengine.org). Celá mapa pěti na pět: tři linie, džungle, řeka s výtryskem a Lekronem. Patnáct hrdinů, obchod s předměty a výběr hrdiny před zápasem. Každé z deseti míst může hrát člověk nebo počítač, nebo zůstat prázdné. Postavy jsou zatím z jednoduchých tvarů.

## Otevření projektu

Stáhni Godot 4.8 (standardní verze), v něm zvol Import a vyber `project.godot`. Hra se spustí klávesou F5.

## Kde co je

| Místo | Co tam je |
|---|---|
| `scripts/balance.gd` | všechna čísla na jednom místě, schválená `[S]` a navržená `[N]` |
| `scripts/game.gd` | průběh zápasu, vlny minionů, poškození a odměny |
| `scripts/arena.gd`, `scripts/nav.gd` | tvar mapy, místa věží a táborů, hledání cesty |
| `scripts/jungle.gd`, `scripts/monster.gd` | tábory, poutníci, výtrysk a Lekron |
| `scripts/hero.gd` | hrdina: úrovně, předměty, sesílání |
| `scripts/hero_data.gd`, `scripts/kits/` | čísla a schopnosti všech hrdinů |
| `scripts/items.gd`, `scripts/shop.gd` | předměty a okno obchodu |
| `scripts/extras.gd` | osm schopností na D a F |
| `scripts/match_setup.gd`, `scripts/hero_select.gd` | obsazení zápasu a výběr hrdiny |
| `scripts/bot.gd`, `scripts/bot_skills.gd`, `scripts/bot_shop.gd`, `scripts/team_plan.gd` | hráči řízení počítačem a jejich společný záměr |
| `scripts/player.gd`, `scripts/camera_rig.gd` | ovládání a kamera |
| `scripts/models.gd`, `scripts/hero_models.gd`, `scripts/hero_pose.gd`, `scripts/fx.gd`, `scripts/world.gd` | dočasné modely, efekty a prostředí |
| `scripts/uvod.gd`, `scripts/ucet/ucet.gd` | úvodní obrazovka, přihlášení a účty přes Firebase; bez klíče `KEY` je přihlášení vypnuté |
| `dev/` | zkoušky, do hry ke stažení se nedostanou |

## Zkoušky a sestavení

```sh
godot --headless --path . --import
godot --headless --path . -- --dev --check     # pravidla a schválená čísla
godot --headless --path . -- --dev --kits      # každá schopnost a každý předmět
godot --headless --path . -- --dev --sim=1     # celý zápas počítače, SOLO=1: rudí hrají každý sám
godot --headless --path . -- --dev --duels     # souboje jeden na jednoho
godot --headless --path . -- --dev --net-host     # hra po síti, druhá strana --net-join, výpisy porovná dev/porovnej.py
CO=red,fx-kiril godot --path . -- --dev --novinky=/tmp/n  # obrázky nových kouzel, příšer a efektů hrdinů
PART=0 godot --path . -- --dev --effects=/tmp/fx  # efekty všech schopností, PART 0 až 2
python3 dev/ikony/schopnosti.py                # obrázky schopností, potřebuje Chromium
python3 dev/falesna_firebase.py 9099 &        # napodobenina Firebase pro další řádek
godot --headless --path . dev/test_ucet.tscn   # účty a úvodní obrazovka
godot --path . -- --dev --input                # myš a klávesy, potřebuje okno
godot --headless --path . -- --dev --bake      # po změně tvaru mapy, pak znovu --import
cd dev/postavy && python3 prevod.py bastin model.glb ../../assets/postavy/bastin.glb  # postava z obrázku; zbraně a pohyby v boj.py
python3 ctyrnohy.py kanec model.glb ../../assets/prisery/red.glb                       # čtyřnohá příšera
python3 nahled.py postava.glb obr.png klid,beh,uder1                                  # pohyby bez spuštění hry
mkdir -p build/5v5
godot --headless --path . --export-release Windows build/5v5/5v5.exe
```

Písmo Cinzel je pod licencí SIL Open Font License 1.1, Godot pod licencí MIT.
