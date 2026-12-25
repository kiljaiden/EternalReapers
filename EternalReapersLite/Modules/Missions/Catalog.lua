if EternalReapersLite.reposo then return end --[[
    Modules/Missions/Catalog.lua - todas las misiones de la hermandad, por rareza (como la calidad de los objetos).
      común (blanca) · inusual (verde) · rara (azul)   -> semanales: el addon elige solo las de cada semana
      épica (morada, cadena de 5) · legendaria (naranja, cadena de 10) -> siempre activas, con título al final
    Las legendarias no llevan pasos de fabricación (decisión del usuario).

    Paso: { t = tipo, goal = n, raid?, boss?, mode?, item?, achv?, text }
      KILL   matar a un jefe (raid, boss, mode? "10N"/"25N"/"10H"/"25H")    RAID   jefes de una banda (raid)
      ATTEND bandas de la hermandad asistidas    LFG    mazmorras del buscador     BG   campos de batalla ganados
      HK     muertes con honor                   DAILY  misiones diarias           ITEM tener N de un objeto (item)
      ACHV   conseguir un logro (achv)           DONATE donaciones al banco        MANUAL lo confirma un oficial
    Plantilla: { key, rarity, cat, title, desc?, ec, title_reward? = { name, color, fmt? }, steps = {..} }
]]
local ER = EternalReapers

local C = {}
ER.MissionCatalog = C

C.RARITY = {
    common = { text = "Común", color = { 1, 1, 1 }, hex = "ffffff", order = 1 },
    uncommon = { text = "Inusual", color = { 0.12, 1, 0 }, hex = "1eff00", order = 2 },
    rare = { text = "Rara", color = { 0, 0.44, 0.87 }, hex = "0070dd", order = 3 },
    epic = { text = "Épica", color = { 0.64, 0.21, 0.93 }, hex = "a335ee", order = 4 },
    legendary = { text = "Legendaria", color = { 1, 0.5, 0 }, hex = "ff8000", order = 5 },
}
C.RARITIES = { "legendary", "epic", "rare", "uncommon", "common" }
C.CATS = { raid = "Bandas", dungeon = "Mazmorras", pvp = "JcJ", daily = "Diarias", gather = "Recolección", guild = "Hermandad", achv = "Logros" }
-- Cuántas semanales salen cada semana
C.WEEKLY = { common = 5, uncommon = 4, rare = 3 }

-- Objetos de 3.3.5
local SARONITE, TITANIUM, COBALT = 36912, 36910, 36909
local LOTUS, LICHBLOOM, ICETHORN, ADDER, GOLDCLOVER = 36908, 36905, 36906, 36903, 36901
local DUST, DREAM, ABYSS = 34054, 34052, 34057
local LEATHER, FUR, FROSTWEAVE = 33568, 44128, 33470
local ORB, PRIMORDIAL, VALANYR, EMBLEM = 43102, 49908, 45038, 49426

local function kill(raid, boss, text, mode) return { t = "KILL", raid = raid, boss = boss, mode = mode, goal = 1, text = text } end
local function n(t, goal, text) return { t = t, goal = goal, text = text } end
local function item(id, goal, text) return { t = "ITEM", item = id, goal = goal, text = text } end

local LIST = {}
local function add(rarity, cat, key, title, ec, steps, extra)
    local t = { key = key, rarity = rarity, cat = cat, title = title, ec = ec, steps = steps }
    for k, v in pairs(extra or {}) do t[k] = v end
    LIST[#LIST + 1] = t
end
local function one(rarity, cat, key, title, ec, step) step.text = step.text or title add(rarity, cat, key, title, ec, { step }) end

-- Comunes (blancas) ------------------------------------------------------------------------------------------------
one("common", "raid", "c_marrow", "Rompe los huesos de Lord Tuétano", 10, kill("ICC", "marrowgar"))
one("common", "raid", "c_dw", "Calla a Lady Susurramuerte", 10, kill("ICC", "deathwhisper"))
one("common", "raid", "c_gunship", "Gana la batalla de las cañoneras", 10, kill("ICC", "gunship"))
one("common", "raid", "c_saurfang", "Derrota a Libramorte Colmillosauro", 15, kill("ICC", "saurfang"))
one("common", "raid", "c_festergut", "Derrota a Panzachancro", 15, kill("ICC", "festergut"))
one("common", "raid", "c_rotface", "Derrota a Carapútrea", 15, kill("ICC", "rotface"))
one("common", "raid", "c_onyxia", "Derrota a Onyxia", 10, kill("ONY", "onyxia"))
one("common", "raid", "c_toravon", "Derrota a Toravon el Vigía de hielo", 10, kill("VOA", "toravon"))
one("common", "raid", "c_koralon", "Derrota a Koralon el Vigía en llamas", 10, kill("VOA", "koralon"))
one("common", "raid", "c_sarth", "Derrota a Sartharion", 8, kill("OS", "sartharion"))
one("common", "raid", "c_maly", "Derrota a Malygos", 8, kill("EOE", "malygos"))
one("common", "raid", "c_kt", "Derrota a Kel'Thuzad", 8, kill("NAXX", "kelthuzad"))
one("common", "raid", "c_anub", "Derrota a Anub'arak en el Coliseo", 15, kill("TOC", "anubarak"))
one("common", "raid", "c_attend2", "Ven a 2 bandas de la hermandad", 20, n("ATTEND", 2, "Bandas de la hermandad"))
one("common", "dungeon", "c_lfg3", "3 mazmorras con el buscador", 10, n("LFG", 3, "Mazmorras del buscador"))
one("common", "dungeon", "c_lfg5", "5 mazmorras con el buscador", 12, n("LFG", 5, "Mazmorras del buscador"))
one("common", "pvp", "c_bg3", "Gana 3 campos de batalla", 10, n("BG", 3, "Victorias"))
one("common", "pvp", "c_hk100", "100 muertes con honor", 10, n("HK", 100, "Muertes con honor"))
one("common", "daily", "c_daily10", "Completa 10 misiones diarias", 10, n("DAILY", 10, "Diarias"))
one("common", "daily", "c_daily5", "Completa 5 misiones diarias", 6, n("DAILY", 5, "Diarias"))
one("common", "gather", "c_lotus", "Reúne 5 lotos de escarcha", 8, item(LOTUS, 5, "Loto de escarcha"))
one("common", "gather", "c_saronite", "Reúne 60 menas de saronita", 8, item(SARONITE, 60, "Mena de saronita"))
one("common", "gather", "c_cobalt", "Reúne 40 menas de cobalto", 6, item(COBALT, 40, "Mena de cobalto"))
one("common", "gather", "c_goldclover", "Reúne 40 tréboles de oro", 6, item(GOLDCLOVER, 40, "Trébol de oro"))
one("common", "gather", "c_adder", "Reúne 40 lenguas de víbora", 6, item(ADDER, 40, "Lengua de víbora"))
one("common", "gather", "c_leather", "Reúne 60 pieles de Boreal", 6, item(LEATHER, 60, "Piel de Boreal"))
one("common", "gather", "c_frostweave", "Reúne 100 telas de escarcha", 6, item(FROSTWEAVE, 100, "Tela de escarcha"))
one("common", "gather", "c_dust", "Reúne 20 polvos infinitos", 8, item(DUST, 20, "Polvo infinito"))
one("common", "gather", "c_emblems", "Junta 30 Emblemas de escarcha", 10, item(EMBLEM, 30, "Emblemas de escarcha"))
one("common", "guild", "c_donate", "Haz una donación al banco de la hermandad", 8, n("DONATE", 1, "Donaciones (las confirma un oficial)"))

-- Inusuales (verdes) ------------------------------------------------------------------------------------------------
one("uncommon", "raid", "u_putricide", "Detén al Profesor Putricidio", 18, kill("ICC", "putricide"))
one("uncommon", "raid", "u_lanathel", "Acaba con la Reina de Sangre", 18, kill("ICC", "lanathel"))
one("uncommon", "raid", "u_sindragosa", "Derriba a Sindragosa", 20, kill("ICC", "sindragosa"))
one("uncommon", "raid", "u_princes", "Vence al Consejo de los Príncipes", 16, kill("ICC", "princes"))
one("uncommon", "raid", "u_valithria", "Salva a Valithria Caminasueños", 16, kill("ICC", "valithria"))
one("uncommon", "raid", "u_archavon", "Vacía la Cámara de Archavon", 10, kill("VOA", "archavon"))
one("uncommon", "raid", "u_emalon", "Derrota a Emalon el Vigía de la tormenta", 10, kill("VOA", "emalon"))
one("uncommon", "raid", "u_ignis", "Apaga la caldera de Ignis", 12, kill("ULD", "ignis"))
one("uncommon", "raid", "u_xt", "Desmonta al Desarmador XA-002", 12, kill("ULD", "xt002"))
one("uncommon", "raid", "u_kologarn", "Derrota a Kologarn", 12, kill("ULD", "kologarn"))
one("uncommon", "raid", "u_yogg", "Enfréntate a Yogg-Saron", 20, kill("ULD", "yoggsaron"))
one("uncommon", "raid", "u_halion", "Derrota a Halion", 20, kill("RS", "halion"))
one("uncommon", "raid", "u_sapphiron", "Derrota a Sapphiron", 12, kill("NAXX", "sapphiron"))
one("uncommon", "raid", "u_ony25", "Derrota a Onyxia en 25", 15, kill("ONY", "onyxia", nil, "25N"))
one("uncommon", "raid", "u_sarth25", "Derrota a Sartharion en 25", 12, kill("OS", "sartharion", nil, "25N"))
one("uncommon", "raid", "u_icc4", "4 jefes de la Ciudadela", 20, { t = "RAID", raid = "ICC", goal = 4, text = "Jefes de ICC" })
one("uncommon", "raid", "u_attend3", "Ven a 3 bandas de la hermandad", 30, n("ATTEND", 3, "Bandas de la hermandad"))
one("uncommon", "dungeon", "u_lfg7", "Una mazmorra del buscador cada día (7)", 18, n("LFG", 7, "Mazmorras del buscador"))
one("uncommon", "dungeon", "u_lfg10", "10 mazmorras con el buscador", 20, n("LFG", 10, "Mazmorras del buscador"))
one("uncommon", "pvp", "u_bg5", "Gana 5 campos de batalla", 15, n("BG", 5, "Victorias"))
one("uncommon", "pvp", "u_bg8", "Gana 8 campos de batalla", 18, n("BG", 8, "Victorias"))
one("uncommon", "pvp", "u_hk250", "250 muertes con honor", 18, n("HK", 250, "Muertes con honor"))
one("uncommon", "daily", "u_daily15", "Completa 15 misiones diarias", 15, n("DAILY", 15, "Diarias"))
one("uncommon", "daily", "u_daily25", "Completa 25 misiones diarias", 20, n("DAILY", 25, "Diarias"))
one("uncommon", "gather", "u_lotus", "Reúne 10 lotos de escarcha", 15, item(LOTUS, 10, "Loto de escarcha"))
one("uncommon", "gather", "u_lichbloom", "Reúne 60 flores exánimes", 12, item(LICHBLOOM, 60, "Flor exánime"))
one("uncommon", "gather", "u_icethorn", "Reúne 40 espinos de hielo", 12, item(ICETHORN, 40, "Espino de hielo"))
one("uncommon", "gather", "u_titanium", "Reúne 20 menas de titanio", 15, item(TITANIUM, 20, "Mena de titanio"))
one("uncommon", "gather", "u_orbs", "Consigue 3 orbes congelados", 15, item(ORB, 3, "Orbe congelado"))
one("uncommon", "gather", "u_dust", "Reúne 40 polvos infinitos", 12, item(DUST, 40, "Polvo infinito"))
one("uncommon", "guild", "u_newbie", "Lleva a un miembro nuevo a su primera banda", 20, n("MANUAL", 1, "Lo confirma un oficial"))

-- Raras (azules) ----------------------------------------------------------------------------------------------------
one("rare", "raid", "r_lichking", "Derrota al Rey Exánime", 45, kill("ICC", "lichking"))
one("rare", "raid", "r_lk10h", "El Rey Exánime en heroico (10)", 60, kill("ICC", "lichking", nil, "10H"))
one("rare", "raid", "r_lk25h", "El Rey Exánime en heroico (25)", 80, kill("ICC", "lichking", nil, "25H"))
one("rare", "raid", "r_halion10h", "Halion en heroico (10)", 50, kill("RS", "halion", nil, "10H"))
one("rare", "raid", "r_halion25h", "Halion en heroico (25)", 70, kill("RS", "halion", nil, "25H"))
one("rare", "raid", "r_sindra_h", "Sindragosa en heroico (25)", 45, kill("ICC", "sindragosa", nil, "25H"))
one("rare", "raid", "r_putri_h", "Putricidio en heroico (25)", 40, kill("ICC", "putricide", nil, "25H"))
one("rare", "raid", "r_lana_h", "La Reina de Sangre en heroico (25)", 40, kill("ICC", "lanathel", nil, "25H"))
one("rare", "raid", "r_anub25h", "Anub'arak en heroico (25)", 40, kill("TOC", "anubarak", nil, "25H"))
one("rare", "raid", "r_algalon", "Derrota a Algalon el Observador", 45, kill("ULD", "algalon"))
one("rare", "raid", "r_vezax", "Derrota al General Vezax", 25, kill("ULD", "vezax"))
one("rare", "raid", "r_maly25", "Derrota a Malygos en 25", 25, kill("EOE", "malygos", nil, "25N"))
one("rare", "raid", "r_icc8", "8 jefes de la Ciudadela esta semana", 40, { t = "RAID", raid = "ICC", goal = 8, text = "Jefes de ICC" })
one("rare", "raid", "r_ulduar6", "6 jefes de Ulduar", 30, { t = "RAID", raid = "ULD", goal = 6, text = "Jefes de Ulduar" })
one("rare", "raid", "r_naxx15", "Naxxramas completo", 30, { t = "RAID", raid = "NAXX", goal = 15, text = "Jefes de Naxxramas" })
one("rare", "raid", "r_toc5", "La Prueba del Cruzado completa", 30, { t = "RAID", raid = "TOC", goal = 5, text = "Jefes de la Prueba" })
one("rare", "raid", "r_attend4", "Ven a 4 bandas de la hermandad", 45, n("ATTEND", 4, "Bandas de la hermandad"))
one("rare", "raid", "r_attend5", "Ven a 5 bandas de la hermandad", 55, n("ATTEND", 5, "Bandas de la hermandad"))
one("rare", "dungeon", "r_lfg20", "20 mazmorras con el buscador", 35, n("LFG", 20, "Mazmorras del buscador"))
one("rare", "pvp", "r_bg15", "Gana 15 campos de batalla", 35, n("BG", 15, "Victorias"))
one("rare", "pvp", "r_hk750", "750 muertes con honor", 40, n("HK", 750, "Muertes con honor"))
one("rare", "daily", "r_daily40", "Completa 40 misiones diarias", 40, n("DAILY", 40, "Diarias"))
one("rare", "gather", "r_orb10", "Consigue 10 orbes congelados", 35, item(ORB, 10, "Orbe congelado"))
one("rare", "gather", "r_saronite250", "Reúne 250 menas de saronita", 35, item(SARONITE, 250, "Mena de saronita"))
one("rare", "gather", "r_primordial", "Consigue una saronita primordial", 40, item(PRIMORDIAL, 1, "Saronita primordial"))
one("rare", "guild", "r_recruit", "Trae un nuevo miembro a la hermandad", 30, n("MANUAL", 1, "Lo confirma un oficial"))

-- Épicas (cadena de 5, título) --------------------------------------------------------------------------------------
local E = "epic"
local function title(name, fmt) return { name = name, fmt = fmt } end
add(E, "raid", "e_vault", "Guardián de la Cámara", 45, {
    kill("VOA", "archavon", "Archavon el Vigía de piedra"), kill("VOA", "emalon", "Emalon el Vigía de la tormenta"),
    kill("VOA", "koralon", "Koralon el Vigía en llamas"), kill("VOA", "toravon", "Toravon el Vigía de hielo"),
    kill("VOA", "toravon", "Toravon en 25", "25N") }, { desc = "Los cuatro guardianes de la Cámara de Archavon.", title_reward = title("Guardián", "Guardián %s") })
add(E, "raid", "e_plague", "Los Talleres de la Plaga", 55, {
    kill("ICC", "marrowgar", "Lord Tuétano"), kill("ICC", "deathwhisper", "Lady Susurramuerte"), kill("ICC", "festergut", "Panzachancro"),
    kill("ICC", "rotface", "Carapútrea"), kill("ICC", "putricide", "Profesor Putricidio") },
    { desc = "Abre camino por la Ciudadela hasta el laboratorio de Putricidio.", title_reward = title("el Purgador", "%s el Purgador") })
add(E, "raid", "e_crimson", "El Salón Carmesí", 55, {
    kill("ICC", "gunship", "Batalla de las cañoneras"), kill("ICC", "saurfang", "Libramorte Colmillosauro"),
    kill("ICC", "princes", "Consejo de los Príncipes de Sangre"), kill("ICC", "lanathel", "Reina de Sangre Lana'thel"),
    kill("ICC", "lanathel", "Lana'thel en heroico (25)", "25H") }, { desc = "Acaba con la sangre de la Ciudadela.", title_reward = title("el Cazavampiros", "%s el Cazavampiros") })
add(E, "raid", "e_frostwing", "Las Estancias de Alaescarcha", 60, {
    kill("ICC", "valithria", "Salvar a Valithria"), kill("ICC", "sindragosa", "Sindragosa"),
    kill("ICC", "sindragosa", "Sindragosa en heroico (25)", "25H"), kill("ICC", "lichking", "El Rey Exánime"),
    n("ATTEND", 2, "2 bandas más de la hermandad") }, { desc = "Salva a Valithria, abate a Sindragosa y sube al Trono Helado.", title_reward = title("de Alaescarcha", "%s de Alaescarcha") })
add(E, "raid", "e_spiders", "El Arrabal Arácnido y la Plaga", 40, {
    kill("NAXX", "anubrekhan", "Anub'Rekhan"), kill("NAXX", "faerlina", "Gran Viuda Faerlina"), kill("NAXX", "maexxna", "Maexxna"),
    kill("NAXX", "noth", "Noth el Pesteador"), kill("NAXX", "heigan", "Heigan el Impuro") }, { title_reward = title("el Exterminador", "%s el Exterminador") })
add(E, "raid", "e_military", "El Arrabal Militar y de las Construcciones", 45, {
    kill("NAXX", "razuvious", "Instructor Razuvious"), kill("NAXX", "gothik", "Gothik el Cosechador"), kill("NAXX", "horsemen", "Los Cuatro Jinetes"),
    kill("NAXX", "patchwerk", "Remendejo"), kill("NAXX", "thaddius", "Thaddius") }, { title_reward = title("el Desguazador", "%s el Desguazador") })
add(E, "raid", "e_keepers", "Los Guardianes de Ulduar", 60, {
    kill("ULD", "freya", "Liberar a Freya"), kill("ULD", "hodir", "Liberar a Hodir"), kill("ULD", "thorim", "Liberar a Thorim"),
    kill("ULD", "mimiron", "Liberar a Mimiron"), kill("ULD", "yoggsaron", "Yogg-Saron") }, { title_reward = title("Amigo de los Guardianes", "%s, Amigo de los Guardianes") })
add(E, "raid", "e_siege", "El Asedio de Ulduar", 45, {
    kill("ULD", "leviathan", "Leviatán de llamas"), kill("ULD", "ignis", "Ignis el Maestro de la Caldera"), kill("ULD", "razorscale", "Tajoescama"),
    kill("ULD", "ironcouncil", "La Asamblea de Hierro"), kill("ULD", "kologarn", "Kologarn") }, { title_reward = title("el Asediador", "%s el Asediador") })
add(E, "raid", "e_crusader", "La Prueba del Cruzado", 50, {
    kill("TOC", "beasts", "Las bestias de Rasganorte"), kill("TOC", "jaraxxus", "Lord Jaraxxus"), kill("TOC", "champions", "Campeones de las facciones"),
    kill("TOC", "twins", "Gemelas Val'kyr"), kill("TOC", "anubarak", "Anub'arak") }, { title_reward = title("Cruzado", "Cruzado %s") })
add(E, "raid", "e_toc25h", "Gran Cruzado", 70, {
    kill("TOC", "beasts", "Bestias en heroico (25)", "25H"), kill("TOC", "jaraxxus", "Jaraxxus en heroico (25)", "25H"),
    kill("TOC", "champions", "Campeones en heroico (25)", "25H"), kill("TOC", "twins", "Gemelas en heroico (25)", "25H"),
    kill("TOC", "anubarak", "Anub'arak en heroico (25)", "25H") }, { title_reward = title("Gran Cruzado", "Gran Cruzado %s") })
add(E, "raid", "e_dragons", "Matadragones", 60, {
    kill("ONY", "onyxia", "Onyxia"), kill("OS", "sartharion", "Sartharion"), kill("EOE", "malygos", "Malygos"),
    kill("ICC", "sindragosa", "Sindragosa"), kill("RS", "halion", "Halion") }, { title_reward = title("Matadragones", "%s Matadragones") })
add(E, "raid", "e_twilight", "El Sagrario de Fuego", 60, {
    kill("OS", "sartharion", "Sartharion"), kill("RS", "halion", "Halion (10)", "10N"), kill("RS", "halion", "Halion (25)", "25N"),
    kill("RS", "halion", "Halion en heroico (10)", "10H"), kill("RS", "halion", "Halion en heroico (25)", "25H") }, { title_reward = title("el Crepuscular", "%s el Crepuscular") })
add(E, "gather", "e_gatherer", "Recolector de Rasganorte", 45, {
    item(COBALT, 40, "40 menas de cobalto"), item(SARONITE, 80, "80 menas de saronita"), item(ADDER, 40, "40 lenguas de víbora"),
    item(ICETHORN, 40, "40 espinos de hielo"), item(TITANIUM, 25, "25 menas de titanio") }, { title_reward = title("el Recolector", "%s el Recolector") })
add(E, "gather", "e_enchanter", "Polvo de estrellas", 40, {
    item(DUST, 20, "20 polvos infinitos"), item(DREAM, 5, "5 fragmentos de sueño"), item(DUST, 40, "40 polvos infinitos"),
    item(DREAM, 10, "10 fragmentos de sueño"), item(ABYSS, 3, "3 cristales del abismo") }, { title_reward = title("el Arcanista", "%s el Arcanista") })
add(E, "daily", "e_dailies", "Siempre al pie del cañón", 40, {
    n("DAILY", 5, "5 diarias"), n("DAILY", 10, "10 diarias más"), n("DAILY", 15, "15 diarias más"), n("DAILY", 20, "20 diarias más"),
    n("DAILY", 25, "25 diarias más") }, { title_reward = title("el Constante", "%s el Constante") })
add(E, "pvp", "e_gladiator", "Gladiador de campo", 45, {
    n("HK", 100, "100 muertes con honor"), n("HK", 200, "200 más"), n("HK", 300, "300 más"), n("HK", 400, "400 más"), n("HK", 500, "500 más") },
    { title_reward = title("Gladiador", "Gladiador %s") })
add(E, "pvp", "e_warlord", "Señor de la guerra", 50, {
    n("BG", 3, "3 victorias"), n("HK", 200, "200 muertes con honor"), n("BG", 6, "6 victorias"), n("HK", 400, "400 muertes con honor"),
    n("BG", 10, "10 victorias") }, { title_reward = title("Señor de la guerra", "Señor de la guerra %s") })
add(E, "dungeon", "e_dungeons", "Veterano de mazmorras", 45, {
    n("LFG", 5, "5 mazmorras"), n("LFG", 10, "10 más"), n("LFG", 15, "15 más"), n("DAILY", 10, "10 diarias"), n("LFG", 20, "20 mazmorras más") },
    { title_reward = title("el Veterano", "%s el Veterano") })
add(E, "guild", "e_rookie", "Bienvenido a los Segadores", 35, {
    n("LFG", 3, "3 mazmorras con el buscador"), n("DAILY", 5, "5 misiones diarias"), n("ATTEND", 1, "Tu primera banda de la hermandad"),
    n("DONATE", 1, "Una donación al banco"), n("MANUAL", 1, "Participar en un evento (lo confirma un oficial)") },
    { desc = "Para los nuevos: conoce la hermandad haciendo un poco de todo.", title_reward = title("Segador", "Segador %s") })
add(E, "guild", "e_pillar", "Pilar de la hermandad", 60, {
    n("ATTEND", 1, "Una banda de la hermandad"), n("ATTEND", 2, "Dos bandas más"), n("DAILY", 15, "15 diarias"),
    n("ATTEND", 3, "Tres bandas más"), n("MANUAL", 1, "Ayudar a un compañero (lo confirma un oficial)") },
    { title_reward = title("Pilar de los Segadores", "%s, Pilar de los Segadores") })

-- Legendarias (cadena de 10, título, sin fabricación) ----------------------------------------------------------------
local L = "legendary"
local function icc(mode, suffix)
    return { kill("ICC", "marrowgar", "Lord Tuétano" .. suffix, mode), kill("ICC", "deathwhisper", "Lady Susurramuerte" .. suffix, mode),
        kill("ICC", "gunship", "Batalla de las cañoneras" .. suffix, mode), kill("ICC", "saurfang", "Libramorte" .. suffix, mode),
        kill("ICC", "festergut", "Panzachancro" .. suffix, mode), kill("ICC", "rotface", "Carapútrea" .. suffix, mode),
        kill("ICC", "putricide", "Putricidio" .. suffix, mode), kill("ICC", "lanathel", "Lana'thel" .. suffix, mode),
        kill("ICC", "sindragosa", "Sindragosa" .. suffix, mode), kill("ICC", "lichking", "El Rey Exánime" .. suffix, mode) }
end
add(L, "raid", "l_lichking", "La caída del Rey Exánime", 150, icc(nil, ""), { desc = "Toda la Ciudadela, jefe a jefe.", title_reward = title("Azote del Exánime", "%s, Azote del Exánime") })
add(L, "raid", "l_icc25", "El ejército de la Ciudadela", 160, icc("25N", " (25)"), { desc = "La Ciudadela entera con la banda grande.", title_reward = title("Comandante", "Comandante %s") })
add(L, "raid", "l_icc10h", "La Corona de Hielo heroica (10)", 200, icc("10H", " en heroico"), { title_reward = title("el Implacable", "%s el Implacable") })
add(L, "raid", "l_icc25h", "La Corona de Hielo heroica (25)", 250, icc("25H", " en heroico"), { desc = "Para los mejores de la hermandad.", title_reward = title("el Indomable", "%s el Indomable") })
add(L, "raid", "l_naxx", "El fin de Kel'Thuzad", 110, {
    kill("NAXX", "patchwerk", "Remendejo"), kill("NAXX", "grobbulus", "Grobbulus"), kill("NAXX", "gluth", "Gluth"), kill("NAXX", "thaddius", "Thaddius"),
    kill("NAXX", "anubrekhan", "Anub'Rekhan"), kill("NAXX", "maexxna", "Maexxna"), kill("NAXX", "loatheb", "Loatheb"),
    kill("NAXX", "horsemen", "Los Cuatro Jinetes"), kill("NAXX", "sapphiron", "Sapphiron"), kill("NAXX", "kelthuzad", "Kel'Thuzad") },
    { title_reward = title("Libertador de Naxxramas", "%s, Libertador de Naxxramas") })
add(L, "raid", "l_ulduar", "Los secretos de Ulduar", 140, {
    kill("ULD", "leviathan", "Leviatán de llamas"), kill("ULD", "ignis", "Ignis"), kill("ULD", "razorscale", "Tajoescama"),
    kill("ULD", "ironcouncil", "La Asamblea de Hierro"), kill("ULD", "kologarn", "Kologarn"), kill("ULD", "hodir", "Hodir"),
    kill("ULD", "thorim", "Thorim"), kill("ULD", "freya", "Freya"), kill("ULD", "mimiron", "Mimiron"), kill("ULD", "yoggsaron", "Yogg-Saron") },
    { title_reward = title("Guardián de Ulduar", "%s, Guardián de Ulduar") })
add(L, "raid", "l_uld25", "Ulduar en 25", 150, {
    kill("ULD", "leviathan", "Leviatán (25)", "25N"), kill("ULD", "razorscale", "Tajoescama (25)", "25N"), kill("ULD", "ignis", "Ignis (25)", "25N"),
    kill("ULD", "ironcouncil", "Asamblea de Hierro (25)", "25N"), kill("ULD", "kologarn", "Kologarn (25)", "25N"), kill("ULD", "auriaya", "Auriaya (25)", "25N"),
    kill("ULD", "hodir", "Hodir (25)", "25N"), kill("ULD", "freya", "Freya (25)", "25N"), kill("ULD", "mimiron", "Mimiron (25)", "25N"),
    kill("ULD", "yoggsaron", "Yogg-Saron (25)", "25N") }, { title_reward = title("el Conquistador", "%s el Conquistador") })
add(L, "raid", "l_algalon", "El Observador Celestial", 150, {
    kill("ULD", "ironcouncil", "La Asamblea de Hierro"), kill("ULD", "kologarn", "Kologarn"), kill("ULD", "auriaya", "Auriaya"),
    kill("ULD", "hodir", "Hodir"), kill("ULD", "thorim", "Thorim"), kill("ULD", "freya", "Freya"), kill("ULD", "mimiron", "Mimiron"),
    kill("ULD", "vezax", "General Vezax"), kill("ULD", "yoggsaron", "Yogg-Saron"), kill("ULD", "algalon", "Algalon el Observador") },
    { title_reward = title("Estrella Caída", "Estrella Caída %s") })
add(L, "raid", "l_coliseum", "El Campeón del Coliseo", 180, {
    kill("TOC", "beasts", "Bestias en heroico (10)", "10H"), kill("TOC", "jaraxxus", "Jaraxxus en heroico (10)", "10H"),
    kill("TOC", "champions", "Campeones en heroico (10)", "10H"), kill("TOC", "twins", "Gemelas en heroico (10)", "10H"),
    kill("TOC", "anubarak", "Anub'arak en heroico (10)", "10H"), kill("TOC", "beasts", "Bestias en heroico (25)", "25H"),
    kill("TOC", "jaraxxus", "Jaraxxus en heroico (25)", "25H"), kill("TOC", "champions", "Campeones en heroico (25)", "25H"),
    kill("TOC", "twins", "Gemelas en heroico (25)", "25H"), kill("TOC", "anubarak", "Anub'arak en heroico (25)", "25H") },
    { title_reward = title("Campeón del Coliseo", "%s, Campeón del Coliseo") })
add(L, "raid", "l_dragonlord", "Señor de los Dragones", 170, {
    kill("ONY", "onyxia", "Onyxia (10)", "10N"), kill("ONY", "onyxia", "Onyxia (25)", "25N"), kill("OS", "sartharion", "Sartharion (10)", "10N"),
    kill("OS", "sartharion", "Sartharion (25)", "25N"), kill("EOE", "malygos", "Malygos (10)", "10N"), kill("EOE", "malygos", "Malygos (25)", "25N"),
    kill("ICC", "sindragosa", "Sindragosa (25)", "25N"), kill("RS", "halion", "Halion (25)", "25N"),
    kill("RS", "halion", "Halion en heroico (10)", "10H"), kill("RS", "halion", "Halion en heroico (25)", "25H") },
    { title_reward = title("Señor de los Dragones", "%s, Señor de los Dragones") })
add(L, "raid", "l_twilightlord", "Señor del Crepúsculo", 160, {
    kill("OS", "sartharion", "Sartharion (10)", "10N"), kill("OS", "sartharion", "Sartharion (25)", "25N"), kill("RS", "halion", "Halion (10)", "10N"),
    kill("RS", "halion", "Halion (25)", "25N"), kill("RS", "halion", "Halion en heroico (10)", "10H"),
    kill("ICC", "sindragosa", "Sindragosa en heroico (10)", "10H"), kill("ICC", "sindragosa", "Sindragosa en heroico (25)", "25H"),
    kill("RS", "halion", "Halion en heroico (25)", "25H"), kill("ICC", "lichking", "El Rey Exánime en heroico (10)", "10H"),
    kill("ICC", "lichking", "El Rey Exánime en heroico (25)", "25H") }, { title_reward = title("Señor del Crepúsculo", "Señor del Crepúsculo %s") })
add(L, "raid", "l_tour", "La gira de Rasganorte", 140, {
    kill("NAXX", "kelthuzad", "Kel'Thuzad"), kill("OS", "sartharion", "Sartharion"), kill("EOE", "malygos", "Malygos"),
    kill("VOA", "toravon", "Toravon"), kill("ONY", "onyxia", "Onyxia"), kill("ULD", "yoggsaron", "Yogg-Saron"),
    kill("TOC", "anubarak", "Anub'arak"), kill("ULD", "algalon", "Algalon"), kill("RS", "halion", "Halion"), kill("ICC", "lichking", "El Rey Exánime") },
    { title_reward = title("el Trotamundos", "%s el Trotamundos") })
add(L, "raid", "l_shadowmourne", "El camino de Agonía de Sombras", 180, {
    item(PRIMORDIAL, 1, "Una saronita primordial"), kill("ICC", "festergut", "Panzachancro"), kill("ICC", "rotface", "Carapútrea"),
    kill("ICC", "putricide", "Profesor Putricidio"), kill("ICC", "lanathel", "Reina de Sangre Lana'thel"), item(PRIMORDIAL, 2, "2 saronitas primordiales"),
    kill("ICC", "sindragosa", "Sindragosa"), kill("ICC", "putricide", "Putricidio en heroico (25)", "25H"),
    kill("ICC", "lanathel", "Lana'thel en heroico (25)", "25H"), kill("ICC", "lichking", "El Rey Exánime") },
    { desc = "Inspirada en la búsqueda del hacha.", title_reward = title("Portador de Agonía", "%s, Portador de Agonía") })
add(L, "raid", "l_valanyr", "Los fragmentos de Val'anyr", 150, {
    kill("ULD", "ironcouncil", "La Asamblea de Hierro"), item(VALANYR, 3, "3 fragmentos de Val'anyr"), kill("ULD", "hodir", "Hodir"),
    kill("ULD", "freya", "Freya"), item(VALANYR, 6, "6 fragmentos"), kill("ULD", "mimiron", "Mimiron"), kill("ULD", "vezax", "General Vezax"),
    item(VALANYR, 10, "10 fragmentos"), kill("ULD", "yoggsaron", "Yogg-Saron"), item(VALANYR, 15, "15 fragmentos") },
    { title_reward = title("Portador del Martillo", "Portador del Martillo %s") })
add(L, "pvp", "l_warlord", "Gran Señor de la Guerra", 140, {
    n("BG", 5, "5 victorias"), n("HK", 200, "200 muertes con honor"), n("BG", 10, "10 victorias más"), n("HK", 400, "400 más"),
    n("BG", 15, "15 victorias más"), n("HK", 600, "600 más"), n("BG", 20, "20 victorias más"), n("HK", 800, "800 más"),
    n("BG", 25, "25 victorias más"), n("HK", 1000, "1000 más") }, { title_reward = title("Gran Señor de la Guerra", "Gran Señor de la Guerra %s") })
add(L, "dungeon", "l_wanderer", "El Errante de Rasganorte", 120, {
    n("LFG", 5, "5 mazmorras"), n("DAILY", 10, "10 diarias"), n("LFG", 10, "10 mazmorras más"), n("DAILY", 20, "20 diarias más"),
    n("LFG", 15, "15 mazmorras más"), n("DAILY", 30, "30 diarias más"), n("LFG", 20, "20 mazmorras más"), n("DAILY", 40, "40 diarias más"),
    n("LFG", 25, "25 mazmorras más"), n("DAILY", 50, "50 diarias más") }, { title_reward = title("el Errante", "%s el Errante") })
add(L, "gather", "l_hoard", "El gran acopio", 120, {
    item(COBALT, 60, "60 menas de cobalto"), item(GOLDCLOVER, 60, "60 tréboles de oro"), item(SARONITE, 120, "120 menas de saronita"),
    item(LICHBLOOM, 80, "80 flores exánimes"), item(LEATHER, 100, "100 pieles de Boreal"), item(ICETHORN, 60, "60 espinos de hielo"),
    item(TITANIUM, 40, "40 menas de titanio"), item(FUR, 5, "5 pelajes árticos"), item(LOTUS, 20, "20 lotos de escarcha"), item(ORB, 10, "10 orbes congelados") },
    { title_reward = title("el Intendente", "%s el Intendente") })
add(L, "guild", "l_faithful", "El Inquebrantable", 160, {
    n("ATTEND", 2, "2 bandas de la hermandad"), kill("ICC", "saurfang", "Libramorte"), n("ATTEND", 3, "3 bandas más"),
    kill("ICC", "putricide", "Putricidio"), n("ATTEND", 3, "3 bandas más"), kill("ICC", "lanathel", "Lana'thel"),
    n("ATTEND", 4, "4 bandas más"), kill("ICC", "sindragosa", "Sindragosa"), n("ATTEND", 5, "5 bandas más"), kill("ICC", "lichking", "El Rey Exánime") },
    { desc = "Siempre presente con la hermandad.", title_reward = title("el Inquebrantable", "%s el Inquebrantable") })
add(L, "guild", "l_reaper", "Leyenda de los Segadores", 200, {
    n("ATTEND", 2, "2 bandas de la hermandad"), n("LFG", 10, "10 mazmorras"), kill("ICC", "lichking", "El Rey Exánime"),
    n("BG", 5, "5 victorias en campos de batalla"), n("ATTEND", 3, "3 bandas más"), kill("RS", "halion", "Halion"),
    n("DAILY", 20, "20 diarias"), n("HK", 300, "300 muertes con honor"), n("ATTEND", 4, "4 bandas más"),
    n("MANUAL", 1, "El consejo te reconoce como leyenda") }, { title_reward = title("Leyenda de los Segadores", "%s, Leyenda de los Segadores") })
add(L, "guild", "l_complete", "El Segador Completo", 200, {
    n("ATTEND", 3, "3 bandas de la hermandad"), n("LFG", 15, "15 mazmorras"), n("BG", 15, "15 campos de batalla ganados"),
    n("DAILY", 30, "30 diarias"), item(ORB, 5, "5 orbes congelados"), kill("ULD", "yoggsaron", "Yogg-Saron"),
    kill("TOC", "anubarak", "Anub'arak en heroico (25)", "25H"), kill("RS", "halion", "Halion en heroico (25)", "25H"),
    kill("ULD", "algalon", "Algalon"), kill("ICC", "lichking", "El Rey Exánime en heroico (25)", "25H") },
    { desc = "Una leyenda de todo.", title_reward = title("el Eterno", "%s el Eterno") })

C.LIST = LIST
C.BY_KEY = {}
for _, t in ipairs(LIST) do
    C.BY_KEY[t.key] = t
    if t.title_reward then t.title_reward.color = t.rarity == "legendary" and "ff8000" or "a335ee" end
end

function C:ByRarity(r)
    local out = {}
    for _, t in ipairs(LIST) do if t.rarity == r then out[#out + 1] = t end end
    return out
end

-- Rotación semanal: elegida por la semana (todos los miembros ven las mismas sin que nadie las publique)
local function rng(seed)
    local s = seed % 2147483647
    if s <= 0 then s = s + 2147483646 end
    return function(m)
        s = (s * 16807) % 2147483647
        return (s % m) + 1
    end
end

function C:Weekly(week)
    local out = {}
    local rnd = rng(week * 7919 + 104729)
    for _, r in ipairs({ "rare", "uncommon", "common" }) do
        local pool = self:ByRarity(r)
        for _ = 1, math.min(C.WEEKLY[r], #pool) do
            out[#out + 1] = table.remove(pool, rnd(#pool))
        end
    end
    return out
end

C.TYPE_TEXT = {
    KILL = "Matar al jefe", RAID = "Jefes de la banda", ATTEND = "Bandas de la hermandad", LFG = "Mazmorras del buscador",
    BG = "Campos de batalla ganados", HK = "Muertes con honor", DAILY = "Misiones diarias", ITEM = "Reunir objetos",
    ACHV = "Logro", DONATE = "Donaciones al banco", MANUAL = "Lo confirma un oficial",
}

-- Icono de una misión según su paso (o el primero)
local RAID_ICON = {
    ICC = "Interface\\Icons\\Achievement_Boss_LichKing", ULD = "Interface\\Icons\\Achievement_Boss_YoggSaron_01",
    NAXX = "Interface\\Icons\\Achievement_Boss_KelThuzad_01", OS = "Interface\\Icons\\Achievement_Boss_Sartharion_01",
    EOE = "Interface\\Icons\\Achievement_Boss_Malygos_01", ONY = "Interface\\Icons\\Achievement_Boss_Onyxia",
    TOC = "Interface\\Icons\\Achievement_Reputation_ArgentCrusader", RS = "Interface\\Icons\\Spell_Shadow_Twilight",
    VOA = "Interface\\Icons\\Spell_Frost_FrostShock",
}
local TYPE_ICON = {
    ATTEND = "Interface\\Icons\\Ability_Warrior_BattleShout", LFG = "Interface\\Icons\\INV_Misc_GroupLooking",
    BG = "Interface\\Icons\\Achievement_BG_WinWSG", HK = "Interface\\Icons\\Achievement_Arena_2v2_7",
    DAILY = "Interface\\Icons\\INV_Misc_Note_06", DONATE = "Interface\\Icons\\INV_Misc_Coin_02",
    MANUAL = "Interface\\Icons\\INV_Misc_Note_02", ACHV = "Interface\\Icons\\Achievement_Quests_Completed_08",
}
function C.Icon(st)
    if not st then return "Interface\\Icons\\INV_Misc_QuestionMark" end
    if st.t == "ITEM" and st.item then return GetItemIcon(st.item) or "Interface\\Icons\\INV_Misc_Bag_10" end
    if st.t == "ACHV" and st.achv then
        local icon = select(10, GetAchievementInfo(st.achv))
        if icon then return icon end
    end
    if st.raid then return RAID_ICON[st.raid] or "Interface\\Icons\\Achievement_Boss_LichKing" end
    return TYPE_ICON[st.t] or "Interface\\Icons\\Achievement_Quests_Completed_08"
end
