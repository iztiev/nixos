-- The bag that mod.cpp gives at login (START_BAG). mod-individual-progression requires level 60 for
-- it, and a character below that can't have it equipped. The file name puts this after its files.
UPDATE `item_template` SET `RequiredLevel` = 0 WHERE `entry` = 23162;
