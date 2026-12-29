-- Heirlooms for the slots that have none in the game, a cloth set for a fire mage. Levels 1-80.
-- They reuse items that nobody can get (leftovers of the developers), because the client takes the icon,
-- look and slot of an item from its own files by number: a new number would need a client patch.
--
-- ScalingStatDistribution says which stats (these tables are in the client too, so its tooltips are right):
--   16  spell power, stamina, intellect, spirit      306  spell power, stamina, crit, resilience
--   332 spell power, stamina, intellect, mana per 5  223  stamina, intellect, crit       251  haste
-- ScalingStatValue says how much: 0x1 like shoulders, 0x2 a trinket, 0x8 a chest, 0x40000 a ring,
-- 0x10 a bow; the armor: 0x20 cloth shoulders, 0x100000 a cloth chest, 0x80000 a cloak; the damage: 0x2000 a bow.
-- Each one is a bit weaker than the best item for its slot from before the raids, at 60, 70 and 80.
-- The wand has the damage of a heirloom bow for the same reason: the column for wands gives more than those have.
DELETE FROM `item_template` WHERE `entry` IN (24563, 24571, 47386, 24572, 24566, 24561, 25800, 24565, 24568, 47345, 19983);
INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `armor`, `bonding`, `Material`, `sheath`) VALUES
(24563, 4, 1, 'Tattered Dreadmist Mask',     31263, 7, 134221824,  1, 60,  16, 0x100008, 3, 1, 7, 0),
(24571, 4, 0, 'Dreadmist Pendant',           23717, 7, 134221824,  2, 60, 223, 0x1,      0, 1, 5, 0),
(47386, 4, 1, 'Tattered Dreadmist Cloak',    35430, 7, 134221824, 16, 60, 223, 0x80001,  1, 1, 7, 0),
(24572, 4, 1, 'Tattered Dreadmist Bracers',  29795, 7, 134221824,  9, 60, 332, 0x40020,  2, 1, 7, 0),
(24566, 4, 1, 'Tattered Dreadmist Wraps',    29800, 7, 134221824, 10, 60, 306, 0x40020,  2, 1, 7, 0),
(24561, 4, 1, 'Tattered Dreadmist Belt',     29793, 7, 134221824,  6, 60, 306, 0x40020,  2, 1, 7, 0),
(25800, 4, 1, 'Tattered Dreadmist Leggings', 29797, 7, 134221824,  7, 60,  16, 0x100001, 3, 1, 7, 0),
(24565, 4, 1, 'Tattered Dreadmist Sandals',  29799, 7, 134221824,  8, 60, 251, 0x40020,  2, 1, 7, 0),
(24568, 4, 0, 'Dreadmist Band',              24022, 7, 134221824, 11, 60, 332, 0x40000,  0, 1, 5, 0),
(47345, 4, 0, 'Dreadmist Ember',             59249, 7, 134221824, 12, 60,  16, 0x2,      0, 1, 4, 0);

INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `dmg_min1`, `dmg_type1`, `delay`, `RangedModRange`, `bonding`, `Material`) VALUES
(19983, 2, 19, 'Dreadmist Wand', 32507, 7, 134221824, 26, 60, 332, 0x2010, 1, 2, 1800, 100, 1, 2);

DELETE FROM `item_template_locale` WHERE `ID` IN (24563, 24571, 47386, 24572, 24566, 24561, 25800, 24565, 24568, 47345, 19983);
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
(47345, 'ruRU', 'Уголек Багрового тумана', ''),
(19983, 'ruRU', 'Жезл Багрового тумана', '');

-- The second set, from level 61. The items above are held back by level 60: the same table gives the stats of all
-- levels. These only have to stay below the best items from before the raids at 70 and 80. The mask and the robe
-- could not be stronger, so theirs differ in looks only. The other ring, the trinkets, the wand and the staff stay.
--   241  spell power       303  spell power, stamina, intellect, resilience       336  the same as 16
DELETE FROM `item_template` WHERE `entry` IN (50953, 31933, 50950, 47333, 50951, 50246, 50954, 50245, 50952, 50247, 33193);
INSERT INTO `item_template`
(`entry`, `class`, `subclass`, `name`, `displayid`, `Quality`, `Flags`, `InventoryType`, `ItemLevel`, `RequiredLevel`, `ScalingStatDistribution`, `ScalingStatValue`, `armor`, `bonding`, `Material`) VALUES
(50953, 4, 1, 'Tattered Dark Coven Hood',         63842, 7, 134221824,  1, 60, 61,  16, 0x100008, 3, 1, 7),
(31933, 4, 0, 'Dark Coven Pendant',               39212, 7, 134221824,  2, 60, 61, 332, 0x40000,  0, 1, 3),
(50950, 4, 1, 'Tattered Dark Coven Shoulderpads', 63846, 7, 134221824,  3, 60, 61, 332, 0x28,     2, 1, 7),
(47333, 4, 1, 'Tattered Dark Coven Cloak',        59028, 7, 134221824, 16, 60, 61, 332, 0x80001,  1, 1, 7),
(50951, 4, 1, 'Tattered Dark Coven Robe',         63844, 7, 134221824, 20, 60, 61, 336, 0x100008, 3, 1, 7),
(50246, 4, 1, 'Tattered Dark Coven Bracers',      63840, 7, 134221824,  9, 60, 61, 306, 0x40020,  2, 1, 7),
(50954, 4, 1, 'Tattered Dark Coven Gloves',       63841, 7, 134221824, 10, 60, 61,  16, 0x28,     2, 1, 7),
(50245, 4, 1, 'Tattered Dark Coven Belt',         63839, 7, 134221824,  6, 60, 61,  16, 0x28,     2, 1, 7),
(50952, 4, 1, 'Tattered Dark Coven Leggings',     63984, 7, 134221824,  7, 60, 61, 241, 0x100008, 3, 1, 7),
(50247, 4, 1, 'Tattered Dark Coven Slippers',     63845, 7, 134221824,  8, 60, 61, 303, 0x28,     2, 1, 7),
(33193, 4, 0, 'Dark Coven Band',                  35431, 7, 134221824, 11, 60, 61, 306, 0x40000,  0, 1, 1);

DELETE FROM `item_template_locale` WHERE `ID` IN (50953, 31933, 50950, 47333, 50951, 50246, 50954, 50245, 50952, 50247, 33193);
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
(33193, 'ruRU', 'Кольцо мрачного шабаша', '');
