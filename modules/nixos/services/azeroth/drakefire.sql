-- A lost Drakefire Amulet is replaced by Haleh (Alliance) and Rokaro (Horde), once their quest is done,
-- but the database asks each for the other faction's quest: 6502 is the Alliance's, 6602 the Horde's.
UPDATE `conditions` SET `ConditionValue1` = 6502, `Comment` = 'Haleh - Restore Drakefire Amulet - Require quest Drakefire Amulet (6502) rewarded'
WHERE `SourceTypeOrReferenceId` = 15 AND `SourceGroup` = 5482 AND `ConditionTypeOrReference` = 8;
UPDATE `conditions` SET `ConditionValue1` = 6602, `Comment` = 'Rokaro - Restore Drakefire Amulet - Require quest Blood of the Black Dragon Champion (6602) rewarded'
WHERE `SourceTypeOrReferenceId` = 15 AND `SourceGroup` = 5481 AND `ConditionTypeOrReference` = 8;
