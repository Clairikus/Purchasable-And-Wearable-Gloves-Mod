--!strict
-- purchasable_gloves.luau
-- Buy gloves in clothing stores and wear them from your wardrobe.
--
-- In a clothing store, the game's own "Y" prompt shows BROWSE GLOVES. Press it
-- and the game's list menu opens with the gloves that store sells: pick a kind,
-- then a pair. Buying takes the price from your wallet and puts them on. At a
-- wardrobe, CHANGE GLOVES lists the gloves you own, plus Take Off Gloves.
--
-- Which store sells what (an educated guess, by quality):
--   Thrift  (Coconut Thrift, ...)            work, disposable, chemical, heat-resistant
--   Street  (Slinger, This / That, A1, ...)  tactical, hand wraps, novelty
--   Sports  (Alpha Sports, Podium, ...)      sports gloves, hand wraps
--   Designer (Ferruccio Tucci, Nola)         casual (dress) gloves
--
-- Where the prompt shows
--   Every store in STORES is known by the middle of its building. Walk in and
--   the prompt appears where you are standing. To move it next to the store's
--   hats, stand at the hats and press End (keyboard) or hold LB and press d-pad
--   up (controller), then pick Gloves Next To Hats. Your wardrobe is set the
--   same way (Put Wardrobe Here). The same list is also in VISE menu >
--   Extensions & Custom Menus > Gloves when vise-menu is installed. Pinned
--   spots are saved in <scripts>\.data\purchasable_gloves.json.
--
-- What you own and wear is kept in your story save (so loading an older save
-- gives back what you had then). The game re-dresses the lead after a wardrobe
-- change, a mission or a cutscene; the script puts the gloves back on.
--
-- Built on VISE 0.5.2 (list_menu_helpers, prompt_helpers, menu_bridge, ui_kit).
--
-- v2: the game's own wardrobe (needs the VISE NativeUI fork, 0.8.0-nativeui or later)
--   When the fork's item natives are there, every pair you own is put into the
--   game's wardrobe under Accessories (in a Gloves section when the fork can
--   make one), so you pick gloves in the wardrobe like any other piece. Then
--   there are no keys: no hold button, no End setup list, no CHANGE GLOVES
--   prompt. Buying still happens at the store counter (BROWSE GLOVES).
--   On stock VISE (0.8.0 and older) the mod works as in v1 and says so once in
--   vise.log. See "Native wardrobe (v2)" below for how the items are made.

local ListMenu = require("list_menu_helpers")
local Prompt = require("prompt_helpers")
local MenuBridge = require("menu_bridge")
local UI = require("ui_kit")

-- Settings ------------------------------------------------------------------

local STORE_RADIUS = 25 -- metres from a store's middle to look for it (the positions are off by up to ~15 m)
local SPOT_RADIUS = 2.5 -- metres from a pinned spot where its prompt is offered
local CHECK_SECONDS = 3 -- how often to check that the gloves are still on
local GIVE_UP_SECONDS = 15 -- a dressing that takes longer is dropped
local PAGE_SIZE = 9 -- pairs per page of the list (the game's list takes 12 rows)
local HATS_AHEAD = 0.7 -- Gloves Next To Hats: metres in front of the player ...
local HATS_UP = -0.1 -- ... and up from the player's middle (about table height)
local HOLD_KEY = "K" -- hold on the keyboard to take gloves off / put them back on
local HOLD_PAD = "DPAD_LEFT" -- the same on a controller
local HOLD_SECONDS = 1.0 -- how long the ring takes to fill
local HOLD_DELAY = 0.3 -- seconds held before the prompt shows (a tap does nothing)
local WHEEL_KEY = "TAB" -- the weapon wheel: no gloves swap while it is open
local WHEEL_PAD = "LB"
local RING_COLOR = { 0xFC, 0x94, 0xAF, 1 } -- #FC94AF, as in Sleep In Car
local SETUP_KEY = "END" -- keyboard key that opens the setup list
local SETUP_HOLD = "LB" -- controller: hold this ...
local SETUP_PRESS = "DPAD_UP" -- ... and press this
local NATIVE_WARDROBE = true -- v2: put owned gloves in the game's wardrobe when the VISE fork allows it
local V2_KEEP_ON = false -- v2: also keep re-dressing the gloves like v1 (off: the game's wardrobe decides)
local TEST_FREE_GLOVE = false -- dev/test: put one pair in the wardrobe for free (Work Gloves 1 / Lucia: Work Gloves 3)

-- "unknown" until the first check, "native" with the fork's wardrobe natives,
-- "stock" without them (v1 behaviour), "off" after a native failed hard.
local native_mode = "unknown"
local wardrobe_dirty = true -- owned gloves to (re)put in the game's wardrobe

-- The words. The game shows list rows and prompts in capitals.
local STORE_PROMPT = "BROWSE GLOVES"
local WARDROBE_PROMPT = "CHANGE GLOVES"
local TAKE_OFF = "Take Off Gloves"
local MORE = "More"
local OWNED = "Owned"
local WEARING = "Wearing"
local NO_MONEY = "You can't afford these."
local NONE_OWNED = "You don't own any gloves."

local KIND_NAMES: { [string]: string } = {
    work = "Work Gloves",
    disposable = "Disposable Gloves",
    chemical = "Rubber Gloves",
    heatresistant = "Heat-Resistant Gloves",
    casual = "Dress Gloves",
    tactical = "Tactical Gloves",
    wrap = "Hand Wraps",
    novelty = "Novelty Gloves",
    sports = "Sports Gloves",
}

-- What each kind of store sells, in menu order.
local TIERS: { [string]: { string } } = {
    thrift = { "work", "disposable", "chemical", "heatresistant" },
    street = { "tactical", "wrap", "novelty" },
    sports = { "sports", "wrap" },
    designer = { "casual" },
}

-- Price of the cheapest pair of each kind, in dollars; others cost up to 40% more.
-- docs/gloves-list.md lists every price (tools/make_gloves_list.py).
local BASE_PRICE: { [string]: number } = {
    disposable = 8, chemical = 15, work = 25, heatresistant = 45,
    wrap = 35, novelty = 55, tactical = 90,
    sports = 110,
    casual = 420,
}

-- Every clothing store that sells gloves (63; souvenir and swimwear shops don't):
-- the middle of each building, from the libertycity.net GTA 6 map, turned into
-- game coordinates with a fit against 10 places whose game position is known
-- (within about 10 m). Coconut Thrift is from the gtadb.org list (CC BY 4.0).
local STORES: { { name: string, tier: string, x: number, y: number } } = {
    { name = "Executive Threads", tier = "designer", x = -1275.5, y = 2875.6 },
    { name = "Ferruccio Tucci, Capri", tier = "designer", x = -6932.6, y = 376.1 },
    { name = "Ferruccio Tucci, Decor District", tier = "designer", x = -253.1, y = 2212.4 },
    { name = "Ferruccio Tucci, Ocean Beach 1", tier = "designer", x = 1855.0, y = 684.3 },
    { name = "Ferruccio Tucci, Ocean Beach 2", tier = "designer", x = 1570.0, y = 1303.6 },
    { name = "Ferruccio Tucci, Waning Sands", tier = "designer", x = -200.4, y = 4045.6 },
    { name = "King's Crown Hotel", tier = "designer", x = -6645.4, y = 276.0 },
    { name = "Miller & Sons Tailor", tier = "designer", x = -6841.5, y = 229.0 },
    { name = "Nola, Capri", tier = "designer", x = -6888.7, y = 281.6 },
    { name = "Nola, Decor District", tier = "designer", x = -245.6, y = 2175.9 },
    { name = "Nola, Ocean Beach 1", tier = "designer", x = 1755.3, y = -153.4 },
    { name = "Nola, Ocean Beach 2", tier = "designer", x = 1667.5, y = 1315.3 },
    { name = "Nola, Peacock Bay", tier = "designer", x = -1313.4, y = -1650.1 },
    { name = "Sebastian Dix", tier = "designer", x = -351.7, y = 2206.1 },
    { name = "Sessanta Nove", tier = "designer", x = -182.3, y = 2229.5 },
    { name = "A1 Fashions", tier = "street", x = -1675.7, y = -2104.5 },
    { name = "Beach Fashion", tier = "street", x = 1746.8, y = 1257.2 },
    { name = "Beach Style", tier = "street", x = 1759.6, y = 833.5 },
    { name = "Drip Drops", tier = "street", x = -1012.0, y = 1492.6 },
    { name = "Fashion Flare", tier = "street", x = 1751.1, y = 1233.6 },
    { name = "Fashion Paradise", tier = "street", x = -1263.9, y = 1159.3 },
    { name = "Frills & Fancy", tier = "street", x = 1596.7, y = 534.4 },
    { name = "Marian's Fashion", tier = "street", x = 1702.9, y = 1085.7 },
    { name = "Mid, Ocean Beach 1", tier = "street", x = 1782.2, y = 1348.4 },
    { name = "Mid, Ocean Beach 2", tier = "street", x = 1629.9, y = 221.1 },
    { name = "Mid, Waning Sands", tier = "street", x = -157.5, y = 4031.6 },
    { name = "Misty's Boutique", tier = "street", x = 1663.1, y = 480.7 },
    { name = "Oceanside Style", tier = "street", x = 1762.9, y = 882.8 },
    { name = "Shoreside Chic", tier = "street", x = 1882.9, y = 1258.1 },
    { name = "Slinger, Decor District", tier = "street", x = -345.3, y = 2097.8 },
    { name = "Slinger, Downtown", tier = "street", x = -765.6, y = -284.2 },
    { name = "Slinger, Ocean Beach", tier = "street", x = 1672.9, y = 1341.0 },
    { name = "Slinger, Peacock Bay", tier = "street", x = -1308.0, y = -1637.2 },
    { name = "Slinger, Southside", tier = "street", x = -1658.6, y = -2466.0 },
    { name = "Slinger, Tequesta", tier = "street", x = -893.2, y = -1033.9 },
    { name = "Steal the Style", tier = "street", x = 1829.3, y = 1215.3 },
    { name = "Stock 305", tier = "street", x = -343.1, y = 1766.3 },
    { name = "Suburban", tier = "street", x = -548.0, y = -45.3 },
    { name = "This / That, Decor District", tier = "street", x = -234.8, y = 2324.0 },
    { name = "This / That, Ocean Beach 1", tier = "street", x = 1735.0, y = 576.1 },
    { name = "This / That, Ocean Beach 2", tier = "street", x = 1702.8, y = -154.4 },
    { name = "This / That, Waning Sands", tier = "street", x = -242.2, y = 3957.7 },
    { name = "Urban Legendz", tier = "street", x = -643.3, y = 1174.5 },
    { name = "Visionary Slacks", tier = "street", x = 1733.9, y = 523.5 },
    { name = "Alpha Sports, Downtown", tier = "sports", x = -665.9, y = -283.2 },
    { name = "Alpha Sports, Ocean Beach 1", tier = "sports", x = 1719.9, y = -153.4 },
    { name = "Alpha Sports, Ocean Beach 2", tier = "sports", x = 1588.1, y = 236.2 },
    { name = "Alpha Sports, Ocean Beach 3", tier = "sports", x = 1726.4, y = 1177.9 },
    { name = "Alpha Sports, Ocean Beach 4", tier = "sports", x = 1816.5, y = 1309.7 },
    { name = "Alpha Sports, Waning Sands", tier = "sports", x = -157.5, y = 3957.6 },
    { name = "Endzone, Downtown", tier = "sports", x = -168.6, y = -102.6 },
    { name = "Endzone, Ocean Beach 1", tier = "sports", x = 1580.6, y = 213.7 },
    { name = "Endzone, Ocean Beach 2", tier = "sports", x = 1733.9, y = 429.1 },
    { name = "Endzone, Washington Beach", tier = "sports", x = 1878.7, y = 1367.6 },
    { name = "Eris", tier = "sports", x = -214.6, y = 395.2 },
    { name = "Aline's Thrift Store", tier = "thrift", x = -1016.2, y = 1429.3 },
    { name = "Bargain World", tier = "thrift", x = -6350.4, y = 2784.7 },
    { name = "Coconut Thrift Store, Salton", tier = "thrift", x = -1490.0, y = -1325.3 },
    { name = "Dollar Domain", tier = "thrift", x = -2780.5, y = 736.5 },
    { name = "Dr Froogal", tier = "thrift", x = -383.9, y = 1809.3 },
    { name = "Hamlet Thrift", tier = "thrift", x = -2605.0, y = -3595.4 },
    { name = "Nifty Threads Island Wear", tier = "thrift", x = -2671.7, y = -6120.5 },
    { name = "Tropical Thrift", tier = "thrift", x = -1009.8, y = 1341.3 },
}

-- The gloves ------------------------------------------------------------------
-- Every glove in the game's wardrobe data (74 pairs in 125 colours), made by
-- tools/make_gloves_data.py. variant + item is the piece the game puts on; the
-- model and outfit are one ped that wears it, so the game loads it. fits: J/L
-- when Jason / Lucia wear that pair somewhere in the game (sure to fit them).
-- body: M / F for the hands every model wearing it has (no pair is worn by both).

type Glove = {
    kind: string, num: string, variant: string, item: string,
    model: string, outfit: number, fits: string, body: string,
    key: string?, name: string?, price: number?,
}

-- GLOVES BEGIN
local GLOVES: { Glove } = {
    { kind = "work", num = "1A", variant = "44E21C90", item = "20F4D4A8", model = "player_story000_01", outfit = 0x5500F445, fits = "J", body = "M" },
    { kind = "work", num = "1B", variant = "4C281F72", item = "20F4D4A8", model = "s_m_x_aa_constructionworker_00", outfit = 0xC3CF4581, fits = "J", body = "M" },
    { kind = "work", num = "1C", variant = "664D2E1F", item = "20F4D4A8", model = "ag_beu_m_00", outfit = 0xBC64BE1E, fits = "J", body = "M" },
    { kind = "work", num = "2A", variant = "44E21C90", item = "343AB304", model = "a_m_x_aa_recreationalhunters_casual_mixed_mid_00", outfit = 0xDC7E739B, fits = "J", body = "M" },
    { kind = "work", num = "2B", variant = "4C281F72", item = "343AB304", model = "player_story000_01", outfit = 0x4529D5A9, fits = "J", body = "M" },
    { kind = "work", num = "2C", variant = "664D2E1F", item = "343AB304", model = "ie_smgrb_robbers_m_00", outfit = 0xD0DAA99A, fits = "J", body = "M" },
    { kind = "work", num = "3", variant = "44E21C90", item = "E981162F", model = "player_story000_00", outfit = 0x86886CB5, fits = "L", body = "F" },
    { kind = "work", num = "4A", variant = "44E21C90", item = "02464627", model = "cmp_weedg_m_01", outfit = 0x6B185D8A, fits = "", body = "M" },
    { kind = "work", num = "4B", variant = "4C281F72", item = "02464627", model = "csc_trh_plane_m_01", outfit = 0x880A4F82, fits = "", body = "M" },
    { kind = "work", num = "4C", variant = "664D2E1F", item = "02464627", model = "a_m_x_aa_scubadiving_mixed_mixed_mid_00", outfit = 0xDC7E739B, fits = "", body = "M" },
    { kind = "work", num = "5", variant = "6FA34840", item = "0546F11A", model = "m_bil_fun_f_00", outfit = 0x2FCF2C45, fits = "", body = "F" },
    { kind = "work", num = "6", variant = "664D2E1F", item = "21F175E4", model = "cs_cisco_billysgang", outfit = 0x689F06D3, fits = "", body = "" },
    { kind = "work", num = "7A", variant = "44E21C90", item = "3D90FE45", model = "m_mny_escrt_m_01", outfit = 0xF8844425, fits = "", body = "M" },
    { kind = "work", num = "7B", variant = "664D2E1F", item = "3D90FE45", model = "a_m_x_aa_scubadiving_mixed_mixed_mid_00", outfit = 0xE7640CAA, fits = "", body = "M" },
    { kind = "work", num = "8", variant = "44E21C90", item = "42A953CC", model = "s_f_x_aa_dockworker_00", outfit = 0x13B56228, fits = "", body = "F" },
    { kind = "work", num = "9A", variant = "44E21C90", item = "72F0A131", model = "s_f_x_aa_dockworker_00", outfit = 0xEA5E0F7A, fits = "", body = "F" },
    { kind = "work", num = "9B", variant = "779DD32B", item = "72F0A131", model = "s_f_x_aa_genmech_00", outfit = 0x5B7D71B7, fits = "", body = "F" },
    { kind = "work", num = "10A", variant = "44E21C90", item = "AB968FE3", model = "com_kbos_colat_f_00", outfit = 0x67009673, fits = "", body = "F" },
    { kind = "work", num = "10B", variant = "779DD32B", item = "AB968FE3", model = "cmp_weedg_f_01", outfit = 0xFB00CD67, fits = "", body = "F" },
    { kind = "work", num = "11A", variant = "44E21C90", item = "ABCB91F1", model = "s_f_x_aa_factoryworker_00", outfit = 0x13B56228, fits = "", body = "F" },
    { kind = "work", num = "11B", variant = "779DD32B", item = "ABCB91F1", model = "s_f_x_aa_genmech_00", outfit = 0xEA5E0F7A, fits = "", body = "F" },
    { kind = "work", num = "12", variant = "44E21C90", item = "BBEA718D", model = "cs_andrea", outfit = 0x0E1841E2, fits = "", body = "F" },
    { kind = "work", num = "13A", variant = "44E21C90", item = "D71FF531", model = "cs_sparky", outfit = 0xBF946768, fits = "", body = "M" },
    { kind = "work", num = "13B", variant = "4C281F72", item = "D71FF531", model = "csc_eco_frack_m_00", outfit = 0xB0588C88, fits = "", body = "M" },
    { kind = "work", num = "13C", variant = "6FA34840", item = "D71FF531", model = "s_m_x_aa_municipalworker_00", outfit = 0x67FB0A96, fits = "", body = "M" },
    { kind = "work", num = "14A", variant = "44E21C90", item = "E0D69885", model = "csc_stu_party_f_00", outfit = 0xA4A2E041, fits = "", body = "F" },
    { kind = "work", num = "14B", variant = "779DD32B", item = "E0D69885", model = "s_f_x_aa_factoryworker_00", outfit = 0x4D85D5C8, fits = "", body = "F" },
    { kind = "work", num = "15A", variant = "44E21C90", item = "EAF9D04F", model = "cs_felipe", outfit = 0x24881A84, fits = "", body = "M" },
    { kind = "work", num = "15B", variant = "4C281F72", item = "EAF9D04F", model = "csc_eco_frack_m_00", outfit = 0x7A1C2010, fits = "", body = "M" },
    { kind = "work", num = "15C", variant = "844B8C92", item = "EAF9D04F", model = "s_m_x_aa_farmworkermigrant_00", outfit = 0x3EBC3B59, fits = "", body = "M" },
    { kind = "work", num = "15D", variant = "B8CCC339", item = "EAF9D04F", model = "m_air_scope_m_00", outfit = 0x8C8722F2, fits = "", body = "M" },
    { kind = "disposable", num = "1A", variant = "31F79A64", item = "17A43EEA", model = "cs_nicole", outfit = 0x33C4226A, fits = "L", body = "F" },
    { kind = "disposable", num = "1B", variant = "44E21C90", item = "17A43EEA", model = "player_story000_00", outfit = 0xD6E20159, fits = "L", body = "F" },
    { kind = "disposable", num = "2A", variant = "44E21C90", item = "3D087751", model = "player_story000_01", outfit = 0xF9102008, fits = "J", body = "M" },
    { kind = "disposable", num = "2B", variant = "6FA34840", item = "3D087751", model = "s_m_x_aa_barstaff_00", outfit = 0x13B56228, fits = "J", body = "M" },
    { kind = "disposable", num = "3", variant = "44E21C90", item = "8C8642BF", model = "player_story000_01", outfit = 0xF4872744, fits = "J", body = "M" },
    { kind = "disposable", num = "4A", variant = "44E21C90", item = "C0310122", model = "m_bil_pent_outro_m_00", outfit = 0x689B0011, fits = "", body = "M" },
    { kind = "disposable", num = "4B", variant = "B8CCC339", item = "C0310122", model = "m_bil_pent_outro_m_00", outfit = 0x675AFD91, fits = "", body = "M" },
    { kind = "disposable", num = "5", variant = "44E21C90", item = "F5F4FF48", model = "cs_emelda", outfit = 0x31979DC0, fits = "", body = "" },
    { kind = "chemical", num = "1", variant = "44E21C90", item = "245E8B26", model = "player_story000_00", outfit = 0x4D17729A, fits = "L", body = "F" },
    { kind = "chemical", num = "2", variant = "44E21C90", item = "44DEC54B", model = "player_story000_01", outfit = 0x4D17729A, fits = "J", body = "M" },
    { kind = "chemical", num = "3A", variant = "44E21C90", item = "FE616FDA", model = "cs_danny", outfit = 0xC0E40E55, fits = "", body = "M" },
    { kind = "chemical", num = "3B", variant = "6FA34840", item = "FE616FDA", model = "cti_deal_rckc_m_00", outfit = 0x2782689E, fits = "", body = "M" },
    { kind = "heatresistant", num = "1", variant = "44E21C90", item = "9178CCD2", model = "cs_fire_marshal", outfit = 0x3F4D392B, fits = "", body = "M" },
    { kind = "casual", num = "1", variant = "44E21C90", item = "33C3FD8B", model = "cs_hotel_widow", outfit = 0xB72165EA, fits = "", body = "F" },
    { kind = "casual", num = "2", variant = "44E21C90", item = "3EB23070", model = "cs_bledar", outfit = 0x028C434D, fits = "", body = "M" },
    { kind = "casual", num = "3A", variant = "2DB575F0", item = "4146E0E7", model = "cs_nate_bozer", outfit = 0x9D7102D0, fits = "", body = "M" },
    { kind = "casual", num = "3B", variant = "44E21C90", item = "4146E0E7", model = "a_m_y_aa_motocrosscity_casual_mixed_mid_00", outfit = 0x2D7117FB, fits = "", body = "M" },
    { kind = "casual", num = "4A", variant = "2DB575F0", item = "4DFCD613", model = "cs_nate_bozer", outfit = 0xCE55A4F5, fits = "", body = "M" },
    { kind = "casual", num = "4B", variant = "44E21C90", item = "4DFCD613", model = "a_m_y_aa_cyclist_sport_mixed_mid_00", outfit = 0xAB2E90FC, fits = "", body = "M" },
    { kind = "casual", num = "5", variant = "44E21C90", item = "A3613488", model = "cs_nastydimez_roxyrashad", outfit = 0x37172290, fits = "", body = "F" },
    { kind = "casual", num = "6", variant = "44E21C90", item = "DD7EAB83", model = "a_m_x_aa_criminalcitycrime_casual_mixed_mid_00", outfit = 0x13B56228, fits = "", body = "M" },
    { kind = "casual", num = "7", variant = "44E21C90", item = "F4091F68", model = "cs_andres_deleon", outfit = 0x852B046D, fits = "", body = "M" },
    { kind = "casual", num = "8A", variant = "44E21C90", item = "FBBACCDB", model = "a_f_o_aa_cyclist_sports_mixed_mid_00", outfit = 0xEA5E0F7A, fits = "", body = "F" },
    { kind = "casual", num = "8B", variant = "6FA34840", item = "FBBACCDB", model = "cs_nastydimez_baelux", outfit = 0x95CEA1D2, fits = "", body = "F" },
    { kind = "tactical", num = "1", variant = "44E21C90", item = "4615F86C", model = "player_story000_00", outfit = 0xC7EEB79B, fits = "L", body = "F" },
    { kind = "tactical", num = "2A", variant = "44E21C90", item = "7B3DC03D", model = "player_story000_01", outfit = 0x9572F367, fits = "J", body = "M" },
    { kind = "tactical", num = "2B", variant = "4C281F72", item = "7B3DC03D", model = "cs_kevin_kueh", outfit = 0x4EA7AEA0, fits = "J", body = "M" },
    { kind = "tactical", num = "2C", variant = "C8773C72", item = "7B3DC03D", model = "ie_ha_m_00", outfit = 0x218A6646, fits = "J", body = "M" },
    { kind = "tactical", num = "3A", variant = "44E21C90", item = "89174C8C", model = "player_story000_01", outfit = 0xCB3500B6, fits = "J", body = "M" },
    { kind = "tactical", num = "3B", variant = "4C281F72", item = "89174C8C", model = "g_m_m_cmp_grlab_00", outfit = 0x67FB0A96, fits = "J", body = "M" },
    { kind = "tactical", num = "4", variant = "44E21C90", item = "A10F972C", model = "player_story000_00", outfit = 0xCB3500B6, fits = "L", body = "F" },
    { kind = "tactical", num = "5A", variant = "44E21C90", item = "D160CBA6", model = "m_bil_pick_f_01", outfit = 0x4AAD842A, fits = "L", body = "F" },
    { kind = "tactical", num = "5B", variant = "4C281F72", item = "D160CBA6", model = "player_story000_00", outfit = 0x676F8D21, fits = "L", body = "F" },
    { kind = "tactical", num = "6A", variant = "44E21C90", item = "E3305E00", model = "player_story000_01", outfit = 0x6D85B299, fits = "J", body = "M" },
    { kind = "tactical", num = "6B", variant = "4C281F72", item = "E3305E00", model = "player_story000_01", outfit = 0xBAD34D33, fits = "J", body = "M" },
    { kind = "tactical", num = "7A", variant = "44E21C90", item = "E91B96F1", model = "player_story000_00", outfit = 0x9572F367, fits = "L", body = "F" },
    { kind = "tactical", num = "7B", variant = "4C281F72", item = "E91B96F1", model = "m_bil_pick_f_02", outfit = 0x3BD52E3B, fits = "L", body = "F" },
    { kind = "tactical", num = "8", variant = "44E21C90", item = "2C895192", model = "g_f_m_fap_02", outfit = 0x4D85D5C8, fits = "", body = "F" },
    { kind = "tactical", num = "9A", variant = "44E21C90", item = "39B90033", model = "cs_francisco_delgado", outfit = 0x79EB548C, fits = "", body = "M" },
    { kind = "tactical", num = "9B", variant = "4C281F72", item = "39B90033", model = "cs_bret_vogel", outfit = 0x664FC136, fits = "", body = "M" },
    { kind = "tactical", num = "10", variant = "4C281F72", item = "5D23DFDE", model = "m_mny_party_m_01", outfit = 0x0AF85967, fits = "", body = "M" },
    { kind = "tactical", num = "11A", variant = "44E21C90", item = "78A5AA26", model = "cs_camila_fuentes", outfit = 0xEC9D9B53, fits = "", body = "F" },
    { kind = "tactical", num = "11B", variant = "4C281F72", item = "78A5AA26", model = "g_f_m_fap_02", outfit = 0x67FB0A96, fits = "", body = "F" },
    { kind = "tactical", num = "12A", variant = "44E21C90", item = "90B6AE31", model = "cs_luis", outfit = 0x559B3BAE, fits = "", body = "M" },
    { kind = "tactical", num = "12B", variant = "4C281F72", item = "90B6AE31", model = "cs_kordell_grant", outfit = 0x9C631EDA, fits = "", body = "M" },
    { kind = "tactical", num = "12C", variant = "6FA34840", item = "90B6AE31", model = "ie_gange_m_01", outfit = 0xEC2B0C4F, fits = "", body = "M" },
    { kind = "tactical", num = "13A", variant = "44E21C90", item = "9BA03E4D", model = "cs_jermaine_dukes", outfit = 0xAB2E90FC, fits = "", body = "M" },
    { kind = "tactical", num = "13B", variant = "4C281F72", item = "9BA03E4D", model = "cs_dardan", outfit = 0x028C434D, fits = "", body = "M" },
    { kind = "tactical", num = "13C", variant = "6FA34840", item = "9BA03E4D", model = "g_m_m_polillanegra_02", outfit = 0xDC7E739B, fits = "", body = "M" },
    { kind = "tactical", num = "14A", variant = "44E21C90", item = "CB6F3EFA", model = "a_m_x_aa_griffithranch_mixed_mixed_mid_00", outfit = 0x5B7D71B7, fits = "", body = "M" },
    { kind = "tactical", num = "14B", variant = "4C281F72", item = "CB6F3EFA", model = "cs_dirtycop_02", outfit = 0x1E1D1AA1, fits = "", body = "M" },
    { kind = "tactical", num = "14C", variant = "C8773C72", item = "CB6F3EFA", model = "a_m_x_aa_griffithranch_mixed_mixed_mid_00", outfit = 0xEA5E0F7A, fits = "", body = "M" },
    { kind = "tactical", num = "15A", variant = "44E21C90", item = "D201C70C", model = "g_m_m_fap_02", outfit = 0x3F4D392B, fits = "", body = "M" },
    { kind = "tactical", num = "15B", variant = "4C281F72", item = "D201C70C", model = "g_m_m_polillanegra_02", outfit = 0xD19CE11C, fits = "", body = "M" },
    { kind = "tactical", num = "16A", variant = "44E21C90", item = "DAD60A57", model = "cs_raul", outfit = 0xC341AC36, fits = "", body = "M" },
    { kind = "tactical", num = "16B", variant = "4C281F72", item = "DAD60A57", model = "g_m_m_fap_00", outfit = 0x5B7D71B7, fits = "", body = "M" },
    { kind = "tactical", num = "17", variant = "4C281F72", item = "FB605AF8", model = "m_mny_kidnp_f_00", outfit = 0xE6786FFB, fits = "", body = "F" },
    { kind = "wrap", num = "1", variant = "6FA34840", item = "97B8AB9E", model = "cs_karim", outfit = 0x85FE46DD, fits = "", body = "" },
    { kind = "wrap", num = "2", variant = "6FA34840", item = "BE26785D", model = "cs_kyle", outfit = 0x58C077C4, fits = "", body = "M" },
    { kind = "novelty", num = "1", variant = "44E21C90", item = "13CD142B", model = "cs_raina_koleva", outfit = 0xF82D26C9, fits = "", body = "" },
    { kind = "novelty", num = "2", variant = "44E21C90", item = "23A0040F", model = "ag_beu_m_00", outfit = 0xA90E5D0C, fits = "", body = "M" },
    { kind = "sports", num = "1", variant = "44E21C90", item = "244B45C4", model = "player_story000_00", outfit = 0xE2A9F65B, fits = "L", body = "F" },
    { kind = "sports", num = "2", variant = "44E21C90", item = "994934AD", model = "player_story000_01", outfit = 0x4FD45855, fits = "J", body = "M" },
    { kind = "sports", num = "3A", variant = "30F6AE8B", item = "BE0CA13F", model = "player_story000_01", outfit = 0xD05A134E, fits = "J", body = "M" },
    { kind = "sports", num = "3B", variant = "44E21C90", item = "BE0CA13F", model = "player_story000_01", outfit = 0x345A3F57, fits = "J", body = "M" },
    { kind = "sports", num = "4", variant = "44E21C90", item = "CAAE4E2B", model = "player_story000_01", outfit = 0xD0F752F6, fits = "J", body = "M" },
    { kind = "sports", num = "5A", variant = "44E21C90", item = "CFEC6B4A", model = "a_f_x_aa_mountainbiker_sport_mixed_mid_00", outfit = 0xDC7E739B, fits = "L", body = "F" },
    { kind = "sports", num = "5B", variant = "4C281F72", item = "CFEC6B4A", model = "player_story000_00", outfit = 0xD05A134E, fits = "L", body = "F" },
    { kind = "sports", num = "6A", variant = "44E21C90", item = "EE156D7E", model = "player_story000_00", outfit = 0x77CF39E1, fits = "L", body = "F" },
    { kind = "sports", num = "6B", variant = "4C281F72", item = "EE156D7E", model = "player_story000_00", outfit = 0x411FCF09, fits = "L", body = "F" },
    { kind = "sports", num = "7A", variant = "44E21C90", item = "084397D7", model = "a_m_x_aa_golfer_sport_mixed_mid_00", outfit = 0x5B4BF3B0, fits = "", body = "M" },
    { kind = "sports", num = "7B", variant = "4C281F72", item = "084397D7", model = "cs_ricky_miller", outfit = 0x559B3BAE, fits = "", body = "M" },
    { kind = "sports", num = "7C", variant = "6FA34840", item = "084397D7", model = "a_m_o_aa_golfer_sport_mixed_mid_00", outfit = 0xD19CE11C, fits = "", body = "M" },
    { kind = "sports", num = "7D", variant = "B8CCC339", item = "084397D7", model = "a_m_x_aa_golfer_sport_mixed_mid_00", outfit = 0xCE8DD7BA, fits = "", body = "M" },
    { kind = "sports", num = "8A", variant = "44E21C90", item = "16E124A7", model = "a_f_y_aa_motocrosscity_casual_mixed_mid_00", outfit = 0x4A2A516D, fits = "", body = "F" },
    { kind = "sports", num = "8B", variant = "4C281F72", item = "16E124A7", model = "a_f_x_aa_motorcyclesport_casual_mixed_mid_00", outfit = 0xDC7E739B, fits = "", body = "F" },
    { kind = "sports", num = "9", variant = "44E21C90", item = "18AFB80A", model = "cs_papa_audacity", outfit = 0x4F4B1B39, fits = "", body = "M" },
    { kind = "sports", num = "10", variant = "44E21C90", item = "2CA024C0", model = "cs_brittney_billysgang", outfit = 0x31979DC0, fits = "", body = "F" },
    { kind = "sports", num = "11", variant = "44E21C90", item = "3C8B930D", model = "cs_chart_bestman", outfit = 0x62A9456B, fits = "", body = "M" },
    { kind = "sports", num = "12", variant = "44E21C90", item = "515987EA", model = "cs_ian_billysgang", outfit = 0x31979DC0, fits = "", body = "M" },
    { kind = "sports", num = "13A", variant = "30F6AE8B", item = "53A416EA", model = "cs_ej_billysgang", outfit = 0x559B3BAE, fits = "", body = "M" },
    { kind = "sports", num = "13B", variant = "44E21C90", item = "53A416EA", model = "cs_ricky_billysgang", outfit = 0x689F06D3, fits = "", body = "M" },
    { kind = "sports", num = "14A", variant = "30F6AE8B", item = "6B654C49", model = "cs_amb_race_organizer", outfit = 0x5D1389F0, fits = "", body = "M" },
    { kind = "sports", num = "14B", variant = "44E21C90", item = "6B654C49", model = "a_m_x_aa_motorcyclesport_casual_mixed_mid_00", outfit = 0x30799ED4, fits = "", body = "M" },
    { kind = "sports", num = "15A", variant = "44E21C90", item = "759BB6B6", model = "cs_brittney_billysgang", outfit = 0xC9740EEC, fits = "", body = "F" },
    { kind = "sports", num = "15B", variant = "4C281F72", item = "759BB6B6", model = "a_f_x_aa_motorcyclesport_casual_mixed_mid_00", outfit = 0x4D85D5C8, fits = "", body = "F" },
    { kind = "sports", num = "16", variant = "30F6AE8B", item = "8ECC4464", model = "a_m_y_aa_motocrosscity_casual_mixed_mid_00", outfit = 0x4A2A516D, fits = "", body = "M" },
    { kind = "sports", num = "17", variant = "44E21C90", item = "8F60C264", model = "a_f_x_aa_motorcyclesport_casual_mixed_mid_00", outfit = 0xC3CF4581, fits = "", body = "F" },
    { kind = "sports", num = "18", variant = "44E21C90", item = "AE483143", model = "cs_bailey_moore", outfit = 0x559B3BAE, fits = "", body = "F" },
    { kind = "sports", num = "19", variant = "44E21C90", item = "B081EFCC", model = "cs_billy", outfit = 0xAB7DE7B5, fits = "", body = "" },
    { kind = "sports", num = "20A", variant = "30F6AE8B", item = "C79EFA12", model = "cs_ian_billysgang", outfit = 0x689F06D3, fits = "", body = "M" },
    { kind = "sports", num = "20B", variant = "44E21C90", item = "C79EFA12", model = "a_m_x_aa_motocrossrace_sport_mixed_mid_00", outfit = 0xAB2E90FC, fits = "", body = "M" },
    { kind = "sports", num = "21A", variant = "44E21C90", item = "D047460F", model = "a_f_x_aa_motorcyclesport_casual_mixed_mid_00", outfit = 0x67FB0A96, fits = "", body = "F" },
    { kind = "sports", num = "21B", variant = "4C281F72", item = "D047460F", model = "cs_sam_billysgang", outfit = 0x689F06D3, fits = "", body = "F" },
}
-- GLOVES END

local by_key: { [string]: Glove } = {}
local glove_items: { [string]: boolean } = {} -- item hashes (8 hex digits) of every glove
do
    for _, g in GLOVES do
        g.key = g.variant .. g.item
        g.name = KIND_NAMES[g.kind] .. " " .. g.num
        local n = tonumber(string.match(g.num, "%d+")) or 1 -- every colour of a pair costs the same
        local base = BASE_PRICE[g.kind]
        g.price = math.floor((base + base * ((n * 37) % 5) / 10) / 5 + 0.5) * 5
        if g.price < base then
            g.price = base
        end
        by_key[g.key :: string] = g
        glove_items[g.item] = true
    end
end

-- Helpers -------------------------------------------------------------------

local function log(message: string)
    vise.log("purchasable_gloves: " .. message)
end

local failed: { [string]: boolean } = {}
local function call(name: string, sig: string, ...: any): any
    local r = table.pack(pcall(vise.native.call, name, sig, ...))
    if not r[1] then
        if not failed[name] then
            failed[name] = true
            log(name .. " failed: " .. tostring(r[2]))
        end
        return nil
    end
    return r[2]
end

local function notify(text: string)
    pcall(UI.notify, text)
end

local function player(): string?
    local p = call("PLAYER::PLAYER_PED_ID", "->h")
    if type(p) == "string" and vise.native.handle_valid(p) then
        return p
    end
    return nil
end

local LUCIA_MODEL = string.upper(vise.mm3_64("player_story000_00"))
local JASON_MODEL = string.upper(vise.mm3_64("player_story000_01"))

-- Offline tests only (vise-mod-test can't fake a 64-bit model hash exactly):
-- a "dev_lead" of "J" / "L" in the script's storage stands for that lead.
local DEV_LEAD = vise.storage.get("dev_lead")

-- "J" or "L" for the lead the player is, nil for anyone else.
local function who(ped: string): string?
    local m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", ped)
    if DEV_LEAD == "J" or DEV_LEAD == "L" then
        return DEV_LEAD :: string
    end
    if type(m) ~= "string" then
        return nil
    end
    m = string.upper(m)
    if m == JASON_MODEL then
        return "J"
    elseif m == LUCIA_MODEL then
        return "L"
    end
    return nil
end

local function money_text(n: number): string
    local s = tostring(math.floor(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if out:sub(1, 1) == "," then
        out = out:sub(2)
    end
    return "$" .. out
end

-- One spelling for a 64-bit hash however it comes back: upper-case hex, no 0x, no leading zeros.
local function hash_key(v: any): string
    local t: string
    if type(v) == "number" then
        t = string.format("%X", v)
    else
        t = string.upper(tostring(v))
        if string.sub(t, 1, 2) == "0X" then
            t = string.sub(t, 3)
        end
    end
    t = string.gsub(t, "^0+", "")
    return t
end

-- Owned and worn (kept in the story save) ----------------------------------------

local SAVE_NAME = "Purchasable Gloves"
local owned: { [string]: boolean } = {}
local worn: { [string]: string } = {} -- "J" / "L" -> glove key
-- Gloves kept with each outfit: lead -> outfit (a hash of every piece but the
-- gloves) -> glove key, or "-" for none. Put an outfit on again in the game's
-- wardrobe and its gloves come back with it.
local looks: { [string]: { [string]: string } } = { J = {}, L = {} }
local MAX_LOOKS = 60 -- outfits remembered for each lead
local last_pair: { [string]: string } = {} -- lead -> the pair the hold button puts back on
local last_look: { [string]: string } = {} -- lead -> the outfit seen at the last check
local save_gen = -1
local use_story_save = true

local function encode(): string
    local keys = {}
    for k in pairs(owned) do
        table.insert(keys, k)
    end
    table.sort(keys)
    local out = "1|o=" .. table.concat(keys, ",") .. "|j=" .. (worn.J or "") .. "|l=" .. (worn.L or "")
    for _, who in { "J", "L" } do
        if last_pair[who] ~= nil then
            out ..= "|" .. who .. "!" .. last_pair[who]
        end
    end
    for _, who in { "J", "L" } do
        local sigs = {}
        for sig in pairs(looks[who]) do
            table.insert(sigs, sig)
        end
        table.sort(sigs)
        for _, sig in sigs do
            out ..= "|" .. who .. ":" .. sig .. "=" .. looks[who][sig]
        end
    end
    return out
end

local function decode(payload: string?)
    owned, worn, looks, last_pair = {}, {}, { J = {}, L = {} }, {}
    if payload == nil then
        return
    end
    for part in string.gmatch(payload, "[^|]+") do
        local tag, rest = string.match(part, "^(%a)=(.*)$")
        if tag == "o" and rest ~= nil then
            for k in string.gmatch(rest, "[^,]+") do
                if by_key[k] then
                    owned[k] = true
                end
            end
        elseif (tag == "j" or tag == "l") and rest ~= nil and by_key[rest] then
            worn[string.upper(tag)] = rest
        else
            local who, sig, key = string.match(part, "^([JL]):(%x+)=(.+)$")
            if who ~= nil and sig ~= nil and key ~= nil and (key == "-" or by_key[key] ~= nil) then
                looks[who][sig] = key
            end
            local lw, lk = string.match(part, "^([JL])!(%x+)$")
            if lw ~= nil and lk ~= nil and by_key[lk] ~= nil then
                last_pair[lw] = lk
            end
        end
    end
end

local function save()
    local payload = encode()
    if use_story_save then
        local ok, done = pcall(vise.gameui.save_set, SAVE_NAME, save_gen, payload)
        if ok and done then
            return
        end
        log("story save refused the data (" .. tostring(done) .. "); kept in .data instead")
    end
    vise.storage.set("owned_and_worn", payload)
end

-- Picks up the data of a story save the player just loaded. True when it changed.
local function read_save(): boolean
    if not use_story_save then
        return false
    end
    local ok, gen, payload = pcall(vise.gameui.save_get, SAVE_NAME)
    if not ok or type(gen) ~= "number" then
        use_story_save = false
        log("story saves unavailable; keeping gloves in .data")
        local v = vise.storage.get("owned_and_worn")
        decode(if type(v) == "string" then v else nil)
        return true
    end
    if gen == save_gen then
        return false
    end
    save_gen = gen
    decode(if type(payload) == "string" then payload else nil)
    return true
end

-- Pinned spots (stores and wardrobes) ------------------------------------------

type Spot = { kind: string, tier: string?, x: number, y: number, z: number }
local spots: { Spot } = {}
do
    local saved = vise.storage.get("spots")
    if type(saved) == "table" then
        for _, s in ipairs(saved :: { any }) do
            if type(s) == "table" and type(s.x) == "number" and type(s.y) == "number" and type(s.z) == "number"
                and (s.kind == "store" or s.kind == "wardrobe") then
                table.insert(spots, { kind = s.kind, tier = if TIERS[s.tier] then s.tier else nil, x = s.x, y = s.y, z = s.z })
            end
        end
    end
end

local function save_spots()
    vise.storage.set("spots", spots)
end

local function position(ped: string): (number?, number?, number?)
    local ok, x, y, z = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
    if ok and type(x) == "number" and type(y) == "number" and type(z) == "number" then
        return x, y, z
    end
    return nil, nil, nil
end

local function nearest_store(x: number, y: number, radius: number): ({ name: string, tier: string, x: number, y: number }?, number)
    local best, best_d = nil, radius
    for _, s in STORES do
        local d = math.sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2)
        if d <= best_d then
            best, best_d = s, d
        end
    end
    return best, best_d
end

-- Dressing ------------------------------------------------------------------------
-- The player's look is copied, every glove taken out, the new pair put in, and
-- the result loaded and put on (see the VISE cookbook, "Dressing a Ped in a
-- Model's Outfit").

local NONE16 = string.rep("\0", 16)
local NO_ITEM = "0x0000000000000000"

type Job = {
    glove: Glove?, -- nil: take gloves off
    step: string, -- "request" | "streaming" | "loading"
    request: string?, coll: number?, look: string?,
    waited: number, fit_failed: boolean,
    base: { [string]: boolean }?, -- the other pieces put on with the gloves
}
local job: Job? = nil
local misses = 0 -- dressings in a row that did not leave the gloves on
local RETRY_SECONDS = 20 -- after two misses, how long before trying again
local rest = 0

local function release(j: Job)
    if j.coll ~= nil then
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", j.coll)
        j.coll = nil
    end
    if j.request ~= nil then
        call("MISC::_RELEASE_OUTFIT_REQUEST", "h->", j.request)
        j.request = nil
    end
end

-- The player's look as a list of pieces ("0x<variant><item>").
local function pieces_of(c: number): { string }
    local out = {}
    for i = 0, 1023 do
        local piece = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", c, i)
        if type(piece) ~= "string" or piece == NO_ITEM then
            break
        end
        table.insert(out, string.upper(piece))
    end
    return out
end

-- Earbuds and headphones (garment types headphonesinner / headphonesover in the
-- wardrobe data): with them on, d-pad left opens the game's radio, so the hold
-- ignores the pad.
local EARBUD_ITEMS: { [string]: boolean } = {}
for item in string.gmatch("00676C21 077FF732 12CD39F1 3023C5CD 3E392FBB 46C38801 46FDF635 54DD23F9 5D49550B "
    .. "6C0E7A3C A25AACF5 A7B60A15 ADF2D57C B481D143 C59FB7F4 E499856E EECAC8E8 F81547F8 F9FDC1D7 FB46E856 FFD1E7E2 "
    .. "098515D3 2B4F1BC3 363D9D81 3FE1F595 4739EDBF 4D8B54D2 51FAEA0D 6F68ADC7 6FFAD36C 960AC1F8 B9A7904A "
    .. "D357D24E D6F58EFD FD5152D1", "%x+") do
    EARBUD_ITEMS[item] = true
end
local earbuds_in = false -- seen on the last look at the player's clothes

-- Some pairs show up on the lead as a different piece from the one put on (the
-- game swaps in its own version). The mod learns those pieces the first time
-- (see learn_pieces) so it can still tell the gloves are on and take them off.
local seen_as: { [string]: string } = {} -- piece (variant + item, 16 hex digits) -> glove key
do
    local saved = vise.storage.get("seen_as")
    if type(saved) == "table" then
        for item, key in saved :: { [any]: any } do
            if type(item) == "string" and type(key) == "string" then
                seen_as[item] = key
            end
        end
    end
end

-- Pairs the game takes but never shows on a lead (no piece of them ends up on
-- the lead): "J" / "L" .. key -> true. They leave the menus for that lead.
local duds: { [string]: boolean } = {}
do
    local saved = vise.storage.get("duds")
    if type(saved) == "table" then
        for k, v in saved :: { [any]: any } do
            if type(k) == "string" and v == true then
                duds[k] = true
            end
        end
    end
end

local function is_glove(piece: string): boolean
    return glove_items[string.sub(piece, -8)] == true or seen_as[string.sub(piece, 3)] ~= nil
end

-- The glove key a piece stands for.
local function glove_key_of(piece: string): string
    local full = string.sub(piece, 3)
    return seen_as[full] or full
end

-- The glove key the player wears now (nil: none), or false when it can't be
-- read; and the outfit, as a hash of every piece but the gloves.
local function wearing(ped: string): (string | boolean | nil, string?)
    local c = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if type(c) ~= "number" then
        return false, nil
    end
    local found: string? = nil
    local rest: { string } = {}
    local ok = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, c)
    local buds = false
    for _, piece in pieces_of(c) do
        if EARBUD_ITEMS[string.sub(piece, -8)] then
            buds = true
        end
        if is_glove(piece) then
            found = found or glove_key_of(piece)
        else
            table.insert(rest, piece)
        end
    end
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", c)
    if ok ~= true or #rest == 0 then
        return false, nil
    end
    earbuds_in = buds
    table.sort(rest)
    local sig = string.sub(hash_key(vise.mm3_64(table.concat(rest, ","))), -8)
    return found, sig
end

-- Builds the new look and starts loading it. False when it could not.
local function build_look(j: Job, ped: string): boolean
    local mine = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if type(mine) ~= "number" then
        return false
    end
    local copied = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, mine)
    local pieces = pieces_of(mine)
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", mine)
    if copied ~= true or #pieces == 0 then
        return false
    end
    local c = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if type(c) ~= "number" then
        return false
    end
    j.coll = c
    local base: { [string]: boolean } = {}
    for _, piece in pieces do
        if not is_glove(piece) then
            call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", c, piece)
            base[piece] = true
        end
    end
    j.base = base
    local g = j.glove
    if g ~= nil then
        local took = call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", c, "0x" .. (g.key :: string))
        if took ~= true then
            j.fit_failed = true
            return false
        end
    end
    return call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", c) == true
end

local function start_job(glove: Glove?)
    if job ~= nil then
        release(job)
    end
    job = { glove = glove, step = if glove then "request" else "build", waited = 0, fit_failed = false }
end

local learn: { glove: Glove, base: { [string]: boolean }, wait: number }? = nil

local job_ended = false -- a dressing ended (v2 reads what is on after it)
local function finish(j: Job, ok: boolean)
    release(j)
    job = nil
    job_ended = true
    if ok then
        return
    end
    if j.fit_failed then
        log("the game did not take " .. tostring(j.glove and j.glove.name))
    else
        log(string.format("dressing (%s) stopped at %s", tostring(j.glove and j.glove.name), j.step))
    end
end

-- A moment after a pair goes on: if its own piece isn't there, whatever new
-- piece came with it is how the game shows that pair.
local dud_seen: { [string]: number } = {}
local function learn_pieces(ped: string)
    local l = learn
    learn = nil
    if l == nil then
        return
    end
    local c = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if type(c) ~= "number" then
        log("learn: no collection")
        return
    end
    local ok = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, c)
    local list = pieces_of(c)
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", c)
    if ok ~= true then
        log("learn: copy failed")
        return
    end
    local own = "0X" .. (l.glove.key :: string)
    local extra: { string } = {}
    for _, piece in list do
        if piece == own or seen_as[string.sub(piece, 3)] == l.glove.key then
            log(tostring(l.glove.name) .. " shows as itself")
            return -- it shows up as itself (or as already learnt)
        end
        if not l.base[piece] then
            table.insert(extra, piece)
        end
    end
    if #extra == 0 and lead ~= nil then
        -- the game took the pair but nothing of it is on the lead: it doesn't work for them
        local who = lead :: string
        local g = l.glove
        local key = g.key :: string
        -- twice in a row, so a re-dress by the game in between doesn't count
        dud_seen[who .. key] = (dud_seen[who .. key] or 0) + 1
        if dud_seen[who .. key] < 2 then
            log(string.format("%s: nothing of them on the lead (1st time)", tostring(g.name)))
            return
        end
        duds[who .. key] = true
        vise.storage.set("duds", duds)
        if owned[key] then
            owned[key] = nil
            call("VISE::_ADD_CASH", "u32,i64->i64", 0x96F2DE61, g.price :: number) -- money back, to the wallet
        end
        if worn[who] == key then
            worn[who] = nil
        end
        if last_pair[who] == key then
            last_pair[who] = nil
        end
        for sig, k in looks[who] do
            if k == key then
                looks[who][sig] = "-"
            end
        end
        save()
        log(string.format("%s don't show on this lead; taken out of the menus and refunded", tostring(g.name)))
        notify(string.format("%s don't work on this character. Refunded $%d.", g.name :: string, g.price :: number))
        return
    end
    if #extra > 2 then
        log(string.format("%s: %d new pieces, too many to tell", tostring(l.glove.name), #extra))
        return
    end
    for _, piece in extra do
        seen_as[string.sub(piece, 3)] = l.glove.key :: string
        log(string.format("%s shows as %s", tostring(l.glove.name), piece))
    end
    vise.storage.set("seen_as", seen_as)
end

local function step_job(dt: number, ped: string)
    local j = job
    if j == nil then
        return
    end
    j.waited += dt
    if j.waited > GIVE_UP_SECONDS then
        log("dressing took too long; dropped")
        finish(j, false)
        return
    end
    local g = j.glove
    if j.step == "request" and g ~= nil then
        local req = call("VISE::_REQUEST_MODEL_OUTFIT", "u64,u32->h", vise.mm3_64(g.model), g.outfit)
        if type(req) ~= "string" or req == NONE16 then
            log("the game refused the outfit that carries " .. tostring(g.name))
            j.fit_failed = true
            finish(j, false)
            return
        end
        j.request, j.step = req, "streaming"
    elseif j.step == "streaming" then
        if call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", j.request) == true then
            j.step = "build"
        end
    elseif j.step == "build" then
        if build_look(j, ped) then
            j.step = "loading"
        else
            finish(j, false)
        end
    elseif j.step == "loading" then
        j.look = j.look or call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", j.coll)
        if j.look ~= nil and call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", j.look) == true then
            call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", ped, j.look, false)
            if j.glove ~= nil and j.base ~= nil then
                -- look at what went on a moment later, before anything else dresses the lead
                j.step, j.waited = "verify", 0
                learn = { glove = j.glove :: Glove, base = j.base :: { [string]: boolean }, wait = 0 }
            else
                finish(j, true)
            end
        end
    elseif j.step == "verify" then
        if j.waited >= 1.5 then
            learn_pieces(ped)
            finish(j, true)
        end
    end
end

-- The menus -----------------------------------------------------------------------

type Menu = {
    where: string, -- "store" | "wardrobe" | "setup"
    tier: string?,
    level: string, -- "kinds" | "pairs"
    kinds: { string },
    kind: string?,
    page: number,
    rows: { any }, -- what each row does: a kind, a Glove, "off" or "more"
}
local menu: Menu? = nil
local pending: string? = nil -- a setup action (setup list or VISE menu), done on the next tick
local lead: string? = nil -- "J" / "L" while the player is one of the leads

-- Whether a pair is made for the lead's body. Gloves are cut for a man's or a
-- woman's hands: on the other body the hands vanish. A pair either lead wears
-- in the game fits them; any other pair goes by the bodies of the models that wear it.
local function fits_lead(g: Glove): boolean
    if lead == nil then
        return false
    end
    local who = lead :: string
    if duds[who .. (g.key :: string)] then
        return false
    end
    if g.fits ~= "" then
        return string.find(g.fits, who, 1, true) ~= nil
    end
    if g.body ~= "" then
        return string.find(g.body, if who == "J" then "M" else "F", 1, true) ~= nil
    end
    return true -- only story characters wear it: no way to tell from the name
end

local function pairs_for(m: Menu, kind: string): { Glove }
    local out = {}
    for _, g in GLOVES do
        if g.kind == kind and fits_lead(g) and (m.where == "store" or owned[g.key :: string]) then
            table.insert(out, g)
        end
    end
    return out
end

local SETUP_ROWS = {
    { "hats_here", "Gloves Next To Hats" },
    { "wardrobe_here", "Put Wardrobe Here" },
    { "remove_here", "Remove Spot Here" },
    { "designer_here", "Designer Gloves Shelf Here" },
    { "sports_here", "Sports Gloves Shelf Here" },
    { "street_here", "Street Gloves Shelf Here" },
    { "thrift_here", "Thrift Gloves Shelf Here" },
}

-- Try-on: the row the list has highlighted, followed from the same d-pad
-- presses the list module reads (it has no way to say which row is lit).
local MENU_UP = vise.joaat("INPUT_GAME_MENU_UP")
local MENU_DOWN = vise.joaat("INPUT_GAME_MENU_DOWN")
local TRY_ON_DELAY = 0.35 -- seconds on a row before the pair goes on
local hovered = 1
local held: { [number]: boolean } = {}
local trying: Glove? = nil -- the pair on show while browsing (not bought)
local try_wait = 0

local function button_down(b: number): boolean
    return call("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, b) == true
end

local function open_menu(m: Menu, highlight: number?)
    local rows: { ListMenu.Row } = {}
    m.rows = {}
    local function add(text: string, what: any)
        table.insert(rows, text)
        table.insert(m.rows, what)
    end
    if m.where == "setup" then
        for _, r in SETUP_ROWS do
            add(r[2], r[1])
        end
    elseif m.level == "kinds" then
        if lead ~= nil and worn[lead :: string] ~= nil then
            add(TAKE_OFF, "off")
        end
        for _, k in m.kinds do
            add(KIND_NAMES[k], k)
        end
    else
        local list = pairs_for(m, m.kind :: string)
        local first = (m.page - 1) * PAGE_SIZE + 1
        for i = first, math.min(#list, first + PAGE_SIZE - 1) do
            local g = list[i]
            local key = g.key :: string
            local tag = if lead ~= nil and worn[lead :: string] == key then WEARING
                elseif owned[key] then OWNED
                else money_text(g.price :: number)
            local text = if m.where == "store" then (g.name :: string) .. "  " .. tag
                else (g.name :: string) .. (if tag == WEARING then "  " .. WEARING else "")
            add(text, g)
        end
        if #list > first + PAGE_SIZE - 1 then
            add(MORE, "more")
        end
    end
    if #rows == 0 then
        notify(NONE_OWNED)
        menu = nil
        return
    end
    local first_row = math.min(highlight or 1, #rows)
    local ok, why = ListMenu.open(rows, { highlight = first_row })
    if not ok then
        log("no list: " .. tostring(why))
        menu = nil
        return
    end
    menu = m
    hovered = first_row
    for _, b in { MENU_UP, MENU_DOWN } do
        held[b] = button_down(b) -- a button already down is no press until let go
    end
end

local function open_place(where: string, tier: string?)
    local kinds: { string } = {}
    if where == "store" then
        for _, k in TIERS[tier or "street"] do
            for _, g in GLOVES do
                if g.kind == k and fits_lead(g) then
                    table.insert(kinds, k)
                    break
                end
            end
        end
    else
        local seen: { [string]: boolean } = {}
        for _, g in GLOVES do
            if owned[g.key :: string] and fits_lead(g) and not seen[g.kind] then
                seen[g.kind] = true
            end
        end
        for _, k in { "work", "disposable", "chemical", "heatresistant", "casual", "tactical", "wrap", "novelty", "sports" } do
            if seen[k] then
                table.insert(kinds, k)
            end
        end
    end
    open_menu({ where = where, tier = tier, level = "kinds", kinds = kinds, page = 1, rows = {} })
end

-- Puts a pair on (nil: off) and keeps it with the outfit on now. just_now: the
-- hold button, which takes the outfit's gloves off or puts them back on
-- without changing what the outfit keeps.
local function wear(g: Glove?, just_now: boolean?)
    if lead == nil then
        return
    end
    local who = lead :: string
    trying = nil -- bought or chosen: no longer just on show
    worn[who] = if g then g.key else nil
    local sig = last_look[who]
    if sig ~= nil and not just_now then
        local n = 0
        for _ in pairs(looks[who]) do
            n += 1
        end
        if looks[who][sig] ~= nil or n < MAX_LOOKS then
            looks[who][sig] = if g then g.key :: string else "-"
        end
    end
    misses = 0
    save()
    start_job(g)
end

-- The game's list keeps the old rows when a new list opens on the tick the old
-- one closed (the kinds came back with the pairs under them), so a list that
-- follows a pick or a back opens a few ticks later.
local queued: { m: Menu, highlight: number?, wait: number }? = nil
local function later(m: Menu, highlight: number?)
    queued = { m = m, highlight = highlight, wait = 3 }
end

local function pick(m: Menu, row: number)
    local what = m.rows[row]
    if m.where == "setup" then
        pending = what
        return
    elseif what == "off" then
        wear(nil)
        return
    elseif what == "more" then
        m.page += 1
        later(m)
        return
    elseif type(what) == "string" then
        m.level, m.kind, m.page = "pairs", what, 1
        later(m)
        return
    end
    local g = what :: Glove
    local key = g.key :: string
    if not owned[key] then
        local price = g.price :: number
        -- cash first, then the bank card, like paying at a till
        local bucket: number? = nil
        for _, b in { 0x96F2DE61, 0x545AA73A } do -- wallet, bank
            local have = call("VISE::_ADD_CASH", "u32,i64->i64", b, 0)
            if type(have) == "number" and have >= price then
                bucket = b
                break
            end
        end
        if bucket == nil then
            notify(NO_MONEY)
            later(m, row)
            return
        end
        local after = call("VISE::_ADD_CASH", "u32,i64->i64", bucket, -price)
        if type(after) ~= "number" or after < 0 then
            log("payment failed")
            later(m, row)
            return
        end
        owned[key] = true
        wardrobe_dirty = true -- v2: into the game's wardrobe too
        log(string.format("bought %s for $%d", g.name :: string, price))
    end
    wear(g)
    later(m, row) -- the row now says Wearing
end

-- VISE menu: pin spots ----------------------------------------------------------------


local bridge = MenuBridge.new()
local page = bridge:add_menu("purchasable_gloves", "Gloves", "Put the gloves prompt where you stand.")

for _, a in {
    { "store_here", "Put Gloves Shelf Here", "A store's tier comes from the store you're in." },
    { "thrift_here", "Thrift Gloves Shelf Here", "" },
    { "street_here", "Street Gloves Shelf Here", "" },
    { "sports_here", "Sports Gloves Shelf Here", "" },
    { "designer_here", "Designer Gloves Shelf Here", "" },
    { "wardrobe_here", "Put Wardrobe Here", "" },
    { "remove_here", "Remove Spot Here", "The nearest pinned spot within 5 m." },
} do
    local id = a[1]
    page:add_action(id, a[2], a[3], function()
        pending = id
    end)
end
bridge:sync(true)

-- Looks for the object the game's own prompt is on (the hats display), and logs
-- it: the next step is to find that display in every store by itself.
local function probe_prompt_target(ped: string)
    local tries: { { any } } = {
        { "PLAYER::_GET_PROMPT_TARGET_ENTITY", "i32->h", 0 },
        { "PLAYER::_GET_LOCAL_PLAYER_TARGET_OF_ITEM_INTERACTION", "i32->h", 0 },
        { "PLAYER::GET_PLAYER_INTERACTION_TARGET_ENTITY", "i32->h", 0 },
    }
    local found = false
    for _, t in tries do
        local ok, h = pcall(vise.native.call, t[1], t[2], t[3])
        if ok and type(h) == "string" and vise.native.handle_valid(h) then
            local model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
            local x, y, z = position(h)
            local heading = call("ENTITY::GET_ENTITY_HEADING", "h->f32", h)
            log(string.format("hats: %s gave model %s at %.2f, %.2f, %.2f heading %.3f",
                t[1], tostring(model), x or 0, y or 0, z or 0, heading or 0))
            found = true
        else
            log("hats: " .. t[1] .. " gave nothing (" .. tostring(h) .. ")")
        end
    end
    if not found then
        log("hats: no display found; the shelf is pinned where you stand")
    end
end

local function do_pending(ped: string)
    local action = pending
    pending = nil
    if action == nil then
        return
    end
    local x, y, z = position(ped)
    if x == nil or y == nil or z == nil then
        return
    end
    if action == "remove_here" then
        local best, best_d = nil, 5
        for i, s in spots do
            local d = math.sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2 + (s.z - z) ^ 2)
            if d <= best_d then
                best, best_d = i, d
            end
        end
        if best ~= nil then
            table.remove(spots, best)
            save_spots()
            notify("Spot removed.")
        end
        return
    end
    local spot: Spot = { kind = "store", x = x, y = y, z = z }
    if action == "wardrobe_here" then
        spot.kind = "wardrobe"
    elseif action == "store_here" or action == "hats_here" then
        local s = nearest_store(x, y, STORE_RADIUS * 2)
        spot.tier = if s then s.tier else "street"
        if action == "hats_here" then
            probe_prompt_target(ped)
            -- on the display in front of the player, not at their feet
            local ok, fx, fy = pcall(vise.native.call, "ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", ped)
            if ok and type(fx) == "number" and type(fy) == "number" then
                spot.x, spot.y = x + fx * HATS_AHEAD, y + fy * HATS_AHEAD
            end
            spot.z = z + HATS_UP
        end
    else
        spot.tier = string.match(action, "^(%a+)_here$")
    end
    table.insert(spots, spot)
    save_spots()
    log(string.format("pinned %s %s at %.1f, %.1f, %.1f", spot.kind, tostring(spot.tier), x, y, z))
    notify(if spot.kind == "wardrobe" then "Wardrobe set." else "Gloves shelf set.")
end

-- The prompt -------------------------------------------------------------------------

type Place = { where: string, tier: string?, id: string, x: number, y: number, z: number }
local place: Place? = nil -- where the prompt is now
local prompt_id: number? = nil

local function drop_prompt()
    if prompt_id ~= nil then
        pcall(Prompt.remove, prompt_id)
        prompt_id = nil
    end
    place = nil
end

-- Where the player is: a pinned spot, then a known store. nil: nowhere.
-- The store's cashier: clothing stores are staffed by shopkeeper models of
-- their own, standing behind the till. The prompt goes on the counter in front
-- of them.
-- Every other service ped (tools/make_staff_list.py): a store whose cashiers
-- aren't shopkeeper models gets its prompt in front of whichever staff are there.
-- STAFF BEGIN
local STAFF_NAMES = [[
s_f_x_aa_airlineattendant_00 s_f_x_aa_alderneyjoes_00 s_f_x_aa_ammunationcity_00
s_f_x_aa_ammunationphils_00 s_f_x_aa_ammunationrural_00 s_f_x_aa_artmuseumstaff_00
s_f_x_aa_attractionstaffzookeeper_00 s_f_x_aa_banktellerhigh_00 s_f_x_aa_banktellerlow_00
s_f_x_aa_banktellermid_00 s_f_x_aa_barhipsterstaff_00 s_f_x_aa_baristacuban_00
s_f_x_aa_baristafranchise_00 s_f_x_aa_baristahipstaff_00 s_f_x_aa_barstaffcasual_00
s_f_x_aa_barstaffevents_00 s_f_x_aa_barstaffformal_00 s_f_x_aa_barstaffmid_00
s_f_x_aa_barstaffthevault_00 s_f_x_aa_bartenderdive_00 s_f_x_aa_bartendergeneralsexy_00
s_f_x_aa_burgershotstaff_00 s_f_x_aa_carrentalstaff_00 s_f_x_aa_chaceysstaff_00 s_f_x_aa_cleaner_00
s_f_x_aa_clothingshoplow_00 s_f_x_aa_clubdj_00 s_f_x_aa_concessionstaff_00
s_f_x_aa_countryclubstaff_00 s_f_x_aa_countryclubstaffbar_00 s_f_x_aa_countryclubstaffrestaurant_00
s_f_x_aa_delicafe_00 s_f_x_aa_delistaffethnic_00 s_f_x_aa_delistaffhealthy_00
s_f_x_aa_djbeach_mixed_mixed_mid_00 s_f_x_aa_djhiphop_mixed_mixed_mid_00
s_f_x_aa_djtechno_nightlife_mixed_mid_00 s_f_x_aa_dockworker_00 s_f_x_aa_driverbus_00
s_f_x_aa_emt_00 s_f_x_aa_equestrianstaff_00 s_f_x_aa_factoryworker_00 s_f_x_aa_farmworkermigrant_00
s_f_x_aa_fastfoodmarbles_00 s_f_x_aa_fleecabankteller_00 s_f_x_aa_foodtruckstaff_00
s_f_x_aa_frankswaffles_00 s_f_x_aa_funeralhomestaff_00 s_f_x_aa_gasstation_uniform_mixed_mid_00
s_f_x_aa_genmech_00 s_f_x_aa_gymstaffcasual_00 s_f_x_aa_gymstaffhigh_00
s_f_x_aa_hankswafflesstaff_00 s_f_x_aa_homeslice_00 s_f_x_aa_hotelstaffcasual_00
s_f_x_aa_hotelstafffrontdeskhigh_00 s_f_x_aa_hotelstafffrontdeskhip_00
s_f_x_aa_hotelstafffrontdesklow_00 s_f_x_aa_hotelstafffrontdeskmid_00 s_f_x_aa_hotelstaffmid_00
s_f_x_aa_industrialcleaner_00 s_f_x_aa_jewelrystorelow_00 s_f_x_aa_kitchenstaffcasual_00
s_f_x_aa_kitchenstaffformal_00 s_f_x_aa_mansionstaffhousekeeper_00
s_f_x_aa_marinaattendantformal_00 s_f_x_aa_marinastaff_00 s_f_x_aa_medicalstaff_00
s_f_x_aa_migrantworker_casual_mixed_low_00 s_f_x_aa_milkking_00 s_f_x_aa_oceanariumstaffgeneral_00
s_f_x_aa_oceanariumstaffwetsuit_00 s_f_x_aa_officeworkercasual_00 s_f_x_aa_officeworkermid_00
s_f_x_aa_parkingattendant_00 s_f_x_aa_pawnshopstafflow_00 s_f_x_aa_pawnshopstaffmid_00
s_f_x_aa_peeweesstaff_00 s_f_x_aa_pollodiablostaff_00 s_f_x_aa_postalworker_00
s_f_x_aa_restaurantstaffbeachclub_00 s_f_x_aa_restaurantstaffcasual_00
s_f_x_aa_restaurantstafffancymid_00 s_f_x_aa_restaurantstaffhostcasual_00
s_f_x_aa_restaurantstaffhostformal_00 s_f_x_aa_restaurantstafficecream_00
s_f_x_aa_restaurantstaffruraldinner_00 s_f_x_aa_sanitationworker_00 s_f_x_aa_scooterbros_00
s_f_x_aa_shopelectronicshigh_00 s_f_x_aa_shopkeeperartisanal_00 s_f_x_aa_shopkeeperbodega_00
s_f_x_aa_shopkeepercarsales_00 s_f_x_aa_shopkeepercarsales_high_00
s_f_x_aa_shopkeeperclothinghigh_00 s_f_x_aa_shopkeeperclothingmid_00
s_f_x_aa_shopkeeperclothingstorefashion_00 s_f_x_aa_shopkeeperconveniencestorefranchise_00
s_f_x_aa_shopkeeperconveniencestoremarket_00 s_f_x_aa_shopkeepereris_00
s_f_x_aa_shopkeeperfleamarket_00 s_f_x_aa_shopkeeperjewelryhigh_00 s_f_x_aa_shopkeeperjewelrymid_00
s_f_x_aa_shopkeepershoestafflow_00 s_f_x_aa_shopkeepershoestaffmall_00
s_f_x_aa_shopkeeperthrifthip_00 s_f_x_aa_shopliquor_00 s_f_x_aa_shopliquorlow_00
s_f_x_aa_spastaff_00 s_f_x_aa_speedwaystaff_00 s_f_x_aa_tacobomb_00 s_f_x_aa_tollboothattendant_00
s_f_x_aa_warehouseworker_00 s_f_x_aa_winerystaff_00 s_f_x_aa_winerystaffcasual_00
s_f_x_aa_yachtcaptainmid_00 s_f_x_aa_yachtcrewmid_00 s_f_x_ab_tattooparlour_casual_mixed_low_00
s_f_x_ab_tattoopatron_00 s_f_x_ct_crosstowncutz_00 s_f_x_ct_tattooparlour_casual_mixed_low_00
s_f_x_ct_tattoopatron_00 s_f_x_di_daltonislandhousekeeper_00 s_f_x_dl_restaurantstaffbeachclub_00
s_f_x_dt_tattooparlour_casual_mixed_low_00 s_f_x_dt_tattoopatron_00 s_f_x_ha_kurtsbarber_00
s_f_x_ha_sarasunisexsalon_00 s_f_x_ha_tattooparlour_casual_mixed_low_00 s_f_x_ha_tattoopatron_00
s_f_x_kc_firefighteruniform_00 s_f_x_kl_barnaclebeauties_00 s_f_x_kl_bartenderdive_00
s_f_x_kl_tattooparlour_casual_mixed_low_00 s_f_x_kl_tattoopatron_00 s_f_x_kl_waitstaff_00
s_f_x_lc_firefighteruniform_00 s_f_x_lc_tattoopatron_00 s_f_x_lx_firefighteruniform_00
s_f_x_mc_firefighteruniform_00 s_f_x_ob_gabrielwexler_00 s_f_x_ob_tattooparlour_casual_mixed_low_00
s_f_x_ob_tattoopatron_00 s_f_x_pg_firefighterstation_00 s_f_x_pg_pearlhousesalon_00
s_f_x_pg_stripclubbarstaff_00 s_f_x_pg_stripclubdancers_00
s_f_x_pg_tattooparlour_casual_mixed_low_00 s_f_x_pg_tattoopatron_00 s_f_x_rr_salonbelle_00
s_f_x_rr_tattoopatron_00 s_f_x_sy_clipfade_00 s_f_x_sy_tattooparlour_casual_mixed_low_00
s_f_x_vd_firefighteruniform_00 s_f_x_wb_oomph_00 s_f_x_yh_gymstaffhigh_00
s_f_x_yh_yhotelstaffconcierge_00 s_f_x_yh_yhotelstafffrontdesk_00
s_f_x_yh_yhotelstaffhousekeeper_00 s_f_x_yh_yhotelstaffrestauranthost_00
s_f_y_aa_attractionsstaff_00 s_f_y_aa_bartendernine1nine_00 s_f_y_aa_bikinicarwash_00
s_f_y_aa_dancernine1nine_00 s_f_y_aa_dancernine1ninecuban_00 s_f_y_aa_waitingstaffformal_00
s_f_y_ap_flightschool_00 s_f_y_di_waitingstaffformal_00 s_f_y_ff_starlet_00 s_m_m_barstaff_low_00
s_m_m_driver_truck_00 s_m_m_yacht_staff_00 s_m_x_aa_airboatdriver_00 s_m_x_aa_airfieldoperator_00
s_m_x_aa_airlineattendant_00 s_m_x_aa_airplanepilot_00 s_m_x_aa_alderneyjoes_00
s_m_x_aa_ammunationcity_00 s_m_x_aa_ammunationrural_00 s_m_x_aa_armoredtruckdriver_00
s_m_x_aa_artmuseumstaff_00 s_m_x_aa_attractionstaffmaintenance_00
s_m_x_aa_attractionstaffzookeeper_00 s_m_x_aa_banktellerhigh_00 s_m_x_aa_banktellerlow_00
s_m_x_aa_banktellermid_00 s_m_x_aa_barhipsterstaff_00 s_m_x_aa_baristafranchise_00
s_m_x_aa_baristahipstaff_00 s_m_x_aa_barstaff_00 s_m_x_aa_barstaffcasual_00
s_m_x_aa_barstaffevents_00 s_m_x_aa_barstaffformal_00 s_m_x_aa_barstaffmid_00
s_m_x_aa_bartenderdive_00 s_m_x_aa_bridgeoperator_00 s_m_x_aa_burgershotstaff_00
s_m_x_aa_carrentalstaff_00 s_m_x_aa_carwashstaff_00 s_m_x_aa_cattlerancher_00
s_m_x_aa_cellericatenders_00 s_m_x_aa_cemeterycaretaker_00 s_m_x_aa_chaceysstaff_00
s_m_x_aa_clothingshoplow_00 s_m_x_aa_clubdj_00 s_m_x_aa_concessionstaff_00
s_m_x_aa_construction_uniform_mixed_mid_00 s_m_x_aa_constructionsupervisor_00
s_m_x_aa_constructionworker_00 s_m_x_aa_contractor_00 s_m_x_aa_countryclubstaff_00
s_m_x_aa_countryclubstaffbar_00 s_m_x_aa_countryclubstaffmaintenance_00
s_m_x_aa_countryclubstaffrestaurant_00 s_m_x_aa_delicafe_00 s_m_x_aa_delistaffethnic_00
s_m_x_aa_delistaffhealthy_00 s_m_x_aa_deliverydrivercorporate_00 s_m_x_aa_deliverydriverfood_00
s_m_x_aa_deliverydriverindependent_00 s_m_x_aa_djbeach_mixed_mixed_mid_00
s_m_x_aa_djhiphop_mixed_mixed_mid_00 s_m_x_aa_djtechno_nightlife_mixed_mid_00
s_m_x_aa_dockworker_00 s_m_x_aa_driverbus_00 s_m_x_aa_drivercoachbus_00 s_m_x_aa_driverferry_00
s_m_x_aa_driverprivate_00 s_m_x_aa_drivertrain_00 s_m_x_aa_emt_00 s_m_x_aa_equestrianstaff_00
s_m_x_aa_factoryworker_00 s_m_x_aa_factoryworkerskilled_00 s_m_x_aa_farmworkerdairy_00
s_m_x_aa_farmworkermigrant_00 s_m_x_aa_farmworkerrural_00 s_m_x_aa_fastfoodmarbles_00
s_m_x_aa_fleecabankteller_00 s_m_x_aa_foodtruckstaff_00 s_m_x_aa_frankswaffles_00
s_m_x_aa_funeralhomestaff_00 s_m_x_aa_gasstation_00 s_m_x_aa_gasstation_uniform_mixed_mid_00
s_m_x_aa_genmech_00 s_m_x_aa_genmechanic_00 s_m_x_aa_golfercaddy_00 s_m_x_aa_gymstaffcasual_00
s_m_x_aa_gymstaffhigh_00 s_m_x_aa_hankswafflesstaff_00 s_m_x_aa_helipadoperator_00
s_m_x_aa_homeslice_00 s_m_x_aa_hotelstaffbellhigh_00 s_m_x_aa_hotelstaffbellhip_00
s_m_x_aa_hotelstaffbelllow_00 s_m_x_aa_hotelstaffcasual_00 s_m_x_aa_hotelstafffrontdeskhigh_00
s_m_x_aa_hotelstafffrontdeskhip_00 s_m_x_aa_hotelstafffrontdesklow_00
s_m_x_aa_hotelstafffrontdeskmid_00 s_m_x_aa_hotelstaffmid_00 s_m_x_aa_hotelstaffvalet_00
s_m_x_aa_industrialcleaner_00 s_m_x_aa_jewelrystorelow_00 s_m_x_aa_junkyardstaffrural_00
s_m_x_aa_kitchenstaffcasual_00 s_m_x_aa_kitchenstaffformal_00 s_m_x_aa_labresearcher_00
s_m_x_aa_landscaper_00 s_m_x_aa_landscaperlow_00 s_m_x_aa_loggingworker_00 s_m_x_aa_ltf_00
s_m_x_aa_marinaattendantformal_00 s_m_x_aa_marinastaff_00 s_m_x_aa_medicalstaff_00
s_m_x_aa_migrantworker_casual_mixed_low_00 s_m_x_aa_municipalworker_00
s_m_x_aa_municipalworkerservice_00 s_m_x_aa_navycasual_00 s_m_x_aa_navycombat_00
s_m_x_aa_navypilot_00 s_m_x_aa_oceanariumstaffgeneral_00 s_m_x_aa_oceanariumstaffwetsuit_00
s_m_x_aa_officeworkercasual_00 s_m_x_aa_officeworkermid_00 s_m_x_aa_operatorferry_00
s_m_x_aa_parkingattendant_00 s_m_x_aa_pawnshopstafflow_00 s_m_x_aa_pawnshopstaffmid_00
s_m_x_aa_peeweesstaff_00 s_m_x_aa_photographer_00 s_m_x_aa_pollodiablostaff_00
s_m_x_aa_postalworker_00 s_m_x_aa_restaurantstaffbeachclub_00 s_m_x_aa_restaurantstaffcasual_00
s_m_x_aa_restaurantstafffancymid_00 s_m_x_aa_restaurantstaffhostcasual_00
s_m_x_aa_sanitationworker_00 s_m_x_aa_scooterbros_00 s_m_x_aa_scrapyardstaff_00
s_m_x_aa_shootinglodgestaff_00 s_m_x_aa_shootingrangeworker_00 s_m_x_aa_shopelectronicshigh_00
s_m_x_aa_shopelectronicslow_00 s_m_x_aa_shopkeeperartisanal_00 s_m_x_aa_shopkeeperbodega_00
s_m_x_aa_shopkeepercarsales_00 s_m_x_aa_shopkeepercarsaleshigh_00 s_m_x_aa_shopkeepercarsaleslow_00
s_m_x_aa_shopkeeperclothinghigh_00 s_m_x_aa_shopkeeperclothingmid_00
s_m_x_aa_shopkeeperclothingstorefashion_00 s_m_x_aa_shopkeeperconveniencestorefranchise_00
s_m_x_aa_shopkeeperconveniencestoremarket_00 s_m_x_aa_shopkeepereris_00
s_m_x_aa_shopkeeperfleamarket_00 s_m_x_aa_shopkeeperjewelryhigh_00
s_m_x_aa_shopkeeperseafoodvendor_00 s_m_x_aa_shopkeepershoestafflow_00
s_m_x_aa_shopkeepershoestaffmall_00 s_m_x_aa_shopkeeperthrifthip_00 s_m_x_aa_shopliquor_00
s_m_x_aa_shopliquorlow_00 s_m_x_aa_speedwaystaff_00 s_m_x_aa_speedwaystaffhighvis_00
s_m_x_aa_tacobomb_00 s_m_x_aa_taxidriver_00 s_m_x_aa_towtruckdriver_00 s_m_x_aa_utilitiesworker_00
s_m_x_aa_valet_00 s_m_x_aa_waitingstaffformal_00 s_m_x_aa_warehouseworker_00
s_m_x_aa_yachtcaptainmid_00 s_m_x_aa_yachtcrewmid_00 s_m_x_ab_tattooparlour_casual_mixed_low_00
s_m_x_ab_tattoopatron_00 s_m_x_bv_tacticallight_00 s_m_x_ca_tacticalheavy_00
s_m_x_ca_tacticallight_00 s_m_x_ct_crosstowncutz_00 s_m_x_ct_tattooparlour_casual_mixed_low_00
s_m_x_ct_tattoopatron_00 s_m_x_di_waitingstaffformal_00 s_m_x_dt_tattooparlour_casual_mixed_low_00
s_m_x_dt_tattoopatron_00 s_m_x_ha_kurtsbarber_00 s_m_x_ha_sarasunisexsalon_00
s_m_x_ha_tattooparlour_casual_mixed_low_00 s_m_x_ha_tattoopatron_00 s_m_x_kc_firefighteruniform_00
s_m_x_kc_tacticalheavy_00 s_m_x_kc_tacticallight_00 s_m_x_kl_barnaclebeauties_00
s_m_x_kl_bartenderdive_00 s_m_x_kl_musicianrock_00 s_m_x_kl_navydressuniform_00
s_m_x_kl_tattooparlour_casual_mixed_low_00 s_m_x_kl_tattoopatron_00 s_m_x_lc_firefighteruniform_00
s_m_x_lc_salonparez_00 s_m_x_lc_salonperez_00 s_m_x_lc_tacticalheavy_00 s_m_x_lc_tacticallight_00
s_m_x_lc_tattoopatron_00 s_m_x_li_tattooparlour_casual_mixed_low_00
s_m_x_lp_tattooparlour_casual_mixed_low_00 s_m_x_lx_firefighteruniform_00 s_m_x_lx_tacticalheavy_00
s_m_x_mc_firefighteruniform_00 s_m_x_mc_tacticalheavy_00 s_m_x_mc_tacticallight_00
s_m_x_ob_gabrielwexler_00 s_m_x_ob_tattooparlour_casual_mixed_low_00 s_m_x_ob_tattoopatron_00
s_m_x_pg_firefighterstation_00 s_m_x_pg_stripclubdelights_00 s_m_x_pg_tacticallight_00
s_m_x_pg_tattooparlour_casual_mixed_low_00 s_m_x_pg_tattoopatron_00 s_m_x_rr_salonbelle_00
s_m_x_rr_tattooparlour_casual_mixed_low_00 s_m_x_rr_tattoopatron_00 s_m_x_sy_clipfade_00
s_m_x_sy_tattooparlour_casual_mixed_low_00 s_m_x_vb_tacticallight_00 s_m_x_vc_tacticallight_00
s_m_x_vd_firefighteruniform_00 s_m_x_vd_tacticalheavy_00 s_m_x_vd_tacticallight_00
s_m_x_wb_oomph_00 s_m_x_yh_gymstaffhigh_00 s_m_x_yh_yhotelstaffbell_00
s_m_x_yh_yhotelstaffconcierge_00 s_m_x_yh_yhotelstafffrontdesk_00
s_m_x_yh_yhotelstaffhousekeeper_00 s_m_x_yh_yhotelstaffrestauranthost_00
s_m_x_yh_yhotelstaffvalet_00 s_m_x_yh_yhotelstaffvaletsupervisor_00 s_m_y_aa_attractionsstaff_00
s_m_y_ap_flightschool_00
]]
-- STAFF END
local STAFF_MODELS: { [string]: boolean } = {}
for name in string.gmatch(STAFF_NAMES, "%S+") do
    STAFF_MODELS[hash_key(vise.mm3_64(name))] = true
end
local KEEPER_MODELS: { [string]: boolean } = {}
for _, name in {
    "shopkeeperclothinghigh_00", "shopkeeperclothingmid_00", "shopkeeperclothingstorefashion_00",
    "shopkeeperthrifthip_00", "shopkeepereris_00", "clothingshoplow_00",
    "shopkeepershoestafflow_00", "shopkeepershoestaffmall_00", "shopkeeperfleamarket_00",
    "shopkeeperartisanal_00", "shopkeeperjewelryhigh_00", "shopkeeperjewelrymid_00", "jewelrystorelow_00",
} do
    KEEPER_MODELS[hash_key(vise.mm3_64("s_f_x_aa_" .. name))] = true
    KEEPER_MODELS[hash_key(vise.mm3_64("s_m_x_aa_" .. name))] = true
end
local COUNTER_AHEAD = 0.75 -- metres in front of the cashier: on the counter
local PAIR_DISTANCE = 4 -- staff this close together are taken to be at the tills
local SCAN_STEP = 4 -- metres between the points searched for staff
local SCAN_SPAN = 4 -- points each way from the player (a 9 x 9 grid, 32 m across), searched over and over

type Keeper = { x: number, y: number, z: number, fx: number, fy: number, order: number, shopkeeper: boolean }
type Search = { keepers: { [string]: Keeper }, count: number, probes: number, said_none: boolean }

local searches: { [string]: Search } = {} -- store name -> its staff search
local counters: { [string]: { x: number, y: number, z: number } } = {} -- store name -> prompt spot
local said_scan_error = false

-- The counter: the staff member with most colleagues near them (the tills
-- usually have two), in front of the middle of them and their nearest colleague.
local function choose_counter(store_name: string, search: Search)
    -- shopkeepers when there are any, else the other staff
    local any_shopkeeper = false
    for _, k in search.keepers do
        any_shopkeeper = any_shopkeeper or k.shopkeeper
    end
    local pool: { [string]: Keeper } = {}
    for h, k in search.keepers do
        if k.shopkeeper == any_shopkeeper then
            pool[h] = k
        end
    end
    local best: Keeper? = nil
    local best_n = -1
    for _, k in pool do
        local n = 0
        for _, o in pool do
            if o ~= k and math.sqrt((o.x - k.x) ^ 2 + (o.y - k.y) ^ 2) <= PAIR_DISTANCE then
                n += 1
            end
        end
        if best == nil or n > best_n or (n == best_n and k.order < best.order) then
            best, best_n = k, n
        end
    end
    if best == nil then
        return
    end
    local b = best :: Keeper
    local mate: Keeper? = nil
    local mate_d = PAIR_DISTANCE
    for _, o in pool do
        local d = math.sqrt((o.x - b.x) ^ 2 + (o.y - b.y) ^ 2)
        if o ~= b and d <= mate_d then
            mate, mate_d = o, d
        end
    end
    local cx, cy, fx, fy = b.x, b.y, b.fx, b.fy
    if mate ~= nil then
        local m = mate :: Keeper
        cx, cy = (b.x + m.x) / 2, (b.y + m.y) / 2
        local sx, sy = b.fx + m.fx, b.fy + m.fy
        local len = math.sqrt(sx * sx + sy * sy)
        if len > 0.5 then
            fx, fy = sx / len, sy / len
        end
    end
    local old = counters[store_name]
    local new = { x = cx + fx * COUNTER_AHEAD, y = cy + fy * COUNTER_AHEAD, z = b.z }
    counters[store_name] = new
    if old ~= nil and math.abs(old.x - new.x) < 0.5 and math.abs(old.y - new.y) < 0.5 then
        return
    end
    log(string.format("cashier found in %s at %.1f, %.1f (%d staff seen, %d at the till%s)", store_name,
        b.x, b.y, search.count, best_n + 1, if any_shopkeeper then "" else ", not shopkeeper models"))
end

-- A few searches a tick round the player while they are in the store; the
-- counter is chosen again whenever someone new from the staff turns up.
local function look_for_counter(store_name: string, ped: string, px: number, py: number, pz: number)
    local search = searches[store_name]
    if search == nil then
        search = { keepers = {}, count = 0, probes = 0, said_none = false }
        searches[store_name] = search
    end
    local side = SCAN_SPAN * 2 + 1
    for _ = 1, 4 do
        local i = search.probes % (side * side)
        search.probes += 1
        local gx = (i % side) - SCAN_SPAN
        local gy = (i // side) - SCAN_SPAN
        local out = buffer.create(16)
        -- these flags see shop staff indoors; (true, true, ..., false) sees nobody
        local ok, found = pcall(vise.native.call, "PED::GET_CLOSEST_PED", "v3,f32,b,b,buf,b,b,b,b->b",
            px + gx * SCAN_STEP, py + gy * SCAN_STEP, pz, SCAN_STEP * 0.75,
            true, false, out, false, false, true, false)
        if not ok and not said_scan_error then
            said_scan_error = true
            log("ped search failed: " .. tostring(found))
        end
        if ok and found == true then
            local h = buffer.readstring(out, 0, 16)
            if h ~= ped and search.keepers[h] == nil and vise.native.handle_valid(h) then
                local m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
                local is_keeper = m ~= nil and KEEPER_MODELS[hash_key(m)] == true
                if m ~= nil and (is_keeper or STAFF_MODELS[hash_key(m)]) then
                    local kx, ky, kz = position(h)
                    local okf, fx, fy = pcall(vise.native.call, "ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", h)
                    if kx ~= nil and ky ~= nil and kz ~= nil and okf and type(fx) == "number" and type(fy) == "number" then
                        search.count += 1
                        search.keepers[h] = { x = kx, y = ky, z = kz, fx = fx, fy = fy, order = search.count, shopkeeper = is_keeper }
                        choose_counter(store_name, search)
                    end
                end
            end
        end
        if search.probes == 2 * side * side and search.count == 0 and not search.said_none then
            search.said_none = true
            log(string.format("no staff seen in %s yet; no prompt there", store_name))
        end
    end
end

local function find_place(ped: string): Place?
    local x, y, z = position(ped)
    if x == nil or y == nil or z == nil then
        return nil
    end
    for i, s in spots do
        if s.kind == "wardrobe" and native_mode == "native" then
            continue -- v2: the game's own wardrobe has the gloves
        end
        if math.sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2 + (s.z - z) ^ 2) <= SPOT_RADIUS then
            return { where = s.kind, tier = s.tier, id = "spot" .. i, x = s.x, y = s.y, z = s.z }
        end
    end
    local store = nearest_store(x, y, STORE_RADIUS)
    if store == nil then
        return nil
    end
    -- a store with a pinned shelf shows the prompt only at the shelf
    for _, s in spots do
        if s.kind == "store" and math.sqrt((s.x - store.x) ^ 2 + (s.y - store.y) ^ 2) <= STORE_RADIUS then
            return nil
        end
    end
    -- only once the player is inside the building (the game puts them in an interior)
    local interior = call("INTERIOR::GET_INTERIOR_FROM_ENTITY", "h->i32", ped)
    if type(interior) ~= "number" or interior == 0 then
        return nil
    end
    -- on the counter in front of the cashier once they are found
    look_for_counter(store.name, ped, x, y, z)
    local c = counters[store.name]
    if c ~= nil then
        return { where = "store", tier = store.tier, id = string.format("%s counter %.0f %.0f", store.name, c.x, c.y),
            x = c.x, y = c.y, z = c.z }
    end
    -- no counter found (yet): no prompt in this store
    return nil
end

-- Logs the nearest store when it changes, to check the store positions.
local near_said = ""
local function say_nearest(ped: string)
    local x, y = position(ped)
    if x == nil or y == nil then
        return
    end
    local s, d = nearest_store(x, y, 80)
    local ok1, i1 = pcall(vise.native.call, "INTERIOR::GET_INTERIOR_FROM_ENTITY", "h->i32", ped)
    local ok2, i2 = pcall(vise.native.call, "INTERIOR::GET_ROOM_KEY_FROM_ENTITY", "h->u32", ped)
    local said = (if s then s.name else "") .. "|" .. tostring(i1) .. "|" .. tostring(i2)
    if said ~= near_said then
        near_said = said
        if s then
            log(string.format("near %s (%.0f m from its middle; player at %.1f, %.1f); interior %s %s, room %s %s",
                s.name, d, x, y, tostring(ok1), tostring(i1), tostring(ok2), tostring(i2)))
        end
    end
end

local function keep_prompt(ped: string)
    say_nearest(ped)
    local on_foot = call("PED::IS_PED_ON_FOOT", "h->b", ped) == true
    local here = if on_foot and menu == nil and queued == nil and not ListMenu.is_open() then find_place(ped) else nil
    if here == nil then
        if menu == nil and queued == nil then
            drop_prompt()
        end
        return
    end
    if place ~= nil and place.id == here.id and prompt_id ~= nil and Prompt.exists(prompt_id) then
        return
    end
    drop_prompt()
    local id, why = Prompt.at(here.x, here.y, here.z, if here.where == "store" then STORE_PROMPT else WARDROBE_PROMPT)
    if id == nil then
        log("no prompt: " .. tostring(why))
        return
    end
    prompt_id, place = id, here
    log(string.format("prompt %s at %s (%s)", if here.where == "store" then STORE_PROMPT else WARDROBE_PROMPT, here.id, tostring(here.tier)))
end

-- Hold to take gloves off / put them back on ---------------------------------------
-- The same hold button as Sleep In Car: drawn from shapes (sharp at 4K), the
-- button of the device used last, and a #FC94AF ring that fills as you hold.

local Draw = UI.draw
local Look = UI.look
local C = Look.colors
local INK = { 28, 28, 33, 1 } -- the dark edge of the game's buttons
local WHITE = { 249, 249, 249, 1 }
local PROMPT_SCALE = 1.3 -- size next to the game's button hints
local PAD_ANY = { "A", "B", "X", "Y", "LB", "RB", "DPAD_UP", "DPAD_DOWN", "DPAD_LEFT", "DPAD_RIGHT", "LS", "RS", "START" }

local device = "keyboard" -- "keyboard" | "xbox" | "playstation", from the input used last
local function pad_kind(): string
    local ok, kind = pcall(vise.input.pad_type)
    if ok and (kind == "dualsense" or kind == "dualshock") then
        return "playstation"
    end
    return "xbox"
end

local hold = {
    label = "", -- the words; "" hides the prompt
    progress = 0, -- 0..1, the ring round the button
    armed = true, -- the button must be let go before a new hold counts
    held_for = 0, -- seconds the button has been down
    pad_was = false,
}
local said_pad = false
local GAME_DPAD_LEFT = vise.joaat("INPUT_GAME_MENU_LEFT")

local function outlined(text: string, x: number, y: number, size: number, color: any)
    local H = Look.hints
    local o = H.outline * PROMPT_SCALE
    local t = H.tracking * PROMPT_SCALE
    for _, d in ipairs({ { -o, -o }, { o, -o }, { -o, o }, { o, o } }) do
        Draw.text(text, x + d[1], y + d[2], { size = size, face = "heavy", color = C.outline, capline = true, tracking = t })
    end
    Draw.text(text, x, y, { size = size, face = "heavy", color = color, capline = true, tracking = t })
end

-- The button, b units square at (x, y): the key's letter, or the d-pad's left
-- arrow in the controller's round button.
local function draw_button(x: number, y: number, b: number)
    local ring = b / 15
    if device == "keyboard" then
        Draw.round_rect(x, y, b, b, b * 0.2, INK)
        Draw.round_rect(x + ring, y + ring, b - ring * 2, b - ring * 2, b * 0.16, WHITE)
        Draw.text(HOLD_KEY, x + b / 2, y + b * 0.16, { size = b * 0.66, face = "heavy", color = INK, align = "center" })
        return
    end
    Draw.shape("circle", x, y, b, b, INK)
    Draw.shape("circle", x + ring, y + ring, b - ring * 2, b - ring * 2, WHITE)
    -- a filled arrow pointing left, made of small round dots (turned shapes
    -- come out squashed on a wide screen, dots don't)
    local cx, cy = x + b / 2, y + b / 2
    local half = b * 0.2 -- half the arrow's height and width
    local d = b * 0.07
    local cols = 14
    for i = 0, cols do
        local t = i / cols -- 0 at the tip, 1 at the back
        local px = cx - half + 2 * half * t
        local h = half * t
        local rows = math.max(1, math.floor(h * 2 / (d * 0.6)))
        for j = 0, rows do
            local py = cy - h + 2 * h * j / rows
            Draw.shape("circle", px - d / 2, py - d / 2, d, d, INK)
        end
    end
end

-- A ring round the button that fills clockwise from the top as it is held:
-- a thin outline made of small round dots, close enough to read as one line.
local RING_DOTS = 120
local function draw_ring(cx: number, cy: number, r: number, fraction: number)
    local d = 3 * PROMPT_SCALE
    local lit = math.floor(fraction * RING_DOTS + 0.5)
    for i = 0, lit - 1 do
        local a = i / RING_DOTS * 2 * math.pi
        local px, py = cx + r * math.sin(a), cy - r * math.cos(a)
        Draw.shape("circle", px - d / 2, py - d / 2, d, d, RING_COLOR)
    end
end

-- "[button] GLOVES OFF" in the game's prompt look, bottom right, while held.
local function draw_hold()
    if hold.label == "" then
        return
    end
    local H = Look.hints
    local b = H.button * PROMPT_SCALE
    local cap = H.cap * PROMPT_SCALE
    local size = Draw.cap_size(cap, "heavy")
    local word = string.upper(hold.label)
    local word_w = Draw.measure(word, size, "heavy", H.tracking * PROMPT_SCALE)
    local right = Draw.width() - H.right
    local middle = H.button_top + H.button / 2
    local word_x = right - word_w
    local x = word_x - H.word_gap * PROMPT_SCALE * 1.4 - b
    local button_y = middle - b / 2
    draw_button(x, button_y, b)
    if hold.progress > 0 then
        draw_ring(x + b / 2, button_y + b / 2, b / 2 + 4 * PROMPT_SCALE, hold.progress)
    end
    outlined(word, word_x, middle - cap / 2, size, C.text)
end

UI.hud(function(_dt: number)
    draw_hold()
end)

-- The kit draws in units of a 1080-high screen; it needs the real size to be sharp at 4K.
local screen_check = 0
local function keep_screen_size(dt: number)
    screen_check -= dt
    if screen_check > 0 then
        return
    end
    screen_check = 2
    local bw, bh = buffer.create(8), buffer.create(8)
    local ok = pcall(vise.native.call, "GRAPHICS::GET_ACTUAL_SCREEN_RESOLUTION", "buf,buf->", bw, bh)
    if not ok then
        return
    end
    local w, h = buffer.readi32(bw, 0), buffer.readi32(bh, 0)
    if w >= 320 and h >= 200 and w <= 16384 and h <= 16384 then
        Draw.set_screen(w, h)
    end
end

-- Each tick: follow the device, fill the ring while held, and swap the gloves when full.
local function step_hold(dt: number, ped: string)
    keep_screen_size(dt)
    local key_down = vise.input.is_down(HOLD_KEY)
    local pad_down = vise.input.pad_is_down(HOLD_PAD)
    if not pad_down and not vise.input.pad_connected() then
        -- VISE doesn't see every controller (a DualSense through Steam Input, say);
        -- the game does: its own d-pad left, as the list menus read their buttons
        pad_down = call("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, GAME_DPAD_LEFT) == true
            and not vise.input.is_down("LEFT") -- the arrow key is the keyboard's d-pad
    end
    local pad_pressed = pad_down and not hold.pad_was -- our own edge: a tick can miss the pad's own
    hold.pad_was = pad_down
    if not said_pad and vise.input.pad_connected() then
        said_pad = true
        local okn, pname = pcall(vise.input.pad_name)
        local okb, backend = pcall(vise.input.pad_backend)
        log(string.format("controller: %s (%s, %s)", tostring(okn and pname), tostring(vise.input.pad_type()),
            tostring(okb and backend)))
    end
    if pad_pressed then
        wearing(ped) -- fresh look: earbuds in?
    end
    if earbuds_in then
        pad_down = false -- d-pad left opens the radio then (the keyboard still works)
    end
    if key_down then
        device = "keyboard"
    elseif pad_down then
        device = pad_kind()
    elseif vise.input.pad_connected() then
        for _, btn in ipairs(PAD_ANY) do
            if vise.input.pad_just_pressed(btn) then
                device = pad_kind()
                break
            end
        end
        if device ~= "keyboard" then
            device = pad_kind() -- follows a controller swap
        end
    end
    local held = key_down or pad_down

    -- what a full hold does: off when gloves are on, else the last pair back on
    local action: any = nil -- true: off; a Glove: put it on
    hold.label = ""
    local wheel_open = vise.input.is_down(WHEEL_KEY) or vise.input.pad_is_down(WHEEL_PAD)
    if wheel_open then
        hold.armed = false -- let go and press again once the wheel is shut
    end
    if lead ~= nil and menu == nil and queued == nil and not wheel_open and not ListMenu.is_open() and not UI.busy()
        and call("PED::IS_PED_ON_FOOT", "h->b", ped) == true then
        local who = lead :: string
        -- only the gloves that go with the outfit on now
        local sig = last_look[who]
        local mine = if sig ~= nil then looks[who][sig] else nil
        if worn[who] ~= nil then
            hold.label, action = "Gloves Off", true
        elseif mine ~= nil and mine ~= "-" and by_key[mine] ~= nil and owned[mine] and fits_lead(by_key[mine]) then
            hold.label, action = "Gloves On", by_key[mine]
        end
    end
    if not held then
        hold.label = "" -- shows only while the button is held
        hold.armed, hold.progress, hold.held_for = true, 0, 0
        return
    end
    hold.held_for += dt
    if hold.held_for < HOLD_DELAY then
        hold.label, hold.progress = "", 0
        return
    end
    if action == nil or not hold.armed then
        hold.progress = 0
        if action == nil then
            hold.label = ""
        end
        return
    end
    hold.progress = math.min(1, hold.progress + dt / HOLD_SECONDS)
    if hold.progress >= 1 then
        hold.armed, hold.progress, hold.label = false, 0, ""
        if action == true then
            wear(nil, true)
        else
            wear(action :: Glove, true)
        end
    end
end

-- Native wardrobe (v2) -----------------------------------------------------------------
-- With the VISE NativeUI fork, each owned pair becomes a real wardrobe item:
--   1. VISE::_ITEM_INFO_ADD(glove, template) gives the glove an item record
--      cloned from a watch (the game has no record for any glove), so the
--      wardrobe lists it with the accessories.
--   2. VISE::_ITEM_SET_ADD_SECTION(Accessories, "GLOV", Watches node, glove)
--      makes a Gloves section under Wardrobe > Accessories holding the first
--      glove; every other glove is added next to that one with
--      VISE::_ITEM_SET_ADD_LIKE(glove, first glove). On forks without the
--      section native, _ITEM_SET_ADD_LIKE(glove, template) lists each glove
--      next to the template watch (with the watches).
--   3. VISE::_WARDROBE_GRANT(glove, slot, 1) adds it to the lead's wardrobe in
--      the template's slot (0 added, 1 already there).
-- The template is a watch the lead owns, found with VISE::_WARDROBE_SLOT_OF
-- (non-zero slot = owned) over the watch list below, the lead's own watches
-- first. Owning it matters twice: its record is surely loaded, and its slot is
-- the one the wardrobe files watches under. With no owned watch the mod uses
-- the Takio Digital Sports Watch (8459F6C8, which a new Jason owns) and the
-- watches slot 01ADD2EE seen in game. The work runs once after the natives
-- are there, again after a save is loaded or the lead changes, and after each
-- purchase, a few gloves per tick.

local N_INFO_ADD = "0x5649534549494144" -- VISE::_ITEM_INFO_ADD    u64,u64->i32
local N_SLOT_OF = "0x5649534557534C54" -- VISE::_WARDROBE_SLOT_OF u64->u32
local N_GRANT = "0x5649534557475254" -- VISE::_WARDROBE_GRANT   u64,u64,u64->i32
local N_SET_SECTION = "0x5649534553414453" -- VISE::_ITEM_SET_ADD_SECTION u64,u64,u64,u64->i32 (parent, key, template node, item)
local N_SET_LIKE = "0x564953455341444C" -- VISE::_ITEM_SET_ADD_LIKE u64,u64->i32 (item, template)
local ACCESSORIES_KEY = 0x022D877B -- Wardrobe > Accessories
local GLOVES_KEY = 0x474C4F56 -- "GLOV": the new Gloves section
local WATCHES_NODE = 0xDBE270F9 -- the Watches section, copied for Gloves
local DEFAULT_TEMPLATE = 0x8459F6C8 -- Takio Digital Sports Watch (Jason)
local WATCHES_SLOT = 0x01ADD2EE -- the slot owned watches sit in
local TEST_GLOVES: { [string]: number } = { J = 0x20F4D4A8, L = 0xE981162F } -- Work Gloves 1 / Work Gloves 3
local PER_TICK = 4 -- gloves handled per tick
local SETTLE_SECONDS = 5 -- wait after a load before touching the wardrobe
local TEMPLATE_TRIES = 6 -- looks for an owned watch (SETTLE_SECONDS apart) before using the default

-- Watches (wardrobe category Watches), Jason's then Lucia's, from the
-- Kerosene wardrobe catalogue in the fork's vise-menu.
local WATCHES: { [string]: { number } } = {
    J = { 0x8459F6C8, 0x9232927D, 0xCBC90BF8, 0xFD0BEE7D, 0xAA794955, 0x9987A772, 0x55701E08, 0x47AF03C2,
        0x0E9A1195, 0xBD0D6D41, 0x5D752F4E, 0x55C9D860, 0xC24FBEB7, 0xE3F8C1FE, 0xD12F9C6C, 0xE7847A6B,
        0x79EEEBD3, 0x3ECF2F6C, 0xBD36EECF },
    L = { 0xCF773D5A, 0x79BB107B, 0xBDB599D7, 0x5E23594C, 0xAD94782D, 0x8BE8B4D6, 0xD939CF7F, 0xD7054BE6,
        0xE78A6C20, 0x9C5E55C1, 0x06CDA1E6, 0x4F490BF6 },
}

local function hex(n: number): string
    return string.format("0x%08X", n)
end

-- One native call; ok false when the native is missing or refused the call.
local function ncall(target: string, sig: string, ...: any): (boolean, any)
    local ok, r = pcall(vise.native.call, target, sig, ...)
    return ok, r
end

-- Whether the fork's wardrobe natives exist (asked with a read-only call).
local function probe_native_wardrobe(): boolean
    local ok = ncall(N_SLOT_OF, "u64->u32", hex(DEFAULT_TEMPLATE))
    return ok
end

type Setup = { lead: string, queue: { number }, template: number, slot: number, added: number,
    failed: number, first_error: string?, wait: number, tries: number, set_tries: number, done: boolean }
local setup: Setup? = nil
local set_native = "section" -- "section", then "like", then "none" as the fork turns out to lack them
local wardrobe_lead: string? = nil

local function find_template(who: string): (number, number)
    local other = if who == "J" then "L" else "J"
    for _, list in { WATCHES[who], WATCHES[other] } do
        for _, h in list do
            local ok, slot = ncall(N_SLOT_OF, "u64->u32", hex(h))
            if ok and type(slot) == "number" and slot ~= 0 then
                return h, slot
            end
        end
    end
    return DEFAULT_TEMPLATE, 0
end

local function start_setup(who: string)
    local items: { number } = {}
    local seen: { [string]: boolean } = {}
    for _, g in GLOVES do
        if owned[g.key :: string] and fits_lead(g) and not seen[g.item] then
            seen[g.item] = true
            table.insert(items, tonumber(g.item, 16) :: number)
        end
    end
    if TEST_FREE_GLOVE then
        local t = TEST_GLOVES[who]
        if not seen[string.format("%08X", t)] then
            table.insert(items, t)
        end
    end
    setup = { lead = who, queue = items, template = 0, slot = 0, added = 0, failed = 0, wait = SETTLE_SECONDS, tries = 0, set_tries = 0, done = false }
end

-- A glove already in the Gloves section, this game session. The section is
-- made with one glove; the others are added next to it with _ITEM_SET_ADD_LIKE.
local section_anchor: number? = nil
local SET_TRIES = 6 -- waits (SETTLE_SECONDS apart) for the game's item sets to load

-- Lists the glove in the wardrobe menu: "ok", "later" (the item sets are not
-- loaded yet: -1) or "stop" (a set native faulted: -2, the fork's item natives are off).
local function list_in_menu(s: Setup, item: number): string
    local function like(anchor: number): (boolean, number)
        local ok, r = ncall(N_SET_LIKE, "u64,u64->i32", hex(item), hex(anchor))
        if not ok then
            set_native = "none"
            log("no _ITEM_SET_ADD_LIKE in this VISE (" .. tostring(r) .. "); the wardrobe may not list the gloves")
            return false, 0
        end
        return true, if type(r) == "number" then r else 0
    end
    local function section(): (boolean, number)
        local ok, r = ncall(N_SET_SECTION, "u64,u64,u64,u64->i32", hex(ACCESSORIES_KEY), hex(GLOVES_KEY),
            hex(WATCHES_NODE), hex(item))
        if not ok then
            set_native = "like"
            log("no _ITEM_SET_ADD_SECTION in this VISE (" .. tostring(r) .. "); gloves go next to the watches")
            return false, 0
        end
        return true, if type(r) == "number" then r else 0
    end
    if set_native == "section" then
        local anchor = section_anchor
        if anchor ~= nil and anchor ~= item then
            local ok, r = like(anchor)
            if ok and r ~= 0 then
                return if r == -2 then "stop" elseif r == -1 then "later" else "ok"
            end
            -- 0: no node holds the anchor any more (the sets were reloaded) or the
            -- glove is listed already; making the section tells which
        end
        if set_native == "section" then
            local ok, r = section()
            if ok then
                if r == -2 then
                    return "stop"
                elseif r == -1 then
                    return "later"
                elseif r >= 1 then
                    section_anchor = item
                    vise.storage.set("section_anchor", item)
                    return "ok"
                elseif section_anchor == nil then
                    -- the section is there but this script doesn't know a glove in
                    -- it (a hot reload): try the gloves it may hold
                    local tries: { number } = {}
                    local stored = vise.storage.get("section_anchor")
                    if type(stored) == "number" then
                        table.insert(tries, stored)
                    end
                    for _, g in GLOVES do
                        if owned[g.key :: string] then
                            table.insert(tries, tonumber(g.item, 16) :: number)
                        end
                    end
                    for _, c in tries do
                        if c ~= item then
                            local okl, rl = like(c)
                            if not okl then
                                break
                            elseif rl >= 1 then
                                section_anchor = c
                                return "ok"
                            end
                        end
                    end
                end
                return "ok" -- already listed
            end
        end
    end
    if set_native == "like" then
        local ok, r = like(s.template)
        if ok and (r == -1 or r == -2) then
            return if r == -2 then "stop" else "later"
        end
    end
    return "ok"
end

-- The name the wardrobe shows for a glove item ("Work Gloves 1"): the kind and
-- number of the first pair with that item, without the colour letter.
local item_names: { [string]: string } = {}
for _, g in GLOVES do
    if item_names[g.item] == nil then
        item_names[g.item] = KIND_NAMES[g.kind] .. " " .. (string.match(g.num, "%d+") or g.num)
    end
end

-- VISE::_ITEM_SET_NAME(item, words): gives a mod item the name the wardrobe
-- shows. Newer forks only; asked for by name (its hash is not fixed yet), once:
-- the first failed call turns it off for the session.
-- TODO: switch to the native's hash and check its signature once the fork has
-- it (assumed here: item hash as u64, the words as str, returns i32 >= 0 when set).
local N_SET_NAME = "VISE::_ITEM_SET_NAME"
local set_name_state = "unknown" -- "unknown", "yes", "no"

local function name_item(item: number)
    if set_name_state == "no" then
        return
    end
    local words = item_names[string.format("%08X", item)]
    if words == nil then
        return
    end
    local ok, r = ncall(N_SET_NAME, "u64,str->i32", hex(item), words)
    if not ok then
        set_name_state = "no"
        log("no _ITEM_SET_NAME in this VISE (" .. tostring(r) .. "); gloves show without their names")
    elseif set_name_state == "unknown" then
        set_name_state = "yes"
        log(string.format("_ITEM_SET_NAME(%08X, %q) -> %s", item, words, tostring(r)))
    end
end

-- Puts one glove in the wardrobe: "ok", "later" (try again in a while) or
-- "stop" (the fork turned its item natives off).
local function put_in_wardrobe(s: Setup, item: number): string
    local function fail(what: string)
        s.failed += 1
        if s.first_error == nil then
            s.first_error = string.format("%08X %s", item, what)
        end
    end
    local ok, r = ncall(N_INFO_ADD, "u64,u64->i32", hex(item), hex(s.template))
    if not ok or r ~= 1 then
        fail("info add -> " .. tostring(r))
        return "ok"
    end
    name_item(item)
    if s.set_tries <= SET_TRIES then
        local listed = list_in_menu(s, item)
        if listed == "stop" then
            return "stop"
        elseif listed == "later" then
            s.set_tries += 1
            if s.set_tries <= SET_TRIES then
                return "later"
            end
            log("the game's item sets never loaded; gloves go in the wardrobe without a menu entry")
        end
    end
    local okg, rg = ncall(N_GRANT, "u64,u64,u64->i32", hex(item), hex(s.slot), 1)
    if not okg or type(rg) ~= "number" then
        fail("grant failed: " .. tostring(rg))
        return "ok"
    end
    if rg == 0 or rg == 1 then
        s.added += 1
        return "ok"
    end
    fail("grant -> " .. tostring(rg))
    return if rg == -6 then "stop" else "ok" -- -6: the grant faulted
end
-- Runs every tick in native mode; cheap unless there is work.
local function step_wardrobe(dt: number)
    local who = lead
    if who == nil then
        return -- not a lead for now (a cutscene, a ped swap): keep what was done
    end
    if who ~= wardrobe_lead then
        wardrobe_lead = who
        wardrobe_dirty = true
    end
    if wardrobe_dirty then
        wardrobe_dirty = false
        local was = setup
        start_setup(who :: string)
        if was ~= nil and was.lead == who and was.template ~= 0 and setup ~= nil then
            -- a purchase while set up: no need to wait or look for the watch again
            local s = setup :: Setup
            s.template, s.slot, s.wait = was.template, was.slot, 0
        end
    end
    local s = setup
    if s == nil or s.done then
        return
    end
    if s.wait > 0 then
        s.wait -= dt
        return
    end
    if s.template == 0 then
        local t, slot = find_template(s.lead)
        if slot == 0 and s.tries < TEMPLATE_TRIES then
            s.tries += 1
            s.wait = SETTLE_SECONDS -- the wardrobe may still be loading
            return
        end
        s.template, s.slot = t, if slot ~= 0 then slot else WATCHES_SLOT
        log(string.format("wardrobe template %08X slot %08X%s; %d gloves to add", s.template, s.slot,
            if slot == 0 then " (no owned watch found: defaults)" else "", #s.queue))
    end
    for _ = 1, PER_TICK do
        local item = table.remove(s.queue)
        if item == nil then
            break
        end
        local r = put_in_wardrobe(s, item)
        if r == "later" then
            table.insert(s.queue, item)
            s.wait = SETTLE_SECONDS
            return
        elseif r == "stop" then
            native_mode = "off"
            log("the fork turned its item natives off; back to the mod's own menu (see vise.log above)")
            break
        end
    end
    if #s.queue == 0 then
        log(string.format("wardrobe: %d gloves in (%s), %d failed%s", s.added,
            if set_native == "section" then "Gloves section" elseif set_native == "like" then "with the watches" else "no list",
            s.failed, if s.first_error then "; first: " .. (s.first_error :: string) else ""))
        s.done = true
        if s.added == 0 and s.failed > 0 then
            native_mode = "off" -- nothing went in: the gloves menu and keys are better than nothing
            log("no glove went in the wardrobe; back to the mod's own menu and keys (v1)")
        end
    end
end

-- Wearing gloves picked in the game's wardrobe (v2) ----------------------------------
-- A glove's wardrobe item is cloned from a watch, so when the player picks it
-- the game dresses the lead with the watch's model (or nothing), not gloves.
-- A few times a second the mod reads the pieces the lead has on (the same
-- outfit-collection natives v1 dresses with) and looks at the glove piece:
--   - a glove piece that just appeared or changed, and that the mod did not put
--     on itself (the wardrobe's version): the real pair of that item goes on,
--     the v1 way (the pair's model outfit is loaded, the look rebuilt with it);
--   - the glove piece gone (taken off in the wardrobe, or an outfit without
--     gloves): the mod forgets the pair; the game's wardrobe decides.
-- When the game dresses the lead with its glove item again (leaving the
-- wardrobe, after a cutscene) the piece changes again and the pair goes back on.
-- Pairs put on in a row too often back off for a while, like v1.

local V2_POLL_SECONDS = 0.4 -- how often the lead's pieces are read (only while gloves may be on)
local V2_BURST = 3 -- dressings within V2_BURST_SECONDS ...
local V2_BURST_SECONDS = 20
local V2_REST_SECONDS = 20 -- ... then this long without dressing

type V2Wear = { poll: number, last: string?, after_job: boolean, times: { number }, rest: number, clock: number,
    known: boolean }
local v2: V2Wear = { poll = 0, last = nil, after_job = false, times = {}, rest = 0, clock = 0, known = false }

-- The glove piece the lead has on ("0X" .. 16 hex digits), nil for none, false
-- when it can't be read.
local function glove_piece_on(ped: string): string | boolean | nil
    local c = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    if type(c) ~= "number" then
        return false
    end
    local ok = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, c)
    local list = if ok == true then pieces_of(c) else {}
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", c)
    if ok ~= true or #list == 0 then
        return false
    end
    for _, piece in list do
        if is_glove(piece) then
            return piece
        end
    end
    return nil
end

-- The pair to put on for a glove item (8 hex digits): the one worn if it is
-- that item, else an owned pair of it that fits, else any pair of it that fits.
local function pair_for_item(item: string, who: string): Glove?
    local cur = worn[who]
    if cur ~= nil and by_key[cur] ~= nil and by_key[cur].item == item then
        return by_key[cur]
    end
    local any: Glove? = nil
    for _, g in GLOVES do
        if g.item == item and fits_lead(g) then
            if owned[g.key :: string] then
                return g
            end
            any = any or g
        end
    end
    return any
end

local function step_v2_wear(dt: number, ped: string)
    v2.clock += dt
    if job_ended then
        -- a dressing by the mod finished: what is on next is the mod's own
        job_ended = false
        v2.after_job = true
        v2.poll = 0
    end
    if v2.rest > 0 then
        v2.rest -= dt
        return
    end
    v2.poll -= dt
    if v2.poll > 0 then
        return
    end
    v2.poll = V2_POLL_SECONDS
    local who = lead :: string
    if next(owned) == nil and worn[who] == nil and not TEST_FREE_GLOVE then
        return -- no gloves in this save: nothing to read
    end
    local piece = glove_piece_on(ped)
    if piece == false then
        return
    end
    local now = piece :: string?
    if v2.after_job then
        -- the mod just dressed the lead: this is the real pair, nothing to do
        v2.after_job = false
        v2.last, v2.known = now, true
        if now ~= nil then
            local key = glove_key_of(now)
            if by_key[key] ~= nil and worn[who] ~= key then
                worn[who] = key
                save()
            end
        end
        return
    end
    if not v2.known then
        -- the first look this session (or after a load): take it as it is
        v2.last, v2.known = now, true
        local key = if now ~= nil then glove_key_of(now) else nil
        if now ~= nil and by_key[key :: string] == nil then
            v2.last = nil -- the wardrobe's version of a pair: dress it below
        else
            return
        end
    end
    if now == v2.last then
        return
    end
    if now == nil then
        -- taken off in the wardrobe, or an outfit without gloves
        v2.last = nil
        if worn[who] ~= nil then
            log("gloves off (wardrobe)")
            worn[who] = nil
            save()
        end
        return
    end
    -- a new glove piece the mod didn't put on: the real pair of that item goes on
    local g = pair_for_item(string.sub(now :: string, -8), who)
    if g == nil then
        v2.last = now -- no pair of this item for this lead: leave it
        return
    end
    if call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false) == true then
        return -- not in a vehicle (as v1); v2.last unchanged, so it goes on after
    end
    local t = v2.times
    while #t > 0 and v2.clock - t[1] > V2_BURST_SECONDS do
        table.remove(t, 1)
    end
    if #t >= V2_BURST then
        table.clear(t)
        v2.rest = V2_REST_SECONDS
        log(string.format("%s keep coming off (on now: %s); waiting %ds", tostring(g.name), now :: string, V2_REST_SECONDS))
        return
    end
    table.insert(t, v2.clock)
    v2.last = now
    if worn[who] ~= g.key then
        log(string.format("wardrobe picked %s (%s): putting the pair on", tostring(g.name), now :: string))
    end
    worn[who] = g.key
    save()
    start_job(g)
end

-- Main ---------------------------------------------------------------------------------

if not vise.native.available() then
    log("natives are not available here (offline host); nothing to do")
    return
end

vise.on_unload(function(reason: string)
    if reason == "shutdown" then
        return
    end
    pcall(Prompt.remove_all)
    pcall(ListMenu.close)
    if job ~= nil then
        pcall(release, job)
    end
end)

log(string.format("loaded; %d gloves, %d known stores, %d pinned spots", #GLOVES, #STORES, #spots))

local check_in = 0
local last_tick_error: string? = nil

vise.on_tick(function(dt: number)
    UI.tick(dt)
    local cmd = bridge:poll()
    if cmd ~= nil then
        log("menu: " .. tostring(cmd.item_id))
    end

    local ok, err = pcall(function()
        local ped = player()
        if ped == nil then
            return
        end
        if read_save() then
            misses = 0
            check_in = 0
            setup = nil -- a save was loaded: its wardrobe gets the gloves again
            wardrobe_dirty = true
            v2.known, v2.last, v2.rest = false, nil, 0
        end
        lead = who(ped)
        if native_mode == "unknown" then
            if NATIVE_WARDROBE and probe_native_wardrobe() then
                native_mode = "native"
                log("VISE NativeUI wardrobe natives found: owned gloves go in Wardrobe > Accessories; no keys")
            else
                native_mode = "stock"
                log(if NATIVE_WARDROBE
                    then "stock VISE (no NativeUI wardrobe natives): gloves stay in the mod's own menu and keys (v1)"
                    else "native wardrobe turned off in the settings: v1 menu and keys")
            end
        end
        local native = native_mode == "native"
        if native then
            step_wardrobe(dt)
        end
        do_pending(ped)
        if not native then
            step_hold(dt, ped)
        end

        -- the list menu
        local event, row = ListMenu.update()
        local m = menu
        if m ~= nil then
            if event == "picked" and row ~= nil then
                menu = nil
                pick(m, row)
            elseif event == "back" then
                menu = nil
                if m.level == "pairs" then
                    m.level, m.page = "kinds", 1
                    later(m)
                end
            elseif not ListMenu.is_open() and event == nil then
                menu = nil
            end
        end
        local q = queued
        if q ~= nil then
            q.wait -= 1
            if q.wait <= 0 then
                queued = nil
                open_menu(q.m, q.highlight)
            end
        end

        -- try-on: the highlighted pair goes on the lead while browsing a store
        local browsing = menu
        if browsing ~= nil and browsing.where == "store" and browsing.level == "pairs" and ListMenu.is_open() then
            local count = #browsing.rows
            for _, b in { MENU_UP, MENU_DOWN } do
                local down = button_down(b)
                if down and not held[b] and count > 0 then
                    hovered = if b == MENU_UP then (hovered - 2) % count + 1 else hovered % count + 1
                    try_wait = TRY_ON_DELAY
                end
                held[b] = down
            end
            local what = browsing.rows[hovered]
            local want_on: Glove? = if type(what) == "table" then what :: Glove else nil
            local current = if lead ~= nil then worn[lead :: string] else nil
            if want_on ~= nil and (want_on :: Glove).key == current then
                want_on = nil -- the pair you have on: nothing to try
            end
            if want_on ~= trying then
                try_wait -= dt
                if try_wait <= 0 then
                    trying = want_on
                    start_job(if want_on ~= nil then want_on else (if current then by_key[current] else nil))
                end
            end
        elseif trying ~= nil and queued == nil then
            -- left the pairs without buying: back to your own gloves
            trying = nil
            local current = if lead ~= nil then worn[lead :: string] else nil
            start_job(if current then by_key[current] else nil)
        end

        if lead == nil then
            drop_prompt()
            if menu ~= nil then
                pcall(ListMenu.close)
                menu = nil
            end
            return
        end

        local setup_pressed = vise.input.just_pressed(SETUP_KEY)
            or (vise.input.pad_is_down(SETUP_HOLD) and vise.input.pad_just_pressed(SETUP_PRESS))
        if setup_pressed and not native and menu == nil and not ListMenu.is_open() and job == nil then
            open_menu({ where = "setup", level = "kinds", kinds = {}, page = 1, rows = {} })
        end

        keep_prompt(ped)
        if prompt_id ~= nil and place ~= nil and menu == nil and queued == nil and Prompt.pressed(prompt_id) then
            open_place(place.where, place.tier)
        end

        -- dressing, and keeping the gloves on
        if job ~= nil then
            step_job(dt, ped)
            return
        end
        if trying ~= nil then
            return -- a pair on show: leave the lead as they are
        end
        if native and not V2_KEEP_ON then
            -- v2: the game's wardrobe picks the gloves; the mod puts the real pair on
            step_v2_wear(dt, ped)
            return
        end
        check_in -= dt
        if check_in > 0 then
            return
        end
        check_in = CHECK_SECONDS
        local want = worn[lead :: string]
        if want ~= nil and (by_key[want] == nil or not fits_lead(by_key[want])) then
            -- a pair cut for the other body (bought before the mod knew): take it off
            log(tostring(by_key[want] and by_key[want].name) .. " is cut for the other body; taken off")
            wear(nil)
            return
        end
        if call("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", ped, false, false, false) == true then
            return
        end
        local now, sig = wearing(ped)
        if now == false or sig == nil then
            return
        end
        -- the outfit changed (the game's wardrobe): its own gloves, if it has some
        local who = lead :: string
        if sig ~= last_look[who] then
            log(string.format("outfit %s -> %s (gloves on: %s; kept for it: %s)", tostring(last_look[who]), sig,
                tostring(now), tostring(looks[who][sig])))
            last_look[who] = sig
            -- the gloves of the outfit put on, or none: those of the last outfit are forgotten
            local kept = looks[who][sig]
            local new = if kept ~= nil and kept ~= "-" and by_key[kept] ~= nil and fits_lead(by_key[kept]) then kept else nil
            if new ~= want then
                worn[who] = new
                want = new
                misses = 0
                save()
                log("outfit changed: gloves " .. tostring(new and by_key[new].name or "off"))
            end
            if new == nil and now ~= nil and owned[now :: string] then
                start_job(nil) -- the gloves came along from the last outfit: off
                return
            end
        end
        if want == nil or now == want then
            misses = 0
        elseif misses < 2 then
            -- not on (the game re-dressed the lead): put them back
            misses += 1
            start_job(by_key[want])
        elseif misses == 2 then
            -- twice and they did not stay on: the game is dressing the lead
            -- itself (the wardrobe, a cutscene) or the pair doesn't take.
            -- Wait a while, then try again, so they come back after the wardrobe.
            misses += 1
            rest = RETRY_SECONDS
            log(string.format("%s did not stay on (on now: %s); trying again later", tostring(by_key[want].name), tostring(now)))
        else
            rest -= CHECK_SECONDS
            if rest <= 0 then
                misses = 0
            end
        end
    end)
    if not ok then
        local text = tostring(err)
        if text ~= last_tick_error then -- the same error every tick is logged once
            last_tick_error = text
            log("tick: " .. text)
        end
        if job ~= nil then
            pcall(release, job)
            job = nil
            job_ended = true
        end
    end
end)
