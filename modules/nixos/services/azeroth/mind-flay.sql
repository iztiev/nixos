-- TBC's Mind Flay (948064 to 948070) gets nothing from spell power: its coefficient sits on an effect
-- that the TBC version of the spell doesn't have. TBC's own is 57% over the three ticks. The entry of
-- rank 1 counts for all ranks. Vanilla and WotLK deal the damage with another spell, 58381.
DELETE FROM `spell_bonus_data` WHERE `entry` = 948064;
INSERT INTO `spell_bonus_data` (`entry`, `direct_bonus`, `dot_bonus`, `ap_bonus`, `ap_dot_bonus`, `comments`) VALUES
(948064, 0, 0.19, 0, 0, 'Priest - Mind Flay (TBC)');
