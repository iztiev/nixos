-- Windfury Weapon goes by mod.cpp's script instead of the core's
DELETE FROM `spell_script_names` WHERE `spell_id` = 33757 AND `ScriptName` IN ('spell_sha_windfury_weapon', 'spell_dd_windfury_weapon');
INSERT INTO `spell_script_names` (`spell_id`, `ScriptName`) VALUES (33757, 'spell_dd_windfury_weapon');
