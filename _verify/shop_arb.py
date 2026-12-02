import io
import json

UI = {
    "shopTitle": ("Space shop", "空間商店", "空间商店", "Tienda del espacio", "Loja do espaço", "Boutique de l'espace", "Space-Shop", "Negozio dello spazio"),
    "shopSlotTheme": ("Themes", "主題", "主题", "Temas", "Temas", "Thèmes", "Themes", "Temi"),
    "shopSlotCallFrame": ("Call frames", "通話掛件", "通话挂件", "Marcos de llamada", "Molduras de chamada", "Cadres d'appel", "Anrufrahmen", "Cornici chiamata"),
    "shopSlotAvatarFrame": ("Avatar frames", "頭像框", "头像框", "Marcos de perfil", "Molduras de perfil", "Cadres de profil", "Profilrahmen", "Cornici profilo"),
    "shopSlotNameColor": ("Name colors", "名字顏色", "名字颜色", "Colores de nombre", "Cores do nome", "Couleurs de nom", "Namensfarben", "Colori del nome"),
    "shopBuy": ("Buy", "購買", "购买", "Comprar", "Comprar", "Acheter", "Kaufen", "Comprare"),
    "shopOwned": ("Owned", "已擁有", "已拥有", "En tu colección", "Já é seu", "Déjà à toi", "Schon deins", "Già tuo"),
    "shopEquip": ("Equip", "裝備", "装备", "Usar", "Usar", "Utiliser", "Anlegen", "Usa"),
    "shopEquipped": ("Equipped", "已裝備", "已装备", "En uso", "Em uso", "Utilisé", "Angelegt", "In uso"),
    "shopLevelLocked": ("Unlocks at Lv{n}", "Lv{n} 解鎖", "Lv{n} 解锁", "Se abre en el nivel {n}", "Libera no nível {n}", "Débloqué au niveau {n}", "Ab Level {n}", "Si sblocca al livello {n}"),
    "shopShortfall": ("Need {n} more", "還差 {n}", "还差 {n}", "Faltan {n}", "Faltam {n}", "Encore {n}", "Noch {n} nötig", "Mancano {n}"),
    "shopPurchased": ("Purchased", "已購買", "已购买", "Comprado", "Comprado", "Acheté", "Gekauft", "Acquistato"),
    "shopEmpty": ("Nothing in the shop yet.", "商店還沒有上架任何東西。", "商店还没有上架任何东西。", "Aún no hay nada en la tienda.", "Ainda não há nada na loja.", "Rien en boutique pour l'instant.", "Noch nichts im Shop.", "Ancora niente nel negozio."),
}

ITEMS = {
    "shopItemThemeMorningMist": ("Morning Mist", "晨霧", "晨雾", "Bruma matinal", "Névoa da manhã", "Brume du matin", "Morgennebel", "Foschia del mattino"),
    "shopItemThemeNightSail": ("Night Sail", "夜航", "夜航", "Navegación nocturna", "Navegação noturna", "Navigation nocturne", "Nachtfahrt", "Navigazione notturna"),
    "shopItemThemeWarmWood": ("Warm Wood", "暖木", "暖木", "Madera cálida", "Madeira quente", "Bois chaud", "Warmes Holz", "Legno caldo"),
    "shopItemThemeSnowfield": ("Snowfield", "雪原", "雪原", "Campo nevado", "Campo de neve", "Champ de neige", "Schneefeld", "Campo innevato"),
    "shopItemFrameEmber": ("Ember Frame", "餘燼框", "余烬框", "Marco de brasa", "Moldura de brasa", "Cadre braise", "Glutrahmen", "Cornice brace"),
    "shopItemFrameTide": ("Tide Frame", "潮汐框", "潮汐框", "Marco de marea", "Moldura de maré", "Cadre marée", "Gezeitenrahmen", "Cornice marea"),
    "shopItemFrameMoss": ("Moss Frame", "苔綠框", "苔绿框", "Marco de musgo", "Moldura de musgo", "Cadre mousse", "Moosrahmen", "Cornice muschio"),
    "shopItemFrameGold": ("Gold Frame", "金框", "金框", "Marco dorado", "Moldura dourada", "Cadre doré", "Goldrahmen", "Cornice dorata"),
    "shopItemAvatarRing": ("Plain Ring", "素圈", "素圈", "Anillo simple", "Anel simples", "Anneau sobre", "Schlichter Ring", "Anello semplice"),
    "shopItemAvatarGlow": ("Glow Ring", "光暈圈", "光晕圈", "Anillo de luz", "Anel de luz", "Anneau lumineux", "Leuchtring", "Anello luminoso"),
    "shopItemAvatarHalo": ("Halo Ring", "光環", "光环", "Anillo de halo", "Anel de halo", "Anneau halo", "Heiligenschein", "Anello alone"),
    "shopItemNameColorPack": ("Name Colors", "名字顏色包", "名字颜色包", "Colores de nombre", "Cores do nome", "Couleurs de nom", "Namensfarben", "Colori del nome"),
}

# 文件顺序：en, zh_Hant, zh, es, pt, fr, de, it
FILES = [
    ("lib/l10n/app_en.arb", 0),
    ("lib/l10n/app_zh_Hant.arb", 1),
    ("lib/l10n/app_zh.arb", 2),
    ("lib/l10n/app_es.arb", 3),
    ("lib/l10n/app_pt.arb", 4),
    ("lib/l10n/app_fr.arb", 5),
    ("lib/l10n/app_de.arb", 6),
    ("lib/l10n/app_it.arb", 7),
]

for path, idx in FILES:
    d = json.load(io.open(path, encoding="utf-8"))
    for k, v in UI.items():
        d[k] = v[idx]
    for k, v in ITEMS.items():
        d[k] = v[idx]
    if idx == 0:
        d["@shopLevelLocked"] = {"placeholders": {"n": {"type": "int"}}}
        d["@shopShortfall"] = {"placeholders": {"n": {"type": "int"}}}
    io.open(path, "w", encoding="utf-8", newline="\n").write(
        json.dumps(d, ensure_ascii=False, indent=2) + "\n"
    )
print("shop ARB：25 键 × 8 语种")
