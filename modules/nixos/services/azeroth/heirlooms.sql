-- Heirlooms take every enchant. Many ask for an item of level 35 or 60; the server compares that with the
-- item's required level, or with its item level if it requires none. Heirlooms have 1 in both. Their
-- stats don't depend on either: they follow the wearer's level.
UPDATE `item_template` SET `ItemLevel` = 60, `RequiredLevel` = 0
WHERE `Quality` = 7 AND `class` IN (2, 4) AND `ScalingStatDistribution` > 0 AND `ItemLevel` = 1;
