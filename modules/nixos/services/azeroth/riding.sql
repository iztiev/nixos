-- The first riding skill (+60%) and its mounts at level 20, for everyone; the prices stay. The file name
-- puts this after mod-individual-progression's files, which set 40.
UPDATE `trainer_spell` SET `ReqLevel` = 20 WHERE `SpellId` = 33388;
-- Not the epic ones (quality 4), the honor mounts: they run at +100%
UPDATE `item_template` SET `RequiredLevel` = 20
WHERE `class` = 15 AND `subclass` = 5 AND `RequiredSkill` = 762 AND `RequiredSkillRank` = 75
AND `Quality` = 3 AND `RequiredLevel` BETWEEN 21 AND 40;
-- The paladin's and the warlock's quests for a mount of their own
UPDATE `quest_template` SET `MinLevel` = 20 WHERE `ID` IN (1661, 4490, 9712) AND `MinLevel` = 40;
