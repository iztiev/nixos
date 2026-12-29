-- Heirloom sets for the other classes, made like the two cloth sets in heirloom-set.sql: about as strong as the green
-- items of the same level, one family of items for levels 1-60 and one for 61-80. Read the notes there first.
-- Priest, warlock and mage wear the cloth sets. The caster neck, cloak, rings, trinkets, staves and wands of those
-- sets serve every caster, so there are none here.
-- All numbers are leftovers of the developers that nobody can get; icon, look, slot and kind of an item come from the
-- client's own files by number. None of the game's own heirlooms is changed.
--
-- ScalingStatDistribution says which stats:
--   10, 224, 351, 8, 331, 222   agility, attack power, stamina with crit, hit, armor penetration or a little intellect
--   1, 7, 221, 333              strength, stamina, crit (221 with haste)
--   5, 6, 223                   intellect, stamina, crit or mana per 5
--   9, 332, 334                 spell power, intellect, stamina, mana per 5 or spirit
--   104  crit
-- ScalingStatValue says how much. The strength of the stats, from strong to weak: 0x1, 0x40000, 0x4, 0x10.
-- The armor, chest and small pieces: leather 0x40, 0x100000, 0x20; mail 0x80, 0x200000, 0x40; plate 0x100, 0x400000,
-- 0x80; cloak 0x80000. The damage: 0x800, and 0x200 for two-handed weapons from level 61.
-- Shamans, hunters, warriors and paladins can wear the mail and plate from level 1: the server allows it for heirlooms.

-- ---- Levels 1-60. Nothing has a required level: many enchants compare it with the 35 or 60 they ask for.
DELETE FROM `item_template` WHERE `entry` IN (
  20270, 20273, 20274, 20269, 20271, 20267, 20272, 20268, 41323, 41277, 41312, 41627, 41289, 41619, 41300, 41623, 41015, 41040, 40996, 41062,
  41003, 41053, 41029, 41057, 20773, 20774, 20775, 20776, 20777, 20778, 20779, 20780, 20138, 20140, 20136, 20135, 20137, 20142, 20139, 20141,
  32165, 32167, 32163, 16404, 32164, 16407, 32166, 16030, 20275, 20276, 7497, 24535, 47124, 7550, 18439, 5008, 16999, 47135, 23208, 32177,
  24377, 32173, 20370, 19490, 32174, 20784, 32192, 47120, 34415);
INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `armor`, `bonding`, `Material`) VALUES
-- Leather with agility: rogue, feral druid. Look: Shadowcraft
(20270, 4, 2, 'Weathered Shadowcraft Cap',                   28180, 7, 134221824,  1, 60,  0, 351, 0x40040,  2, 1, 8),
(20273, 4, 2, 'Weathered Shadowcraft Spaulders',             28179, 7, 134221824,  3, 60,  0, 224, 0x44,     1, 1, 8),
(20274, 4, 2, 'Weathered Shadowcraft Tunic',                 28160, 7, 134221824,  5, 60,  0, 351, 0x40040,  2, 1, 8),
(20269, 4, 2, 'Weathered Shadowcraft Bracers',               24190, 7, 134221824,  9, 60,  0,  10, 0x30,     1, 1, 8),
(20271, 4, 2, 'Weathered Shadowcraft Gloves',                28166, 7, 134221824, 10, 60,  0, 224, 0x100004, 1, 1, 8),
(20267, 4, 2, 'Weathered Shadowcraft Belt',                  28177, 7, 134221824,  6, 60,  0,  10, 0x100004, 1, 1, 8),
(20272, 4, 2, 'Weathered Shadowcraft Pants',                 28161, 7, 134221824,  7, 60,  0, 224, 0x40040,  2, 1, 8),
(20268, 4, 2, 'Weathered Shadowcraft Boots',                 28162, 7, 134221824,  8, 60,  0, 351, 0x100004, 1, 1, 8),
-- Leather with intellect: balance and restoration druid. Look: a purple Sunwell leather set
(41323, 4, 2, 'Weathered Grovewarden''s Helm',               48602, 7, 134221824,  1, 60,  0, 223, 0x40040,  2, 1, 8),
(41277, 4, 2, 'Weathered Grovewarden''s Spaulders',          48591, 7, 134221824,  3, 60,  0,   6, 0x44,     1, 1, 8),
(41312, 4, 2, 'Weathered Grovewarden''s Tunic',              49968, 7, 134221824,  5, 60,  0,   6, 0x40040,  2, 1, 8),
(41627, 4, 2, 'Weathered Grovewarden''s Bracers',            48681, 7, 134221824,  9, 60,  0,   6, 0x30,     1, 1, 8),
(41289, 4, 2, 'Weathered Grovewarden''s Gloves',             49966, 7, 134221824, 10, 60,  0,   5, 0x100004, 1, 1, 8),
(41619, 4, 2, 'Weathered Grovewarden''s Belt',               48676, 7, 134221824,  6, 60,  0,   5, 0x100004, 1, 1, 8),
(41300, 4, 2, 'Weathered Grovewarden''s Legguards',          48603, 7, 134221824,  7, 60,  0,   6, 0x40040,  2, 1, 8),
(41623, 4, 2, 'Weathered Grovewarden''s Boots',              48678, 7, 134221824,  8, 60,  0,   5, 0x100004, 1, 1, 8),
-- Mail with agility: hunter, enhancement shaman. Look: a Sunwell mail set
(41015, 4, 3, 'Weathered Trailblazer''s Coif',               48613, 7, 134221824,  1, 60,  0, 331, 0x40080,  2, 1, 5),
(41040, 4, 3, 'Weathered Trailblazer''s Spaulders',          48616, 7, 134221824,  3, 60,  0, 331, 0x84,     1, 1, 5),
(40996, 4, 3, 'Weathered Trailblazer''s Hauberk',            49969, 7, 134221824, 20, 60,  0,  10, 0x40080,  2, 1, 5),
(41062, 4, 3, 'Weathered Trailblazer''s Bracers',            48673, 7, 134221824,  9, 60,  0,  10, 0x50,     1, 1, 5),
(41003, 4, 3, 'Weathered Trailblazer''s Gauntlets',          48611, 7, 134221824, 10, 60,  0, 331, 0x44,     1, 1, 5),
(41053, 4, 3, 'Weathered Trailblazer''s Girdle',             48674, 7, 134221824,  6, 60,  0,  10, 0x44,     1, 1, 5),
(41029, 4, 3, 'Weathered Trailblazer''s Leggings',           48615, 7, 134221824,  7, 60,  0,  10, 0x40080,  2, 1, 5),
(41057, 4, 3, 'Weathered Trailblazer''s Boots',              48675, 7, 134221824,  8, 60,  0, 331, 0x84,     1, 1, 5),
-- Mail with intellect: elemental and restoration shaman. Look: The Elements
(20773, 4, 3, 'Weathered Coif of Elements',                  45174, 7, 134221824,  1, 60,  0, 223, 0x40080,  2, 1, 5),
(20774, 4, 3, 'Weathered Pauldrons of Elements',             30925, 7, 134221824,  3, 60,  0,   6, 0x84,     1, 1, 5),
(20775, 4, 3, 'Weathered Vest of Elements',                  31416, 7, 134221824,  5, 60,  0,   6, 0x40080,  2, 1, 5),
(20776, 4, 3, 'Weathered Bindings of Elements',              31411, 7, 134221824,  9, 60,  0,   6, 0x50,     1, 1, 5),
(20777, 4, 3, 'Weathered Gauntlets of Elements',             31414, 7, 134221824, 10, 60,  0,   5, 0x44,     1, 1, 5),
(20778, 4, 3, 'Weathered Cord of Elements',                  31413, 7, 134221824,  6, 60,  0,   5, 0x44,     1, 1, 5),
(20779, 4, 3, 'Weathered Kilt of Elements',                  31415, 7, 134221824,  7, 60,  0,   6, 0x40080,  2, 1, 5),
(20780, 4, 3, 'Weathered Boots of Elements',                 31412, 7, 134221824,  8, 60,  0,   5, 0x84,     1, 1, 5),
-- Plate with strength: warrior, death knight, retribution and protection paladin. Look: a dark plate set the developers used for tests
(20138, 4, 4, 'Weathered Iron Guard''s Helm',                29865, 7, 134221824,  1, 60,  0, 333, 0x40100,  2, 1, 6),
(20140, 4, 4, 'Weathered Iron Guard''s Pauldrons',           29867, 7, 134221824,  3, 60,  0,   7, 0x104,    1, 1, 6),
(20136, 4, 4, 'Weathered Iron Guard''s Breastplate',         29858, 7, 134221824,  5, 60,  0, 221, 0x40100,  2, 1, 6),
(20135, 4, 4, 'Weathered Iron Guard''s Bracers',             29859, 7, 134221824,  9, 60,  0,   7, 0x90,     1, 1, 6),
(20137, 4, 4, 'Weathered Iron Guard''s Gauntlets',           29860, 7, 134221824, 10, 60,  0, 333, 0x400004, 1, 1, 6),
(20142, 4, 4, 'Weathered Iron Guard''s Girdle',              29864, 7, 134221824,  6, 60,  0,   1, 0x400004, 1, 1, 6),
(20139, 4, 4, 'Weathered Iron Guard''s Legplates',           25226, 7, 134221824,  7, 60,  0, 221, 0x40100,  2, 1, 6),
(20141, 4, 4, 'Weathered Iron Guard''s Sabatons',            29863, 7, 134221824,  8, 60,  0,   7, 0x400004, 1, 1, 6),
-- Plate with intellect: holy paladin. Look: the blue and gold plate of the Alliance officers
(32165, 4, 4, 'Weathered Dawnkeeper''s Helm',                41184, 7, 134221824,  1, 60,  0,   6, 0x40100,  2, 1, 6),
(32167, 4, 4, 'Weathered Dawnkeeper''s Pauldrons',           41186, 7, 134221824,  3, 60,  0,   6, 0x104,    1, 1, 6),
(32163, 4, 4, 'Weathered Dawnkeeper''s Breastplate',         41183, 7, 134221824,  5, 60,  0,   6, 0x40100,  2, 1, 6),
(16404, 4, 4, 'Weathered Dawnkeeper''s Bracers',             27223, 7, 134221824,  9, 60,  0,   6, 0x90,     1, 1, 6),
(32164, 4, 4, 'Weathered Dawnkeeper''s Gauntlets',           26753, 7, 134221824, 10, 60,  0,   5, 0x400004, 1, 1, 6),
(16407, 4, 4, 'Weathered Dawnkeeper''s Girdle',              27226, 7, 134221824,  6, 60,  0,   6, 0x400004, 1, 1, 6),
(32166, 4, 4, 'Weathered Dawnkeeper''s Legplates',           41185, 7, 134221824,  7, 60,  0,   6, 0x40100,  2, 1, 6),
(16030, 4, 4, 'Weathered Dawnkeeper''s Sabatons',            26752, 7, 134221824,  8, 60,  0, 223, 0x400004, 1, 1, 6),
-- Neck, cloak, rings and trinket with agility
(20275, 4, 0, 'Falcon Pendant',                              23716, 7, 134221824,  2, 60,  0, 351, 0x10,     0, 1, 5),
(20276, 4, 1, 'Falcon Cloak',                                23553, 7, 134221824, 16, 60,  0, 224, 0x80010,  1, 1, 7),
(7497, 4, 0, 'Falcon Band',                                  9850, 7, 134221824, 11, 60,  0,   8, 0x10,     0, 1, -1),
(24535, 4, 0, 'Falcon Signet',                               26537, 7, 134221824, 11, 60,  0, 351, 0x10,     0, 1, 5),
(47124, 4, 0, 'Falcon Eye',                                  24784, 7, 134221824, 12, 60,  0, 222, 0x10,     0, 1, 4),
-- Neck, cloak, rings and trinket with strength
(7550, 4, 0, 'Bear Pendant',                                 9854, 7, 134221824,  2, 60,  0, 333, 0x10,     0, 1, 3),
(18439, 4, 1, 'Bear Cloak',                                  27088, 7, 134221824, 16, 60,  0,   7, 0x80010,  1, 1, 7),
(5008, 4, 0, 'Bear Band',                                    9843, 7, 134221824, 11, 60,  0,   7, 0x10,     0, 1, -1),
(16999, 4, 0, 'Bear Signet',                                 28830, 7, 134221824, 11, 60,  0, 221, 0x10,     0, 1, -1),
(47135, 4, 0, 'Bear Paw',                                     6337, 7, 134221824, 12, 60,  0,   1, 0x10,     0, 1, 4),
-- Second trinket for both
(23208, 4, 0, 'Mark of the Hunt',                            35621, 7, 134221824, 12, 60,  0, 104, 0x10,     0, 1, -1);

INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `dmg_min1`, `dmg_type1`, `delay`, `ammo_type`, `RangedModRange`, `bonding`, `Material`, `sheath`) VALUES
(32177, 2,  7, 'Falcon Blade',        42087, 7, 134221824, 13, 60,  0, 351, 0x810,   1, 0, 2600, 0,   0, 1, 1, 3),
(24377, 2, 15, 'Falcon Dagger',       23248, 7, 134221824, 13, 60,  0, 222, 0x810,   1, 0, 1800, 0,   0, 1, 1, 3),
(32173, 2,  4, 'Falcon Hammer',       42080, 7, 134221824, 13, 60,  0,   8, 0x810,   1, 0, 2600, 0,   0, 1, 1, 3),
(20370, 2, 10, 'Falcon Staff',        20256, 7, 134221824, 17, 60,  0, 351, 0x40800, 1, 0, 3000, 0,   0, 1, 2, 2),
(19490, 2,  2, 'Falcon Longbow',      30926, 7, 134221824, 15, 60,  0, 222, 0x810,   1, 0, 2800, 2, 100, 1, 2, 0),
(32174, 2,  0, 'Bear Hatchet',        42082, 7, 134221824, 13, 60,  0, 333, 0x810,   1, 0, 2600, 0,   0, 1, 1, 3),
(20784, 2,  1, 'Bear Greataxe',       23904, 7, 134221824, 17, 60,  0, 333, 0x40800, 1, 0, 3600, 0,   0, 1, 1, 1),
(47120, 2,  4, 'Owl Hammer',          34109, 7, 134221824, 21, 60,  0, 223, 0x810,   1, 0, 2400, 0,   0, 1, 2, 3);

-- Shields: the tables have no armor for them. The plate chest column gives a bit under half of a green shield.
INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `armor`, `block`, `bonding`, `Material`, `sheath`) VALUES
(32192, 4, 6, 'Bear Bulwark',     40976, 7, 134221824, 14, 60,  0,   1, 0x800010, 1, 10, 1, 1, 4),
(34415, 4, 6, 'Owl Shield',       25134, 7, 134221824, 14, 60,  0,   6, 0x800010, 1, 10, 1, 1, 4);

DELETE FROM `item_template_locale` WHERE `ID` IN (
  20270, 20273, 20274, 20269, 20271, 20267, 20272, 20268, 41323, 41277, 41312, 41627, 41289, 41619, 41300, 41623, 41015, 41040, 40996, 41062,
  41003, 41053, 41029, 41057, 20773, 20774, 20775, 20776, 20777, 20778, 20779, 20780, 20138, 20140, 20136, 20135, 20137, 20142, 20139, 20141,
  32165, 32167, 32163, 16404, 32164, 16407, 32166, 16030, 20275, 20276, 7497, 24535, 47124, 7550, 18439, 5008, 16999, 47135, 23208, 32177,
  24377, 32173, 20370, 19490, 32174, 20784, 32192, 47120, 34415);
INSERT INTO `item_template_locale` (`ID`, `locale`, `Name`, `Description`) VALUES
(20270, 'ruRU', 'Потертая шапка незаметности', ''),
(20273, 'ruRU', 'Потертый наплеч незаметности', ''),
(20274, 'ruRU', 'Потертый мундир незаметности', ''),
(20269, 'ruRU', 'Потертые наручи незаметности', ''),
(20271, 'ruRU', 'Потертые перчатки незаметности', ''),
(20267, 'ruRU', 'Потертый пояс незаметности', ''),
(20272, 'ruRU', 'Потертые штаны незаметности', ''),
(20268, 'ruRU', 'Потертые сапоги незаметности', ''),
(41323, 'ruRU', 'Потертый шлем хранителя рощи', ''),
(41277, 'ruRU', 'Потертый наплеч хранителя рощи', ''),
(41312, 'ruRU', 'Потертый мундир хранителя рощи', ''),
(41627, 'ruRU', 'Потертые наручи хранителя рощи', ''),
(41289, 'ruRU', 'Потертые перчатки хранителя рощи', ''),
(41619, 'ruRU', 'Потертый пояс хранителя рощи', ''),
(41300, 'ruRU', 'Потертые набедренники хранителя рощи', ''),
(41623, 'ruRU', 'Потертые сапоги хранителя рощи', ''),
(41015, 'ruRU', 'Потертый капюшон следопыта', ''),
(41040, 'ruRU', 'Потертый наплеч следопыта', ''),
(40996, 'ruRU', 'Потертый хауберк следопыта', ''),
(41062, 'ruRU', 'Потертые наручи следопыта', ''),
(41003, 'ruRU', 'Потертые рукавицы следопыта', ''),
(41053, 'ruRU', 'Потертый ремень следопыта', ''),
(41029, 'ruRU', 'Потертые поножи следопыта', ''),
(41057, 'ruRU', 'Потертые сапоги следопыта', ''),
(20773, 'ruRU', 'Потертый капюшон Стихий', ''),
(20774, 'ruRU', 'Потертое наплечье Стихий', ''),
(20775, 'ruRU', 'Потертый жилет Стихий', ''),
(20776, 'ruRU', 'Потертые наручники Стихий', ''),
(20777, 'ruRU', 'Потертые рукавицы Стихий', ''),
(20778, 'ruRU', 'Потертый шнурованный ремень Стихий', ''),
(20779, 'ruRU', 'Потертый килт Стихий', ''),
(20780, 'ruRU', 'Потертые сапоги Стихий', ''),
(20138, 'ruRU', 'Потертый шлем железной стражи', ''),
(20140, 'ruRU', 'Потертое наплечье железной стражи', ''),
(20136, 'ruRU', 'Потертая кираса железной стражи', ''),
(20135, 'ruRU', 'Потертые наручи железной стражи', ''),
(20137, 'ruRU', 'Потертые рукавицы железной стражи', ''),
(20142, 'ruRU', 'Потертый ремень железной стражи', ''),
(20139, 'ruRU', 'Потертые ножные латы железной стражи', ''),
(20141, 'ruRU', 'Потертые сабатоны железной стражи', ''),
(32165, 'ruRU', 'Потертый шлем хранителя зари', ''),
(32167, 'ruRU', 'Потертое наплечье хранителя зари', ''),
(32163, 'ruRU', 'Потертая кираса хранителя зари', ''),
(16404, 'ruRU', 'Потертые наручи хранителя зари', ''),
(32164, 'ruRU', 'Потертые рукавицы хранителя зари', ''),
(16407, 'ruRU', 'Потертый ремень хранителя зари', ''),
(32166, 'ruRU', 'Потертые ножные латы хранителя зари', ''),
(16030, 'ruRU', 'Потертые сабатоны хранителя зари', ''),
(20275, 'ruRU', 'Подвеска сокола', ''),
(20276, 'ruRU', 'Плащ сокола', ''),
(7497, 'ruRU', 'Кольцо сокола', ''),
(24535, 'ruRU', 'Перстень сокола', ''),
(47124, 'ruRU', 'Око сокола', ''),
(7550, 'ruRU', 'Подвеска медведя', ''),
(18439, 'ruRU', 'Плащ медведя', ''),
(5008, 'ruRU', 'Кольцо медведя', ''),
(16999, 'ruRU', 'Перстень медведя', ''),
(47135, 'ruRU', 'Лапа медведя', ''),
(23208, 'ruRU', 'Знак охоты', ''),
(32177, 'ruRU', 'Клинок сокола', ''),
(24377, 'ruRU', 'Кинжал сокола', ''),
(32173, 'ruRU', 'Молот сокола', ''),
(20370, 'ruRU', 'Посох сокола', ''),
(19490, 'ruRU', 'Длинный лук сокола', ''),
(32174, 'ruRU', 'Топор медведя', ''),
(20784, 'ruRU', 'Секира медведя', ''),
(32192, 'ruRU', 'Щит медведя', ''),
(47120, 'ruRU', 'Молот совы', ''),
(34415, 'ruRU', 'Щит совы', '');

-- ---- Levels 61-80, complete: nothing of the first family is needed with it.
DELETE FROM `item_template` WHERE `entry` IN (
  50933, 50934, 50931, 50103, 50930, 50102, 50932, 50104, 50882, 50880, 50884, 50111, 50883, 50110, 50881, 50112, 50898, 50896, 50895, 50119,
  50899, 50120, 50897, 50121, 51749, 51751, 51747, 54592, 51748, 38061, 51750, 39884, 50957, 50955, 50959, 50084, 50958, 50085, 50956, 50083,
  50907, 50909, 50905, 50322, 50906, 50321, 50908, 50323, 31931, 47370, 47346, 50550, 44712, 44389, 50590, 47410, 50486, 44865, 50013, 50544,
  50493, 50580, 50520, 50510, 50526, 47376, 50601, 50557, 42567);
INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `armor`, `bonding`, `Material`) VALUES
-- Leather with agility: rogue, feral druid. Look: Shadowblade
(50933, 4, 2, 'Weathered Shadowblade Helmet',                63690, 7, 134221824,  1, 60, 61, 351, 0x100001, 2, 1, 8),
(50934, 4, 2, 'Weathered Shadowblade Pauldrons',             63689, 7, 134221824,  3, 60, 61, 224, 0x140000, 1, 1, 8),
(50931, 4, 2, 'Weathered Shadowblade Breastplate',           63692, 7, 134221824,  5, 60, 61, 351, 0x41,     2, 1, 8),
(50103, 4, 2, 'Weathered Shadowblade Bracers',               63581, 7, 134221824,  9, 60, 61,  10, 0x24,     1, 1, 8),
(50930, 4, 2, 'Weathered Shadowblade Gauntlets',             63693, 7, 134221824, 10, 60, 61, 224, 0x140000, 1, 1, 8),
(50102, 4, 2, 'Weathered Shadowblade Belt',                  63688, 7, 134221824,  6, 60, 61,  10, 0x40020,  1, 1, 8),
(50932, 4, 2, 'Weathered Shadowblade Legplates',             63691, 7, 134221824,  7, 60, 61, 351, 0x41,     2, 1, 8),
(50104, 4, 2, 'Weathered Shadowblade Boots',                 63694, 7, 134221824,  8, 60, 61, 224, 0x140000, 1, 1, 8),
-- Leather with intellect: balance and restoration druid. Look: Lasherweave
(50882, 4, 2, 'Weathered Lasherweave Cover',                 63589, 7, 134221824,  1, 60, 61, 334, 0x100001, 2, 1, 8),
(50880, 4, 2, 'Weathered Lasherweave Mantle',                63596, 7, 134221824,  3, 60, 61, 334, 0x140000, 1, 1, 8),
(50884, 4, 2, 'Weathered Lasherweave Vestment',              63587, 7, 134221824,  5, 60, 61, 334, 0x41,     2, 1, 8),
(50111, 4, 2, 'Weathered Lasherweave Bracers',               63593, 7, 134221824,  9, 60, 61,   6, 0x24,     1, 1, 8),
(50883, 4, 2, 'Weathered Lasherweave Gloves',                63588, 7, 134221824, 10, 60, 61,   6, 0x140000, 1, 1, 8),
(50110, 4, 2, 'Weathered Lasherweave Belt',                  63592, 7, 134221824,  6, 60, 61,   6, 0x40020,  1, 1, 8),
(50881, 4, 2, 'Weathered Lasherweave Trousers',              63590, 7, 134221824,  7, 60, 61,   9, 0x41,     2, 1, 8),
(50112, 4, 2, 'Weathered Lasherweave Boots',                 63595, 7, 134221824,  8, 60, 61,   6, 0x140000, 1, 1, 8),
-- Mail with agility: hunter, enhancement shaman. Look: Ahn'Kahar Blood Hunter
(50898, 4, 3, 'Weathered Blood Hunter''s Headpiece',         63599, 7, 134221824,  1, 60, 61,  10, 0x81,     2, 1, 5),
(50896, 4, 3, 'Weathered Blood Hunter''s Spaulders',         63603, 7, 134221824,  3, 60, 61, 331, 0x240000, 1, 1, 5),
(50895, 4, 3, 'Weathered Blood Hunter''s Tunic',             63602, 7, 134221824,  5, 60, 61, 331, 0x81,     2, 1, 5),
(50119, 4, 3, 'Weathered Blood Hunter''s Bracers',           63604, 7, 134221824,  9, 60, 61, 331, 0x44,     1, 1, 5),
(50899, 4, 3, 'Weathered Blood Hunter''s Handguards',        63597, 7, 134221824, 10, 60, 61, 331, 0x240000, 1, 1, 5),
(50120, 4, 3, 'Weathered Blood Hunter''s Belt',              63605, 7, 134221824,  6, 60, 61, 331, 0x240000, 1, 1, 5),
(50897, 4, 3, 'Weathered Blood Hunter''s Legguards',         63600, 7, 134221824,  7, 60, 61,   8, 0x81,     2, 1, 5),
(50121, 4, 3, 'Weathered Blood Hunter''s Boots',             63606, 7, 134221824,  8, 60, 61,   8, 0x240000, 1, 1, 5),
-- Mail with intellect: elemental and restoration shaman. Look: Frost Witch
(51749, 4, 3, 'Weathered Frost Witch''s Headpiece',          65227, 7, 134221824,  1, 60, 61, 332, 0x81,     2, 1, 5),
(51751, 4, 3, 'Weathered Frost Witch''s Spaulders',          65233, 7, 134221824,  3, 60, 61,   9, 0x240000, 1, 1, 5),
(51747, 4, 3, 'Weathered Frost Witch''s Tunic',              65228, 7, 134221824,  5, 60, 61, 332, 0x81,     2, 1, 5),
(54592, 4, 3, 'Weathered Frost Witch''s Bracers',            65224, 7, 134221824,  9, 60, 61,   6, 0x44,     1, 1, 5),
(51748, 4, 3, 'Weathered Frost Witch''s Handguards',         65230, 7, 134221824, 10, 60, 61,   6, 0x240000, 1, 1, 5),
(38061, 4, 3, 'Weathered Frost Witch''s Belt',               56451, 7, 134221824,  6, 60, 61,   6, 0x240000, 1, 1, 5),
(51750, 4, 3, 'Weathered Frost Witch''s Legguards',          65232, 7, 134221824,  7, 60, 61,   6, 0x81,     2, 1, 5),
(39884, 4, 3, 'Weathered Frost Witch''s Boots',              51148, 7, 134221824,  8, 60, 61,   6, 0x240000, 1, 1, 5),
-- Plate with strength: warrior, death knight, retribution and protection paladin. Look: Ymirjar Lord
(50957, 4, 4, 'Weathered Ymirjar Lord''s Greathelm',         63830, 7, 134221824,  1, 60, 61,   1, 0x400001, 2, 1, 4),
(50955, 4, 4, 'Weathered Ymirjar Lord''s Pauldrons',         63566, 7, 134221824,  3, 60, 61,   7, 0x440000, 1, 1, 6),
(50959, 4, 4, 'Weathered Ymirjar Lord''s Breastplate',       63559, 7, 134221824,  5, 60, 61, 221, 0x101,    2, 1, 1),
(50084, 4, 4, 'Weathered Ymirjar Lord''s Bracers',           63561, 7, 134221824,  9, 60, 61, 333, 0x84,     1, 1, 6),
(50958, 4, 4, 'Weathered Ymirjar Lord''s Handguards',        63562, 7, 134221824, 10, 60, 61, 221, 0x40080,  1, 1, 1),
(50085, 4, 4, 'Weathered Ymirjar Lord''s Girdle',            63563, 7, 134221824,  6, 60, 61,   1, 0x40080,  1, 1, 6),
(50956, 4, 4, 'Weathered Ymirjar Lord''s Legguards',         63565, 7, 134221824,  7, 60, 61, 333, 0x101,    2, 1, 6),
(50083, 4, 4, 'Weathered Ymirjar Lord''s Sabatons',          63560, 7, 134221824,  8, 60, 61, 221, 0x440000, 1, 1, 6),
-- Plate with intellect: holy paladin. Look: Lightsworn
(50907, 4, 4, 'Weathered Lightsworn Headpiece',              63931, 7, 134221824,  1, 60, 61, 332, 0x400001, 2, 1, 4),
(50909, 4, 4, 'Weathered Lightsworn Spaulders',              63933, 7, 134221824,  3, 60, 61,   9, 0x440000, 1, 1, 6),
(50905, 4, 4, 'Weathered Lightsworn Tunic',                  63929, 7, 134221824,  5, 60, 61, 332, 0x101,    2, 1, 1),
(50322, 4, 4, 'Weathered Lightsworn Bracers',                63927, 7, 134221824,  9, 60, 61,   6, 0x84,     1, 1, 6),
(50906, 4, 4, 'Weathered Lightsworn Gloves',                 63930, 7, 134221824, 10, 60, 61,   6, 0x40080,  1, 1, 1),
(50321, 4, 4, 'Weathered Lightsworn Belt',                   63928, 7, 134221824,  6, 60, 61, 223, 0x40080,  1, 1, 6),
(50908, 4, 4, 'Weathered Lightsworn Greaves',                64061, 7, 134221824,  7, 60, 61,   9, 0x101,    2, 1, 6),
(50323, 4, 4, 'Weathered Lightsworn Sabatons',               63934, 7, 134221824,  8, 60, 61,   6, 0x440000, 1, 1, 6),
-- Neck, cloak, rings and trinket with agility
(31931, 4, 0, 'Panther Pendant',                             31899, 7, 134221824,  2, 60, 61, 351, 0x4,      0, 1, 3),
(47370, 4, 1, 'Panther Cloak',                               58997, 7, 134221824, 16, 60, 61,   8, 0x80004,  1, 1, 7),
(47346, 4, 0, 'Panther Band',                                35313, 7, 134221824, 11, 60, 61, 224, 0x4,      0, 1, 3),
(50550, 4, 0, 'Panther Signet',                              31616, 7, 134221824, 11, 60, 61, 351, 0x4,      0, 1, 5),
(44712, 4, 0, 'Panther Figurine',                            39915, 7, 134221824, 12, 60, 61, 222, 0x4,      0, 1, -1),
-- Neck, cloak, rings and trinket with strength
(44389, 4, 0, 'Mammoth Pendant',                             51280, 7, 134221824,  2, 60, 61, 333, 0x4,      0, 1, 4),
(50590, 4, 1, 'Mammoth Cloak',                               59035, 7, 134221824, 16, 60, 61,   7, 0x80004,  1, 1, 7),
(47410, 4, 0, 'Mammoth Band',                                53042, 7, 134221824, 11, 60, 61,   7, 0x4,      0, 1, 5),
(50486, 4, 0, 'Mammoth Signet',                              44841, 7, 134221824, 11, 60, 61, 221, 0x4,      0, 1, 3),
(44865, 4, 0, 'Mammoth Horn',                                52575, 7, 134221824, 12, 60, 61,   1, 0x4,      0, 1, 8),
-- Second trinket for both
(50013, 4, 0, 'Stone of Wrath',                              59318, 7, 134221824, 12, 60, 61, 104, 0x10,     0, 1, 4);

INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `dmg_min1`, `dmg_type1`, `delay`, `ammo_type`, `RangedModRange`, `bonding`, `Material`, `sheath`) VALUES
(50544, 2,  7, 'Panther Blade',       59382, 7, 134221824, 13, 60, 61, 351, 0x810,   1, 0, 2600, 0,   0, 1, 1, 3),
(50493, 2, 15, 'Panther Dagger',      58881, 7, 134221824, 13, 60, 61, 351, 0x810,   1, 0, 1800, 0,   0, 1, 1, 3),
(50580, 2,  4, 'Panther Hammer',      58908, 7, 134221824, 13, 60, 61,   8, 0x810,   1, 0, 2600, 0,   0, 1, 1, 3),
(50520, 2, 10, 'Panther Staff',       58920, 7, 134221824, 17, 60, 61, 351, 0x201,   1, 0, 3000, 0,   0, 1, 2, 2),
(50510, 2,  2, 'Panther Longbow',     58878, 7, 134221824, 15, 60, 61, 222, 0x810,   1, 0, 2800, 2, 100, 1, 1, 0),
(50526, 2,  0, 'Mammoth Hatchet',     58877, 7, 134221824, 13, 60, 61, 333, 0x810,   1, 0, 2600, 0,   0, 1, 1, 3),
(47376, 2,  1, 'Mammoth Greataxe',    58876, 7, 134221824, 17, 60, 61, 333, 0x201,   1, 0, 3600, 0,   0, 1, 1, 1),
(50557, 2,  4, 'Raven Hammer',        58909, 7, 134221824, 21, 60, 61, 334, 0x810,   1, 0, 2400, 0,   0, 1, 1, 3);

-- Shields: a fixed armor and block here, right at 61-70, about half of a green shield at 80.
INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `armor`, `block`, `bonding`, `Material`, `sheath`) VALUES
(50601, 4, 6, 'Mammoth Bulwark',  57003, 7, 134221824, 14, 60, 61,   1, 0x4,      2900, 70, 1, 6, 4),
(42567, 4, 6, 'Raven Shield',     49153, 7, 134221824, 14, 60, 61,   6, 0x4,      2900, 70, 1, 1, 4);

DELETE FROM `item_template_locale` WHERE `ID` IN (
  50933, 50934, 50931, 50103, 50930, 50102, 50932, 50104, 50882, 50880, 50884, 50111, 50883, 50110, 50881, 50112, 50898, 50896, 50895, 50119,
  50899, 50120, 50897, 50121, 51749, 51751, 51747, 54592, 51748, 38061, 51750, 39884, 50957, 50955, 50959, 50084, 50958, 50085, 50956, 50083,
  50907, 50909, 50905, 50322, 50906, 50321, 50908, 50323, 31931, 47370, 47346, 50550, 44712, 44389, 50590, 47410, 50486, 44865, 50013, 50544,
  50493, 50580, 50520, 50510, 50526, 47376, 50601, 50557, 42567);
INSERT INTO `item_template_locale` (`ID`, `locale`, `Name`, `Description`) VALUES
(50933, 'ruRU', 'Потертый полный шлем теневого клинка', ''),
(50934, 'ruRU', 'Потертое наплечье теневого клинка', ''),
(50931, 'ruRU', 'Потертая кираса теневого клинка', ''),
(50103, 'ruRU', 'Потертые наручи теневого клинка', ''),
(50930, 'ruRU', 'Потертые рукавицы теневого клинка', ''),
(50102, 'ruRU', 'Потертый пояс теневого клинка', ''),
(50932, 'ruRU', 'Потертые ножные латы теневого клинка', ''),
(50104, 'ruRU', 'Потертые сапоги теневого клинка', ''),
(50882, 'ruRU', 'Потертый плеточный убор', ''),
(50880, 'ruRU', 'Потертое плеточное оплечье', ''),
(50884, 'ruRU', 'Потертые плеточные одежды', ''),
(50111, 'ruRU', 'Потертые плеточные наручи', ''),
(50883, 'ruRU', 'Потертые плеточные перчатки', ''),
(50110, 'ruRU', 'Потертый плеточный пояс', ''),
(50881, 'ruRU', 'Потертые плеточные брюки', ''),
(50112, 'ruRU', 'Потертые плеточные сапоги', ''),
(50898, 'ruRU', 'Потертый головной убор охотника за кровью', ''),
(50896, 'ruRU', 'Потертый наплеч охотника за кровью', ''),
(50895, 'ruRU', 'Потертый мундир охотника за кровью', ''),
(50119, 'ruRU', 'Потертые наручи охотника за кровью', ''),
(50899, 'ruRU', 'Потертые боевые рукавицы охотника за кровью', ''),
(50120, 'ruRU', 'Потертый пояс охотника за кровью', ''),
(50897, 'ruRU', 'Потертые набедренники охотника за кровью', ''),
(50121, 'ruRU', 'Потертые сапоги охотника за кровью', ''),
(51749, 'ruRU', 'Потертый головной убор ледяной ведьмы', ''),
(51751, 'ruRU', 'Потертый наплеч ледяной ведьмы', ''),
(51747, 'ruRU', 'Потертый мундир ледяной ведьмы', ''),
(54592, 'ruRU', 'Потертые наручи ледяной ведьмы', ''),
(51748, 'ruRU', 'Потертые боевые рукавицы ледяной ведьмы', ''),
(38061, 'ruRU', 'Потертый пояс ледяной ведьмы', ''),
(51750, 'ruRU', 'Потертые набедренники ледяной ведьмы', ''),
(39884, 'ruRU', 'Потертые сапоги ледяной ведьмы', ''),
(50957, 'ruRU', 'Потертый великий шлем имирьярского повелителя', ''),
(50955, 'ruRU', 'Потертое наплечье имирьярского повелителя', ''),
(50959, 'ruRU', 'Потертая кираса имирьярского повелителя', ''),
(50084, 'ruRU', 'Потертые наручи имирьярского повелителя', ''),
(50958, 'ruRU', 'Потертые боевые рукавицы имирьярского повелителя', ''),
(50085, 'ruRU', 'Потертый ремень имирьярского повелителя', ''),
(50956, 'ruRU', 'Потертые набедренники имирьярского повелителя', ''),
(50083, 'ruRU', 'Потертые сабатоны имирьярского повелителя', ''),
(50907, 'ruRU', 'Потертый головной убор клятвы Свету', ''),
(50909, 'ruRU', 'Потертый наплеч клятвы Свету', ''),
(50905, 'ruRU', 'Потертый мундир клятвы Свету', ''),
(50322, 'ruRU', 'Потертые наручи клятвы Свету', ''),
(50906, 'ruRU', 'Потертые перчатки клятвы Свету', ''),
(50321, 'ruRU', 'Потертый пояс клятвы Свету', ''),
(50908, 'ruRU', 'Потертые наголенники клятвы Свету', ''),
(50323, 'ruRU', 'Потертые сабатоны клятвы Свету', ''),
(31931, 'ruRU', 'Подвеска пантеры', ''),
(47370, 'ruRU', 'Плащ пантеры', ''),
(47346, 'ruRU', 'Кольцо пантеры', ''),
(50550, 'ruRU', 'Перстень пантеры', ''),
(44712, 'ruRU', 'Фигурка пантеры', ''),
(44389, 'ruRU', 'Подвеска мамонта', ''),
(50590, 'ruRU', 'Плащ мамонта', ''),
(47410, 'ruRU', 'Кольцо мамонта', ''),
(50486, 'ruRU', 'Перстень мамонта', ''),
(44865, 'ruRU', 'Рог мамонта', ''),
(50013, 'ruRU', 'Камень ярости', ''),
(50544, 'ruRU', 'Клинок пантеры', ''),
(50493, 'ruRU', 'Кинжал пантеры', ''),
(50580, 'ruRU', 'Молот пантеры', ''),
(50520, 'ruRU', 'Посох пантеры', ''),
(50510, 'ruRU', 'Длинный лук пантеры', ''),
(50526, 'ruRU', 'Топор мамонта', ''),
(47376, 'ruRU', 'Секира мамонта', ''),
(50601, 'ruRU', 'Щит мамонта', ''),
(50557, 'ruRU', 'Молот ворона', ''),
(42567, 'ruRU', 'Щит ворона', '');
