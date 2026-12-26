# 5v5

MOBA pro Windows v enginu [Godot 4.8](https://godotengine.org). Tohle je první hratelná verze: Dark Horn proti počítačem ovládanému soupeři na střední linii. Grafika je dočasná, z jednoduchých tvarů.

## Otevření projektu

Stáhni Godot 4.8 (standardní verze), v něm zvol Import a vyber `project.godot`. Hra se spustí klávesou F5.

## Kde co je

| Místo | Co tam je |
|---|---|
| `scripts/balance.gd` | všechna čísla na jednom místě, schválená `[S]` a navržená `[N]` |
| `scripts/game.gd` | průběh zápasu, vlny minionů, poškození a odměny |
| `scripts/hero.gd`, `scripts/dark_horn.gd` | hrdina a schopnosti Dark Horna |
| `scripts/bot.gd` | soupeř ovládaný počítačem |
| `scripts/player.gd`, `scripts/camera_rig.gd` | ovládání a kamera |
| `scripts/models.gd`, `scripts/fx.gd`, `scripts/world.gd` | dočasné modely, efekty a prostředí |
| `dev/` | zkoušky, do hry ke stažení se nedostanou |

## Zkoušky a sestavení

```sh
godot --headless --path . --import
godot --headless --path . -- --dev --check     # pravidla a schválená čísla
godot --headless --path . -- --dev --sim=1     # celý zápas dvou botů
godot --path . -- --dev --input                # myš a klávesy, potřebuje okno
mkdir -p build/5v5
godot --headless --path . --export-release Windows build/5v5/5v5.exe
```

Písmo Cinzel je pod licencí SIL Open Font License 1.1, Godot pod licencí MIT.
