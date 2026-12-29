-- Two cloth sets for a caster, about as strong as the green items of the same level: Dreadmist for levels 1-60,
-- Dark Coven for 61-80. They save collecting greens; they are not meant to be better than them. Greens were compared
-- by slot and level (random suffixes counted by their chance), up to 60 those of the old world, 61-70 of Outland,
-- 71-80 of Northrend.
-- Most of the items are leftovers of the developers that nobody can get, because the client takes the icon,
-- look and slot of an item from its own files by number: a new number would need a client patch.
--
-- ScalingStatDistribution says which stats (these tables are in the client too, so its tooltips are right):
--   6    intellect, stamina, mana per 5               5, 223  intellect, stamina, crit
--   16   spell power, spirit, intellect, stamina      104  crit      251  haste      241, 271  spell power
-- ScalingStatValue says how much. The strength, from strong to weak: 0x1, 0x40000, 0x4, 0x10.
-- The armor: 0x20 is the stronger one, 0x80000 the weaker. The damage: 0x800 a staff, 0x2000 and 0x400 a wand.
--
-- The first set has little spell power, as greens before level 61 do. The tables go on to 80 for every item, nothing
-- in them stops at 60, but from 61 on this set is far behind the greens and the second one.
-- Below the level of the first greens the stats are a few points, not zero: the tables have no start.
-- Neck and trinkets have no white items to stand for, so they are not worn before there are greens: 25 and 47.
-- The rings have no required level: many enchants compare it with the 35 or 60 they ask for (see heirlooms.sql).
DELETE FROM `item_template` WHERE `entry` IN (24563, 24571, 47386, 24572, 24566, 24561, 25800, 24565, 24568, 47162, 47345, 19983);
INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `armor`, `bonding`, `Material`) VALUES
(24563, 4, 1, 'Tattered Dreadmist Mask',     31263, 7, 134221824,  1, 60,  0,   6, 0x40020, 2, 1, 7),
(24571, 4, 0, 'Dreadmist Pendant',           23717, 7, 134221824,  2, 60, 25, 223, 0x4,     0, 1, 5),
(47386, 4, 1, 'Tattered Dreadmist Cloak',    35430, 7, 134221824, 16, 60,  0, 223, 0x80004, 1, 1, 7),
(24572, 4, 1, 'Tattered Dreadmist Bracers',  29795, 7, 134221824,  9, 60,  0, 223, 0x80004, 1, 1, 7),
(24566, 4, 1, 'Tattered Dreadmist Wraps',    29800, 7, 134221824, 10, 60,  0,   6, 0x80004, 1, 1, 7),
(24561, 4, 1, 'Tattered Dreadmist Belt',     29793, 7, 134221824,  6, 60,  0,   6, 0x80004, 1, 1, 7),
(25800, 4, 1, 'Tattered Dreadmist Leggings', 29797, 7, 134221824,  7, 60,  0,   6, 0x40020, 2, 1, 7),
(24565, 4, 1, 'Tattered Dreadmist Sandals',  29799, 7, 134221824,  8, 60,  0,   6, 0x80004, 1, 1, 7),
(24568, 4, 0, 'Dreadmist Band',              24022, 7, 134221824, 11, 60,  0,   5, 0x10,    0, 1, 5),
(47162, 4, 0, 'Dreadmist Loop',              35313, 7, 134221824, 11, 60,  0,   6, 0x10,    0, 1, 3),
(47345, 4, 0, 'Dreadmist Ember',             59249, 7, 134221824, 12, 60, 47, 251, 0x10,    0, 1, 4);

INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `dmg_min1`, `dmg_type1`, `delay`, `RangedModRange`, `bonding`, `Material`) VALUES
(19983, 2, 19, 'Dreadmist Wand', 32507, 7, 134221824, 26, 60, 271, 0x2010, 1, 2, 1800, 100, 1, 2);

-- The game's own heirlooms that complete the first set: the shoulders, the robe, the staff and the caster trinket.
-- ItemLevel 60 here too: heirlooms.sql runs after this file on a new database and skips those that have it.
UPDATE `item_template` SET `ScalingStatDistribution` =   6, `ScalingStatValue` = 0x80004, `ItemLevel` = 60, `RequiredLevel` =  0 WHERE `entry` = 42985;
UPDATE `item_template` SET `ScalingStatDistribution` =   6, `ScalingStatValue` = 0x40020, `ItemLevel` = 60, `RequiredLevel` =  0 WHERE `entry` = 48691;
UPDATE `item_template` SET `ScalingStatDistribution` =   6, `ScalingStatValue` = 0x40800, `ItemLevel` = 60, `RequiredLevel` =  0 WHERE `entry` = 42947;
UPDATE `item_template` SET `ScalingStatDistribution` = 271, `ScalingStatValue` = 0x10,    `ItemLevel` = 60, `RequiredLevel` = 47 WHERE `entry` = 42992;

DELETE FROM `item_template_locale` WHERE `ID` IN (24563, 24571, 47386, 24572, 24566, 24561, 25800, 24565, 24568, 47162, 47345, 19983);
INSERT INTO `item_template_locale` (`ID`, `locale`, `Name`, `Description`) VALUES
(24563, 'ruRU', 'Изорванная маска Багрового тумана', ''),
(24571, 'ruRU', 'Подвеска Багрового тумана', ''),
(47386, 'ruRU', 'Изорванный плащ Багрового тумана', ''),
(24572, 'ruRU', 'Изорванные наручи Багрового тумана', ''),
(24566, 'ruRU', 'Изорванные повязки Багрового тумана', ''),
(24561, 'ruRU', 'Изорванный пояс Багрового тумана', ''),
(25800, 'ruRU', 'Изорванные поножи Багрового тумана', ''),
(24565, 'ruRU', 'Изорванные сандалии Багрового тумана', ''),
(24568, 'ruRU', 'Кольцо Багрового тумана', ''),
(47162, 'ruRU', 'Перстень Багрового тумана', ''),
(47345, 'ruRU', 'Уголек Багрового тумана', ''),
(19983, 'ruRU', 'Жезл Багрового тумана', '');

-- The second set, from level 61, complete: nothing of the first one is needed with it.
-- Greens grow in steps at 61 and 71, these tables at 58 and 68, so it is a bit behind them at 64-67, a bit ahead
-- at 68-70 and behind again at 80. The staff stays behind the green ones from quests in Northrend.
DELETE FROM `item_template` WHERE `entry` IN (50953, 31933, 50950, 47333, 50951, 50246, 50954, 50245, 50952, 50247, 33193, 29178, 47371, 47358, 47359, 42505);
INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `armor`, `bonding`, `Material`) VALUES
(50953, 4, 1, 'Tattered Dark Coven Hood',         63842, 7, 134221824,  1, 60, 61,  16, 0x80001, 1, 1, 7),
(31933, 4, 0, 'Dark Coven Pendant',               39212, 7, 134221824,  2, 60, 61,  16, 0x4,     0, 1, 3),
(50950, 4, 1, 'Tattered Dark Coven Shoulderpads', 63846, 7, 134221824,  3, 60, 61,  16, 0xC0000, 1, 1, 7),
(47333, 4, 1, 'Tattered Dark Coven Cloak',        59028, 7, 134221824, 16, 60, 61,  16, 0x80010, 1, 1, 7),
(50951, 4, 1, 'Tattered Dark Coven Robe',         63844, 7, 134221824, 20, 60, 61,  16, 0x21,    2, 1, 7),
(50246, 4, 1, 'Tattered Dark Coven Bracers',      63840, 7, 134221824,  9, 60, 61, 223, 0xC0000, 1, 1, 7),
(50954, 4, 1, 'Tattered Dark Coven Gloves',       63841, 7, 134221824, 10, 60, 61,   6, 0xC0000, 1, 1, 7),
(50245, 4, 1, 'Tattered Dark Coven Belt',         63839, 7, 134221824,  6, 60, 61,   6, 0xC0000, 1, 1, 7),
(50952, 4, 1, 'Tattered Dark Coven Leggings',     63984, 7, 134221824,  7, 60, 61,   6, 0x21,    2, 1, 7),
(50247, 4, 1, 'Tattered Dark Coven Slippers',     63845, 7, 134221824,  8, 60, 61,   6, 0xC0000, 1, 1, 7),
(33193, 4, 0, 'Dark Coven Band',                  35431, 7, 134221824, 11, 60, 61,  16, 0x4,     0, 1, 1),
(29178, 4, 0, 'Dark Coven Signet',                35423, 7, 134221824, 11, 60, 61, 104, 0x4,     0, 1, 3),
(47371, 4, 0, 'Dark Coven Soul Shard',            59320, 7, 134221824, 12, 60, 61,  16, 0x10,    0, 1, 4),
(47358, 4, 0, 'Dark Coven Bloodstone',            59322, 7, 134221824, 12, 60, 61, 241, 0x10,    0, 1, 4);

INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `dmg_min1`, `dmg_type1`, `delay`, `RangedModRange`, `bonding`, `Material`, `sheath`) VALUES
(47359, 2, 10, 'Dark Coven Staff', 58927, 7, 134221824, 17, 60, 61,  16, 0x801, 1, 0, 2900,   0, 1, 2, 2),
(42505, 2, 19, 'Dark Coven Wand',  46606, 7, 134221824, 26, 60, 61, 271, 0x410, 1, 5, 1800, 100, 1, 2, 0);

DELETE FROM `item_template_locale` WHERE `ID` IN (50953, 31933, 50950, 47333, 50951, 50246, 50954, 50245, 50952, 50247, 33193, 29178, 47371, 47358, 47359, 42505);
INSERT INTO `item_template_locale` (`ID`, `locale`, `Name`, `Description`) VALUES
(50953, 'ruRU', 'Изорванный капюшон мрачного шабаша', ''),
(31933, 'ruRU', 'Подвеска мрачного шабаша', ''),
(50950, 'ruRU', 'Изорванные наплечники мрачного шабаша', ''),
(47333, 'ruRU', 'Изорванный плащ мрачного шабаша', ''),
(50951, 'ruRU', 'Изорванное одеяние мрачного шабаша', ''),
(50246, 'ruRU', 'Изорванные наручи мрачного шабаша', ''),
(50954, 'ruRU', 'Изорванные перчатки мрачного шабаша', ''),
(50245, 'ruRU', 'Изорванный пояс мрачного шабаша', ''),
(50952, 'ruRU', 'Изорванные поножи мрачного шабаша', ''),
(50247, 'ruRU', 'Изорванные туфли мрачного шабаша', ''),
(33193, 'ruRU', 'Кольцо мрачного шабаша', ''),
(29178, 'ruRU', 'Перстень мрачного шабаша', ''),
(47371, 'ruRU', 'Осколок души мрачного шабаша', ''),
(47358, 'ruRU', 'Кровавый камень мрачного шабаша', ''),
(47359, 'ruRU', 'Посох мрачного шабаша', ''),
(42505, 'ruRU', 'Жезл мрачного шабаша', '');
