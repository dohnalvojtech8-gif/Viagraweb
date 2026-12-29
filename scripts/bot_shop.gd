class_name BotShop
## Nákupy počítačem řízených hráčů podle doporučených předmětů hrdiny.


## Který velký předmět si teď pořizuje. Obranu bere dřív podle toho, co ho zraňuje víc.
static func next_item(h: Hero) -> String:
	var wanted: Array = h.data["items"]
	for id: String in wanted:
		if id in h.items:
			continue
		var kind: String = Items.ALL[id]["kind"]
		if kind in ["armor", "resist"]:
			var other := "resist" if kind == "armor" else "armor"
			var need := "resist" if h.ability_taken > h.attack_taken else "armor"
			if kind != need:
				for alt: String in wanted:
					if alt not in h.items and Items.ALL[alt]["kind"] == other:
						return alt
		return id
	return ""


## Kolik zlata chybí do dalšího kusu. INF, když už má všechno.
static func missing(h: Hero) -> float:
	var id := next_item(h)
	return Items.cost(id, h.items) - h.gold if id != "" else INF


static func visit(h: Hero) -> void:
	for i in 12:
		var id := next_item(h)
		if id == "":
			break
		if h.items.size() >= Hero.ITEM_SLOTS and "lektvar" in h.items and Items.ALL[id]["from"] not in h.items:
			h.order_sell(h.items.find("lektvar"))
		if h.order_buy(id):
			continue
		var base: String = Items.ALL[id]["from"]
		if base in h.items or not h.order_buy(base):
			break
	while h.potions < 2 and h.level < 10 and h.items.size() < Hero.ITEM_SLOTS and h.order_buy("lektvar"):
		pass
