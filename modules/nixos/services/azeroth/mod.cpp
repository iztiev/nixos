#include "AllBattlegroundScript.h"
#include "AllGameObjectScript.h"
#include "AllSpellScript.h"
#include "AuctionHouseMgr.h"
#include "AuctionHouseScript.h"
#include "CharacterCache.h"
#include "DBCStores.h"
#include "DatabaseEnv.h"
#include "EraTalentBots.h" // these five are mod-era-talents'
#include "EraTalentContent.h"
#include "EraTalents.h"
#include "EraTalentsComms.h"
#include "EraTransition.h"
#include "Formulas.h"
#include "GameObject.h"
#include "GameTime.h"
#include "Group.h"
#include "Item.h"
#include "KillRewarder.h"
#include "LootMgr.h"
#include "Map.h"
#include "ObjectMgr.h"
#include "Pet.h"
#include "Player.h"
#include "QuestDef.h"
#include "ReputationMgr.h"
#include "SkillDiscovery.h"
#include "ScriptMgr.h"
#include "Spell.h"
#include "SpellAuraEffects.h"
#include "SpellHistory.h"
#include "SpellInfo.h"
#include "SpellMgr.h"
#include "SpellScript.h"
#include "ThreatManager.h"
#include "Util.h"
#include "World.h"
#include "WorldPacket.h"
#include "WorldSession.h"
#include "recipes.h" // ours
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <iterator>
#include <mutex>
#include <string>
#include <string_view>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>

// Characters, in any case. Filled in by Nix: services.azeroth-server.characters
constexpr std::string_view CHAR_NAMES[] = { "@characters@" };

constexpr float STATS_MULT     = 2.0f;  // all five stats, buffs included: x2
constexpr float ARMOR_MULT     = 2.0f;  // armor from gear and buffs: x2
constexpr float RATING_MULT    = 2.0f;  // ratings: defense, dodge, parry, block, crit, haste and so on
constexpr float FLAT_BUFF_MULT = 2.0f;  // flat attack power (gear and buffs, e.g. warrior shouts), flat health from buffs, flat mana (gear and buffs)
constexpr float BLOCK_MULT     = 2.0f;  // shield block value: shield, gear, buffs (the part from strength is already doubled with it)
constexpr float SPELL_MULT     = 2.0f;  // spell power and healing from gear and buffs, bonuses to single schools too
constexpr float MANA_REGEN_MULT = 2.0f; // mana per 5 s from gear, buffs, drinks and totems: x2
constexpr float MANA_REGEN_BOOST = 2.5f; // on top of that and of spirit's x2, for mana alone: x2.5, so x5 in all; 1 = off
constexpr int32 CASTING_REGEN  = 100;   // mana from spirit goes on for 5 s after a cast too, for every class with mana: this much of it, %; 0 = as it is
constexpr float MANA_PER_SEC   = 0.02f; // and this part of maximum mana each second, in combat too: 2%; 0 = off
constexpr float PENETRATION_MULT = 2.0f; // spell penetration from gear, buffs and talents
constexpr float DAMAGE_DONE    = 2.0f;  // a warrior's and an enhancement shaman's damage, everywhere: x2; 1 = off
constexpr float CASTER_DAMAGE  = 2.0f;  // the same for everyone else, pets included, everywhere: x2; 1 = off
constexpr float MAGE_DAMAGE    = 2.0f;  // the same for a mage: x2. Ignite gets it twice: from the crit and on its own ticks
constexpr float ARMOR_MAX      = 0.95f; // reduction cap: 0.95 = 95% (keep below 1, or hits taken give no rage)
constexpr bool  ARMOR_VS_ALL   = true;  // armor also reduces magic, bleeds and all other damage
constexpr float DAMAGE_TAKEN   = 1.0f;  // plain multiplier for damage I take, 1 = off
constexpr float HEAL_TAKEN     = 3.0f;  // healing I receive, from myself too, and what I heal my pet for: x3
constexpr float HEAL_DONE      = 2.0f;  // healing I do to others, my totems' too: x2
constexpr int32 POTION_MANA    = 5;     // mana from potions: x5 (health from them goes by HEAL_TAKEN)
constexpr bool  FREE_OF_CONTROL = true; // slows, roots, dazes, stuns, fears, polymorphs and mind control don't work on me (see BLOCKED_AURAS), except in raids
constexpr bool  KEEP_MOUNT     = true;  // hits and spells of enemies don't take me off my mount, in raids too; the mounts of Ahn'Qiraj stand damage for everyone on the server
constexpr float CONTROL_TAKEN  = 0.5f;  // how long other control effects on me last (see CONTROL_AURAS), outside dungeons and raids: half; 1 = off
constexpr float RAGE_TAKEN     = 0.5f;  // rage from hits I take, based on damage BEFORE armor; 0.33 = about a normal tank's
constexpr int32 RAGE_PER_SEC   = 4;     // extra rage per second in combat, 0 = off
constexpr float MONEY_MULT     = 6.0f;  // looted money (my share only), quest money and gray items sold on looting, everywhere: x6
constexpr float SELL_MULT      = 6.0f;  // what vendors pay for items no vendor sells, unless crafted, a gem or bought at auction (see SellsForMore): x6; 1 = off
constexpr float REPUTATION     = 5.0f;  // reputation from kills, quests and battlegrounds, everywhere: x5 (losses aren't multiplied)
constexpr bool  SAME_XP        = true;  // heirlooms add no experience of their own: the server's rate holds whatever I wear
constexpr uint32 HONOR_MULT    = 3;     // honor from any source: kills, battlegrounds, quests, items: x3
constexpr uint32 CURRENCY_MULT = 2;     // badges, emblems, marks and tokens (see IsCurrency) from loot, quests, spells and battlegrounds: x2
constexpr bool  QUESTS_MY_LEVEL = true; // a quest below my level counts as one of my level: full experience for it, a yellow mark, no "(low level)"
constexpr bool  MOBS_MY_LEVEL = true;   // and a mob below my level, gray ones too, gives the experience of one of my level
constexpr bool  AREAS_MY_LEVEL = true;  // discovering an area below my level gives the experience of an area of my level
constexpr bool  MONEY_MY_LEVEL = true;  // quests and mobs below my level give as much more money as those of my level give on average (see QUEST_MONEY); MONEY_MULT comes on top
constexpr bool  QUEST_DROPS    = true;  // quest items always drop while one of my characters needs them
constexpr float MOUNT_CHANCE   = 15.0f; // least chance of a rare mount, %
constexpr uint32 BOSS_LOOT     = 2;     // how many times the loot of dungeon, raid and world bosses is rolled when one of my characters is there: x2 items; 1 = off
constexpr uint32 BOSS_REROLLS  = 8;     // tries to turn gear of the extra boss rolls that I can't use, or have, into gear that I can; 0 = off
constexpr float RECIPE_MULT    = 3.0f;  // chance of recipes that drop on their own
constexpr uint32 GATHER_MULT   = 3;     // ore, herbs, skins, fish and disenchanting: x3; 1 = as it is
constexpr uint32 MATERIAL_MULT = 3;     // materials from prospecting and milling
constexpr uint32 SKILL_MULT    = 50;    // weapon and defense skill gains: x50 (50 points instead of 1)
constexpr bool  SKILL_EVERY_HIT = true; // each swing or shot raises the weapon skill, each attack on me defense; false = by chance, as it is
constexpr bool  FISHING_ALWAYS = true;  // every catch raises fishing, junk too, however low my skill is for the place
constexpr bool  FISHING_CATCH  = true;  // a fish that bites goes into my bags by itself, without a click on the bobber
constexpr uint32 FISHING_BITE_MIN = 3;  // seconds from the cast to the bite, instead of the core's 17 to 25: at least this,
constexpr uint32 FISHING_BITE_MAX = 5;  // and at most this; 0 = as it is
constexpr bool  FISHING_NO_JUNK = true; // fishing skill too low for the place: still fish, not junk. Skulls and slime are swapped for fish.
constexpr bool  SKILL_ALWAYS   = true;  // everything gathered or crafted raises its profession, unless it is gray for me
constexpr bool  GATHER_GRAY    = true;  // and gray veins, herbs and skins raise theirs too (needs SKILL_ALWAYS); smelting, crafts and locks don't
constexpr uint32 PROFESSION_SKILL = 3;  // skill points at a time in every profession, cooking, first aid, fishing and lockpicking too, instead of 1 (fish need FISHING_ALWAYS)
constexpr uint32 GATHER_SKILL  = 50;    // the same for herbalism, mining (smelting too) and skinning, instead of PROFESSION_SKILL
constexpr uint32 DISCOVERY_MULT = 10;   // chance to discover a recipe while crafting (alchemy, inscription): x10; 1 = as it is
constexpr bool  ALL_PROFESSIONS = true; // all primary professions can be learned, not just two
constexpr bool  PROFESSIONS_AT_ONCE = true; // learning any rank of a profession brings its whole expansion: Apprentice to Artisan skill 300 and every classic recipe, Master 375 and TBC's, Grand Master 450 and WotLK's
constexpr bool  ALL_RACIALS    = true;  // the racial abilities of all races, Horde and Alliance
constexpr uint32 HEARTHSTONE   = 5;     // its cooldown in minutes; 0 = as it is
constexpr uint32 CRAFT_COOLDOWN = 60;   // cooldowns of transmutes and other recipes, in minutes: a day or more becomes this, less in proportion (20 hours: 50 minutes); 0 = as they are
constexpr uint32 CONSUMABLE_HOURS = 24; // how long buffs of flasks, elixirs, food, scrolls, long potions, oils, stones, poisons and lures last, and world buffs; 0 = as they are
constexpr bool  CONSUMABLES_SURVIVE = true; // and they stay after death, for everyone on the server
constexpr bool  WATER_WALKING_HOLDS = true; // damage doesn't end the potion of water walking, for everyone on the server
constexpr bool  NO_REAGENTS    = true;  // class spells need no reagents: ankhs, candles, soul shards. Crafting does.
constexpr bool  NO_SICKNESS    = true;  // no resurrection sickness
constexpr bool  BREATH         = true;  // endless breath under water
constexpr bool  TRACK_ALL      = true;  // Find Herbs, Minerals, Fish and Treasure stay on together, for everyone on the server
constexpr bool  ALWAYS_HIT     = true;  // my attacks are never missed, dodged or parried

// Bags put in every free bag slot at login (4, less a hunter's quiver).
// 23162 = Foror's Crate of Endless Resist Gear Storage: 36 slots, the most there is, for any class. 0 = off
// Its required level is taken away in start-bag.sql: with one, it can't be equipped below that level.
constexpr uint32 START_BAG = 23162;

// Self-heal: the shaman's Riptide, which every client already has. For every class but the shaman,
// who has heals of its own (the real Riptide only from WotLK on). 6 s cooldown, free for classes
// without mana, always lands on me.
// The tooltip shows the shaman's numbers; these are the real ones, and HEAL_TAKEN, spell power,
// crits and healing debuffs don't change them.
constexpr uint32 SELF_HEAL_SPELL = 61295; // Riptide, rank 1; 0 = off
constexpr float SELF_HEAL_NOW  = 0.4f; // at once: 40% of maximum health
constexpr float SELF_HEAL_TICK = 0.12f; // then every 3 s for 15 s: 12% of maximum health, 60% in total

// Characters of any class but warrior: gear gives the armor that a protection warrior of the same
// gear level has, shield included. ARMOR_MULT and ARMOR_RULES then work as for the warrior.
// The ratios are from the items in the game's database; from item level 40 to 284 they hardly change.
constexpr bool  TANK_ARMOR       = true;
constexpr float PLATE_TO_CLOTH   = 7.4f;  // a plate set has 7.4 times the armor of a cloth set
constexpr float PLATE_TO_LEATHER = 3.95f;
constexpr float PLATE_TO_MAIL    = 1.8f;  // before level 40 warriors wear mail, not plate
constexpr float SHIELD_SHARE     = 0.57f; // a shield adds 57% of the set's armor
constexpr float TOUGHNESS        = 1.1f;  // the warrior's talent, +10% armor from gear; counted from level 40

// Characters of any class but warrior: hits don't delay their casts, and knockbacks (which also
// interrupt casts) don't move them. Interrupts and silences still work, in raids stuns too.
constexpr bool  STEADY_CASTING   = true;

// Threat I cause (not my pets), for every class: while the switch is on, to tank, and while it is off.
// Fire totems have threat of their own and always get THREAT_OFF, so that enemies don't leave a tank for them.
// The switch is the paladin's Righteous Fury, which every client already has: cast it for on, remove
// the buff for off. It stays until then or until death. The tooltip speaks of Holy spells only.
constexpr uint32 THREAT_SWITCH   = 25780; // 0 = no switch, always THREAT_OFF
constexpr float THREAT_ON        = 5.0f;
constexpr float THREAT_OFF       = 0.05f;

// Taunt for the shaman, who has none: the death knight's Dark Command. 30 m, 8 s cooldown, free. 0 = off
constexpr uint32 SHAMAN_TAUNT    = 56222;

// Totem spells for the shaman from the first login; this server's trainers have them at 71 and 61.
// Call of the Elements puts down all totems set on the totem bar, Totemic Recall takes them back and
// returns part of their mana.
constexpr uint32 SHAMAN_TOTEM_SPELLS[] = { 66842, 36936 };

// Attack power that each rank of my Windfury Weapon adds to its extra attacks: four times the
// tooltip's. See spell_dd_windfury_weapon
constexpr float WINDFURY_MULT    = 4.0f;
// Ranks 1 and 2 would still give little (13 and 34), so they give this much: damage per second of
// weapon speed. Rank 3 is at 71 on its own.
constexpr float WINDFURY_LOW_RANKS[] = { 34.0f, 46.0f };

// Racial abilities, by skill line
constexpr uint32 RACIAL_SKILLS[] =
{
    SKILL_RACIAL_HUMAN, SKILL_RACIAL_DWARVEN, SKILL_RACIAL_NIGHT_ELF, SKILL_RACIAL_GNOME, SKILL_RACIAL_DRAENEI,
    SKILL_ORC_RACIAL, SKILL_RACIAL_UNDED, SKILL_RACIAL_TAUREN, SKILL_RACIAL_TROLL, SKILL_RACIAL_BLOODELF
};

// Some have a version per class, and none for classes that the race can't be. Those get the one that suits them best
struct RacialForClass
{
    uint32 classMask;
    uint32 spell;
};
constexpr uint32 ClassBit(uint32 cls) { return 1 << (cls - 1); }
constexpr RacialForClass MISSING_RACIALS[] =
{
    { ClassBit(CLASS_PALADIN) | ClassBit(CLASS_DRUID),                              33697 }, // Blood Fury, attack and spell power
    { ClassBit(CLASS_PRIEST) | ClassBit(CLASS_MAGE),                                33702 }, // Blood Fury, spell power
    { ClassBit(CLASS_ROGUE) | ClassBit(CLASS_WARLOCK) | ClassBit(CLASS_DRUID),      28878 }, // Heroic Presence
    { ClassBit(CLASS_ROGUE),                                                        59543 }, // Gift of the Naaru, attack power
    { ClassBit(CLASS_WARLOCK),                                                      59548 }, // Gift of the Naaru, spell power
    { ClassBit(CLASS_DRUID),                                                        59542 }, // Gift of the Naaru, either
    { ClassBit(CLASS_WARRIOR) | ClassBit(CLASS_SHAMAN) | ClassBit(CLASS_DRUID),     28730 }  // Arcane Torrent, mana
};

// What FREE_OF_CONTROL blocks. Not what I or friends do: Ice Block stuns the mage, and stealth slows the rogue.
// Nor the few spells made to ignore immunity, mostly scripted scenes and bosses.
constexpr AuraType BLOCKED_AURAS[] =
{
    SPELL_AURA_MOD_STUN,           // sleeps, incapacitates and freezes too
    SPELL_AURA_MOD_FEAR,
    SPELL_AURA_MOD_CONFUSE,        // polymorphs and disorients
    SPELL_AURA_MOD_CHARM,
    SPELL_AURA_AOE_CHARM,
    SPELL_AURA_MOD_POSSESS,
    SPELL_AURA_MOD_ROOT,
    SPELL_AURA_MOD_DECREASE_SPEED  // slows, and the daze from hits in the back
};
// Tells the core that an immunity is only against enemies; the same number is in enemy-immunity.patch
constexpr uint32 AGAINST_ENEMIES = 0xFFFFFFFF;

// Spells of mobs that KEEP_MOUNT blocks as a whole while I ride: they do little else than dismount, and only an
// immunity to the very spell stops them. The daze from hits in the back is not one: it takes the mount with a
// second effect besides the slow, and that effect is blocked for all spells (see KeepMount).
constexpr uint32 DISMOUNTING_SPELLS[] =
{
    14890, // Dismounting Blow
    18395, // Dismounting Shot
    18396, // Dismounting Blast
    39157  // Ja'y's Stunning Shot
};

// What counts as control for CONTROL_TAKEN
constexpr AuraType CONTROL_AURAS[] =
{
    SPELL_AURA_MOD_STUN,           // sleeps, incapacitates and freezes too
    SPELL_AURA_MOD_FEAR,
    SPELL_AURA_MOD_CONFUSE,        // polymorphs and disorients
    SPELL_AURA_MOD_CHARM,
    SPELL_AURA_AOE_CHARM,
    SPELL_AURA_MOD_POSSESS,
    SPELL_AURA_MOD_ROOT,
    SPELL_AURA_MOD_DECREASE_SPEED, // slows
    SPELL_AURA_MOD_SILENCE,
    SPELL_AURA_MOD_PACIFY,
    SPELL_AURA_MOD_PACIFY_SILENCE,
    SPELL_AURA_MOD_DISARM,
    SPELL_AURA_MOD_DISARM_OFFHAND,
    SPELL_AURA_MOD_DISARM_RANGED
};

// How my armor works, by the attacker's level, so that upgrades stay worthwhile in every expansion.
//   for100  this much armor gives 100%, stated for a level 83 attacker and scaled down for lower levels
//           (at level 63 it takes 0.44 of it, at 73 0.72); lower = every point does more
//   curve   0 = every point is worth the same; higher = the first points are worth more than the last.
//           Keep it at or above for100 / 16635 - 1, or low armor is worse than under the normal rules
struct ArmorRule
{
    uint8 maxLevel;
    float for100;
    float curve;
};

constexpr ArmorRule ARMOR_RULES[] =
{
    {  63, 60000.0f, 2.6f }, // Classic: ARMOR_MAX at about 22000 armor against level 63
    {  73, 75000.0f, 3.6f }, // TBC:     about 43000 against level 73
    { 255, 90000.0f, 4.4f }, // WotLK:   about 70000 against level 83
};

// Copper that a quest and a normal mob give on average, by their level, from the game's database; between two
// lines in proportion. MONEY_MY_LEVEL multiplies by "at my level / at its level".
struct MoneyAtLevel
{
    uint8 level;
    float copper;
};

constexpr MoneyAtLevel QUEST_MONEY[] =
{
    {  1,    30.0f }, {  5,   110.0f }, { 10,   330.0f }, { 20,  1500.0f }, { 30,  2900.0f }, { 40,   6000.0f },
    { 50, 11000.0f }, { 60, 16000.0f }, { 65, 45000.0f }, { 70, 60000.0f }, { 80, 100000.0f }
};
constexpr MoneyAtLevel MOB_MONEY[] =
{
    {  1,     2.0f }, {  5,     5.0f }, { 10,    11.0f }, { 20,    36.0f }, { 30,    94.0f }, { 40,    182.0f },
    { 50,   320.0f }, { 60,   540.0f }, { 65,   990.0f }, { 70,  1290.0f }, { 80,   1800.0f }
};

// A few low mobs and quests give far more than others of their level; raised, they give at most this many times
// the average of my level (or what they gave before, if that is more)
constexpr float QUEST_MONEY_MOST = 4.0f;
constexpr float MOB_MONEY_MOST   = 10.0f;

static double AverageMoney(MoneyAtLevel const (&table)[11], uint32 level)
{
    MoneyAtLevel const* next = std::find_if(std::begin(table), std::end(table),
        [level](MoneyAtLevel const& line) { return line.level >= level; });
    if (next == std::end(table))
        return std::end(table)[-1].copper;
    if (next == std::begin(table) || next->level == level)
        return next->copper;

    MoneyAtLevel const* last = next - 1;
    return last->copper + double(next->copper - last->copper) * (level - last->level) / (next->level - last->level);
}

// Money of something of that level, as if it were of my level
static double MoneyAtMyLevel(MoneyAtLevel const (&table)[11], double money, uint32 level, uint32 myLevel, double most)
{
    if (!level || level >= myLevel)
        return money;

    double const mine = AverageMoney(table, myLevel);
    return std::max(money, std::min(money * mine / AverageMoney(table, level), mine * most));
}

static bool IsMyName(std::string_view charName)
{
    return std::any_of(std::begin(CHAR_NAMES), std::end(CHAR_NAMES),
        [charName](std::string_view name) { return StringEqualI(charName, name); });
}

static bool IsMe(Unit const* unit)
{
    return unit && unit->IsPlayer() && IsMyName(unit->GetName());
}

// Buffs of consumables and world buffs, which last CONSUMABLE_HOURS and outlast death, and the enchantments that
// consumables put on weapons. Filled at startup from the items, then only read.
static std::unordered_set<uint32> longBuffs;
static std::unordered_set<uint32> longEnchants;
constexpr int32 LONG_BUFF = CONSUMABLE_HOURS * HOUR * IN_MILLISECONDS;

static bool IsLongBuff(Unit const* unit, uint32 spellId)
{
    // On my pet too: some food is for pets
    return CONSUMABLE_HOURS && unit && longBuffs.contains(spellId) && (IsMe(unit) || (unit->IsPet() && IsMe(unit->GetOwner())));
}

// A buff of 5 minutes or more that only does good: no costumes, soulstones, drinks that lower something
static bool IsPlainBuff(SpellInfo const* spell)
{
    static constexpr AuraType GOOD[] =
    {
        SPELL_AURA_PERIODIC_HEAL, SPELL_AURA_MOD_DAMAGE_DONE, SPELL_AURA_MOD_RESISTANCE, SPELL_AURA_REFLECT_SPELLS,
        SPELL_AURA_MOD_STAT, SPELL_AURA_MOD_INCREASE_HEALTH, SPELL_AURA_WATER_BREATHING, SPELL_AURA_MOD_REGEN,
        SPELL_AURA_MOD_POWER_REGEN, SPELL_AURA_MOD_ATTACK_POWER, SPELL_AURA_MOD_MELEE_ATTACK_POWER_VERSUS,
        SPELL_AURA_WATER_WALK, SPELL_AURA_MOD_RANGED_ATTACK_POWER, SPELL_AURA_MOD_RANGED_ATTACK_POWER_VERSUS,
        SPELL_AURA_MOD_HEALING_DONE, SPELL_AURA_MOD_REPUTATION_GAIN, SPELL_AURA_MOD_HEALTH_REGEN_IN_COMBAT,
        SPELL_AURA_MOD_FLAT_SPELL_DAMAGE_VERSUS, SPELL_AURA_MOD_RATING, SPELL_AURA_MOD_XP_PCT, SPELL_AURA_LINKED
    };

    if (!spell->IsPositive() || spell->IsPassive() || spell->GetDuration() < 5 * MINUTE * IN_MILLISECONDS)
        return false;

    bool any = false;
    for (SpellEffectInfo const& effect : spell->Effects)
        if (effect.ApplyAuraName != SPELL_AURA_NONE)
        {
            if (std::find(std::begin(GOOD), std::end(GOOD), effect.ApplyAuraName) == std::end(GOOD) || effect.CalcValue() < 0)
                return false;
            any = true;
        }
    return any;
}

// What an item's spell gives, or what it casts in its turn: food gives its buff while one eats
static void AddItemSpell(uint32 spellId, bool consumable, uint32 depth = 0)
{
    SpellInfo const* spell = sSpellMgr->GetSpellInfo(spellId);
    if (!spell || depth > 3)
        return;

    if (consumable && IsPlainBuff(spell))
        longBuffs.insert(spellId);

    for (SpellEffectInfo const& effect : spell->Effects)
    {
        if (effect.Effect == SPELL_EFFECT_ENCHANT_ITEM_TEMPORARY && effect.MiscValue > 0)
            longEnchants.insert(effect.MiscValue);
        if (effect.TriggerSpell && (effect.Effect == SPELL_EFFECT_TRIGGER_SPELL || effect.ApplyAuraName == SPELL_AURA_PERIODIC_TRIGGER_SPELL))
            AddItemSpell(effect.TriggerSpell, consumable, depth + 1);
    }
}

static void LoadLongBuffs()
{
    static constexpr uint32 OTHERS[] =
    {
        // Food buffs without the attribute, and elixirs in neither of the two groups
        18125, 18191, 18192, 18193, 18194, 18222, 22730, 25661, 46687, 25037, 25722, 25804,
        6512, 7178, 11389, 11407, 12608, 22807, 28489, 28496,
        22790,                                          // Kreeg's Stout Beatdown: spirit, for a little intellect
        30550, 30557, 30562, 30567,                     // Redemption of the Fallen, Wrath of the Titans and the other two
        32096, 32098,                                   // Thrallmar's and Honor Hold's Favor
        72586, 72588, 72590,                            // Drums of Forgotten Kings and of the Wild, Runescroll of Fortitude
        // World buffs: Rallying Cry, Warchief's Blessing, Spirit of Zandalar, Songflower, Dire Maul's three,
        // Darkmoon Faire's fortunes, Blessing of Blackfathom, Traces of Silithyst
        22888, 16609, 24425, 15366, 22817, 22818, 22820,
        23735, 23736, 23737, 23738, 23766, 23767, 23768, 23769, 8733, 29534
    };
    // Stormchops: sparks that hit whoever is near, all day long
    static constexpr uint32 NOT[] = { 43730 };

    for (auto const& [entry, proto] : *sObjectMgr->GetItemTemplateStore())
        for (_Spell const& use : proto.Spells)
            if (use.SpellId > 0 && (use.SpellTrigger == ITEM_SPELLTRIGGER_ON_USE || use.SpellTrigger == ITEM_SPELLTRIGGER_ON_NO_DELAY_USE))
                AddItemSpell(use.SpellId, proto.Class == ITEM_CLASS_CONSUMABLE);

    // Elixirs, flasks, jujus and Zanza's by their groups, food by its attribute: feasts, holidays and what else has no item
    for (uint32 id = 0; id < sSpellMgr->GetSpellInfoStoreSize(); ++id)
        if (SpellInfo const* spell = sSpellMgr->GetSpellInfo(id))
            if (spell->GetDuration() >= 5 * MINUTE * IN_MILLISECONDS
                && (spell->HasAttribute(SPELL_ATTR2_RETAIN_ITEM_CAST)
                    || sSpellMgr->IsSpellMemberOfSpellGroup(id, SPELL_GROUP_ELIXIR_BATTLE)
                    || sSpellMgr->IsSpellMemberOfSpellGroup(id, SPELL_GROUP_ELIXIR_GUARDIAN)))
                longBuffs.insert(id);

    longBuffs.insert(std::begin(OTHERS), std::end(OTHERS));
    for (uint32 id : NOT)
        longBuffs.erase(id);
}

// Selling to vendors. What can be bought or made at will must not pay more, or it would be endless gold:
// goods of vendors, crafted items, gems (prospected from bought ore), and what I won at auction.
static std::unordered_set<uint32> normalPriceItems; // of vendors and recipes; filled at startup, then only read

// Units of each item my characters won at auction and haven't sold to a vendor since. Kept in the database: by item
// and for all of them together, since stacks merge and are mailed. Used-up ones still count.
static std::unordered_map<uint32, uint32> auctionUnits;
static std::mutex auctionUnitsLock; // auctions run in the world's thread, sales in the maps'

static bool SellsForMore(ItemTemplate const* proto)
{
    return SELL_MULT > 1.0f && proto->SellPrice > 0 && proto->Class != ITEM_CLASS_GEM && !normalPriceItems.count(proto->ItemId);
}

static void AddAuctionUnits(uint32 item, uint32 count)
{
    std::lock_guard<std::mutex> guard(auctionUnitsLock);
    uint32& units = auctionUnits[item];
    units += count;
    CharacterDatabase.Execute("REPLACE INTO mod_double_damage_auction (item, units) VALUES ({}, {})", item, units);
}

// How many of these units came from auctions; they are taken off the count
static uint32 TakeAuctionUnits(uint32 item, uint32 count)
{
    std::lock_guard<std::mutex> guard(auctionUnitsLock);
    auto const itr = auctionUnits.find(item);
    if (itr == auctionUnits.end())
        return 0;

    uint32 const taken = std::min(itr->second, count);
    itr->second -= taken;
    if (itr->second)
        CharacterDatabase.Execute("REPLACE INTO mod_double_damage_auction (item, units) VALUES ({}, {})", item, itr->second);
    else
    {
        auctionUnits.erase(itr);
        CharacterDatabase.Execute("DELETE FROM mod_double_damage_auction WHERE item = {}", item);
    }
    return taken;
}

static void LoadSellPrices()
{
    if (SELL_MULT <= 1.0f)
        return;

    for (char const* table : { "npc_vendor", "game_event_npc_vendor" })
        if (QueryResult result = WorldDatabase.Query("SELECT DISTINCT item FROM {} WHERE item > 0", table))
            do
                normalPriceItems.insert(uint32((*result)[0].Get<int32>()));
            while (result->NextRow());

    for (uint32 id = 0; id < sSpellMgr->GetSpellInfoStoreSize(); ++id)
        if (SpellInfo const* spell = sSpellMgr->GetSpellInfo(id))
            for (SpellEffectInfo const& effect : spell->GetEffects())
                if ((effect.Effect == SPELL_EFFECT_CREATE_ITEM || effect.Effect == SPELL_EFFECT_CREATE_ITEM_2) && effect.ItemType)
                    normalPriceItems.insert(effect.ItemType);

    CharacterDatabase.DirectExecute("CREATE TABLE IF NOT EXISTS mod_double_damage_auction (item INT UNSIGNED NOT NULL PRIMARY KEY, units INT UNSIGNED NOT NULL)");
    if (QueryResult result = CharacterDatabase.Query("SELECT item, units FROM mod_double_damage_auction"))
        do
            auctionUnits[(*result)[0].Get<uint32>()] = (*result)[1].Get<uint32>();
        while (result->NextRow());
}

// Two builds in Vanilla and TBC too. There mod-era-talents replaces the core's talents and knows one build only:
// it stayed the same in both of the core's specializations. The build in use is where that mod keeps it, in
// era_character_talent; the other one waits in this table. Bars and the switch itself are the core's.
constexpr uint8 SPEC_MARK   = 0; // this specialization's build is here, maybe an empty one
constexpr uint8 SPEC_TALENT = 1; // id and rank
constexpr uint8 SPEC_SPELL  = 2; // what goes away with the talents: also ranks bought from a trainer. Kept after the switch back

using SpecRows = std::vector<std::pair<uint32, uint32>>;

static void CreateSpecTable()
{
    CharacterDatabase.DirectExecute("CREATE TABLE IF NOT EXISTS mod_double_damage_spec (guid INT UNSIGNED NOT NULL, era TINYINT UNSIGNED NOT NULL, "
        "slot TINYINT UNSIGNED NOT NULL, kind TINYINT UNSIGNED NOT NULL, id INT UNSIGNED NOT NULL, amount INT UNSIGNED NOT NULL, "
        "PRIMARY KEY (guid, era, slot, kind, id))");
}

static void AddSpecRows(CharacterDatabaseTransaction trans, uint32 guid, EraId era, uint8 slot, uint8 kind, SpecRows const& rows)
{
    std::string values;
    for (auto const& [id, amount] : rows)
        values += Acore::StringFormat("{}({},{},{},{},{},{})", values.empty() ? "" : ",", guid, uint32(era), uint32(slot), uint32(kind), id, amount);
    if (!values.empty())
        trans->Append("REPLACE INTO mod_double_damage_spec (guid, era, slot, kind, id, amount) VALUES {}", values);
}

static SpecRows LoadSpecRows(uint32 guid, EraId era, uint8 slot, uint8 kind)
{
    SpecRows rows;
    if (QueryResult result = CharacterDatabase.Query("SELECT id, amount FROM mod_double_damage_spec WHERE guid = {} AND era = {} AND slot = {} AND kind = {} ORDER BY id",
        guid, uint32(era), uint32(slot), uint32(kind)))
        do
            rows.emplace_back((*result)[0].Get<uint32>(), (*result)[1].Get<uint32>());
        while (result->NextRow());
    return rows;
}

static std::unordered_set<uint32> SpellsOfSpec(Player* player, uint8 slot)
{
    std::unordered_set<uint32> spells;
    for (auto const& [id, spell] : player->GetSpellMap())
        if (spell->State != PLAYERSPELL_REMOVED && spell->State != PLAYERSPELL_TEMPORARY && spell->IsInSpec(slot))
            spells.insert(id);
    return spells;
}

// Not while that mod clears the talents for another expansion: it goes through both specializations then
static bool HasEraSpecs(Player* player)
{
    return IsMe(player) && !EraTalentBots::IsBot(player) && EraTalentBots::IsEraManaged(player)
        && EraTransition::StoredEra(player) == EraFromIP(player);
}

// A weapon only the other build may use (a shaman's two-handed axes and maces) goes to the bags
static void PutAwayWeapon(Player* player)
{
    Item* weapon = player->GetItemByPos(INVENTORY_SLOT_BAG_0, EQUIPMENT_SLOT_MAINHAND);
    if (!weapon || player->CanUseItem(weapon) != EQUIP_ERR_NO_REQUIRED_PROFICIENCY)
        return;

    ItemPosCountVec dest;
    if (player->CanStoreItem(NULL_BAG, NULL_SLOT, dest, weapon, false) != EQUIP_ERR_OK)
        return;
    player->RemoveItem(INVENTORY_SLOT_BAG_0, EQUIPMENT_SLOT_MAINHAND, true);
    player->StoreItem(dest, weapon, true);
}

// Ranks bought from a trainer, as long as the talent with their first rank is there
static void RestoreTrained(Player* player, EraId era, SpecRows const& spells, bool own)
{
    std::unordered_set<uint32> fromTalents;
    for (EraTalentNode const* node : sEraTalentContent->NodesFor(uint8(era), player->getClass()))
        fromTalents.insert(node->rankSpell.begin(), node->rankSpell.end());

    for (auto const& [spell, unused] : spells)
    {
        if (fromTalents.count(spell) || !sSpellMgr->GetSpellInfo(spell) || player->HasSpell(spell))
            continue;

        uint32 const first = sSpellMgr->GetFirstSpellInChain(spell);
        if (first == spell ? own : player->HasSpell(first))
            player->learnSpell(spell);
    }
}

// After the core has switched. Each step leaves the database so that FixEraSpec can finish or undo it.
static void SwitchEraSpec(Player* player, uint8 slot)
{
    if (slot > 1 || player->GetSpecsCount() != 2 || !HasEraSpecs(player))
        return;

    EraId const era = EraFromIP(player);
    uint32 const guid = player->GetGUID().GetCounter();
    uint8 const oldSlot = 1 - slot;

    SpecRows oldTalents;
    for (auto const& [talent, rank] : EraTalents::Ranks(player, era))
        if (rank)
            oldTalents.emplace_back(talent, rank);
    SpecRows const newTalents = LoadSpecRows(guid, era, slot, SPEC_TALENT);
    SpecRows const newSpells = LoadSpecRows(guid, era, slot, SPEC_SPELL);

    // 1. A copy of the old build
    CharacterDatabaseTransaction trans = CharacterDatabase.BeginTransaction();
    trans->Append("DELETE FROM mod_double_damage_spec WHERE guid = {} AND era = {} AND slot = {} AND kind < {}", guid, uint32(era), uint32(oldSlot), uint32(SPEC_SPELL));
    AddSpecRows(trans, guid, era, oldSlot, SPEC_TALENT, oldTalents);
    AddSpecRows(trans, guid, era, oldSlot, SPEC_MARK, { { 0, 0 } });
    AddSpecRows(trans, guid, era, slot, SPEC_MARK, { { 0, 0 } });
    CharacterDatabase.DirectCommitTransaction(trans);

    if (LoadSpecRows(guid, era, oldSlot, SPEC_MARK).empty() || LoadSpecRows(guid, era, oldSlot, SPEC_TALENT).size() != oldTalents.size())
    {
        LOG_ERROR("module", "mod-double-damage: {}'s talents could not be saved, so they stay as they are in both specializations", player->GetName());
        return;
    }

    // The core has already looked at what a form gives, with the old build
    if (player->getClass() == CLASS_DRUID)
        player->RemoveAurasByType(SPELL_AURA_MOD_SHAPESHIFT);

    // 2. That mod takes the build away, with its spells and auras
    std::unordered_set<uint32> const before = SpellsOfSpec(player, oldSlot);
    EraTalents::Reset(player, era);
    std::unordered_set<uint32> const after = SpellsOfSpec(player, oldSlot);
    SpecRows oldSpells;
    for (uint32 spell : before)
        if (!after.count(spell))
            oldSpells.emplace_back(spell, 0);

    // 3. The new build takes its place. Never more points than the level gives.
    std::string values;
    uint32 points = 0;
    for (auto const& [talent, rank] : newTalents)
        if (EraTalentNode const* node = sEraTalentContent->Node(talent);
            node && node->eraId == uint8(era) && node->classId == player->getClass() && rank <= node->maxRank)
        {
            points += rank;
            values += Acore::StringFormat("{}({},{},{},{})", values.empty() ? "" : ",", guid, uint32(era), talent, rank);
        }
    if (int32(points) > EraTalents::AvailablePoints(player, era))
    {
        LOG_ERROR("module", "mod-double-damage: {}'s other build has {} talent points, too many for this level: it starts empty", player->GetName(), points);
        values.clear();
    }

    trans = CharacterDatabase.BeginTransaction();
    trans->Append("DELETE FROM mod_double_damage_spec WHERE guid = {} AND era = {} AND ((slot = {} AND kind = {}) OR (slot = {} AND kind < {}))",
        guid, uint32(era), uint32(oldSlot), uint32(SPEC_SPELL), uint32(slot), uint32(SPEC_SPELL));
    AddSpecRows(trans, guid, era, oldSlot, SPEC_SPELL, oldSpells);
    trans->Append("DELETE FROM era_character_talent WHERE guid = {} AND eraId = {}", guid, uint32(era));
    if (!values.empty())
        trans->Append("INSERT INTO era_character_talent (guid, eraId, talentId, `rank`) VALUES {}", values);
    CharacterDatabase.DirectCommitTransaction(trans);
    EraTalents::EvictCache(player); // read again from the table

    // 4. Its spells; the last call drops any that no longer belong to it
    EraTalents::ReapplyOnLogin(player, era);
    RestoreTrained(player, era, newSpells, true);
    RestoreTrained(player, era, oldSpells, false); // a rank bought for one build serves the other too
    EraTalents::ReconcileBaselineSpells(player, era);
    EraTalentBots::InvalidateSpecCache(player);

    PutAwayWeapon(player);
    player->SetFreeTalentPoints(0); // the core's own points, unused in these expansions
    player->SendTalentsInfoData(false);
    EraTalentsComms::SendSync(player);
}

// At login, before that mod reads the build. After a crash the character is back at its last save, maybe in the
// other specialization than the build in use: then the two builds change places.
static void FixEraSpec(Player* player)
{
    if (!HasEraSpecs(player))
        return;

    uint32 const guid = player->GetGUID().GetCounter();
    if (player->GetSpecsCount() != 2)
    {
        // Left by a deleted character with the same number
        CharacterDatabase.DirectExecute("DELETE FROM mod_double_damage_spec WHERE guid = {}", guid);
        return;
    }

    EraId const era = EraFromIP(player);
    uint8 const slot = player->GetActiveSpec();
    uint8 const other = 1 - slot;
    if (LoadSpecRows(guid, era, slot, SPEC_MARK).empty())
        return;

    CharacterDatabaseTransaction trans = CharacterDatabase.BeginTransaction();
    if (LoadSpecRows(guid, era, other, SPEC_MARK).empty()) // with both here, the switch stopped half way
    {
        trans->Append("REPLACE INTO mod_double_damage_spec (guid, era, slot, kind, id, amount) SELECT guid, eraId, {}, {}, talentId, `rank` "
            "FROM era_character_talent WHERE guid = {} AND eraId = {}", uint32(other), uint32(SPEC_TALENT), guid, uint32(era));
        AddSpecRows(trans, guid, era, other, SPEC_MARK, { { 0, 0 } });
    }
    trans->Append("DELETE FROM era_character_talent WHERE guid = {} AND eraId = {}", guid, uint32(era));
    trans->Append("INSERT INTO era_character_talent (guid, eraId, talentId, `rank`) SELECT guid, era, id, amount FROM mod_double_damage_spec "
        "WHERE guid = {} AND era = {} AND slot = {} AND kind = {}", guid, uint32(era), uint32(slot), uint32(SPEC_TALENT));
    trans->Append("DELETE FROM mod_double_damage_spec WHERE guid = {} AND era = {} AND slot = {} AND kind < {}", guid, uint32(era), uint32(slot), uint32(SPEC_SPELL));
    CharacterDatabase.DirectCommitTransaction(trans);
    EraTalents::EvictCache(player);
    LOG_INFO("module", "mod-double-damage: put {}'s two builds back in their places", player->GetName());
}

// Which of the two units in a heal is one of my characters. A totem counts as its owner: the core
// names it as the healer, not the shaman.
static Unit* MyCharacter(Unit* first, Unit* second)
{
    for (Unit* unit : { first, second })
        if (IsMe(unit))
            return unit;

    for (Unit* unit : { first, second })
        if (unit && unit->IsTotem())
            if (Unit* owner = unit->GetOwner(); IsMe(owner))
                return owner;

    return nullptr;
}

// The characters that get TANK_ARMOR and STEADY_CASTING
static bool IsMyCaster(Unit const* unit)
{
    return IsMe(unit) && unit->getClass() != CLASS_WARRIOR;
}

static bool HasSelfHeal(Unit const* unit)
{
    return SELF_HEAL_SPELL != 0 && IsMe(unit) && unit->getClass() != CLASS_SHAMAN;
}

// Me or my pet attacking, and attacking an enemy (healing doesn't count)
static bool IsMyAttack(Unit* attacker, Unit* target)
{
    return attacker && target
        && IsMe(attacker->GetCharmerOrOwnerPlayerOrPlayerItself())
        && !attacker->IsFriendlyTo(target);
}

// What the game keeps on the currency tab, and the tokens of Classic, TBC and the holidays, which it
// doesn't know as currency
static bool IsCurrency(ItemTemplate const* item)
{
    if (item->IsCurrencyToken())
        return true;

    uint32 const id = item->ItemId;
    if ((id >= 19698 && id <= 19715)     // Zul'Gurub: coins and bijous
        || (id >= 20858 && id <= 20879)  // Ahn'Qiraj: scarabs and idols
        || id == 20881 || id == 20882)
        return true;

    switch (id)
    {
        case 12844:             // Argent Dawn Valor Token
        case 22484:             // Necrotic Rune
        case 22523: case 22524: // Insignia of the Dawn, of the Crusade
        case 24245:             // Glowcap
        case 24579: case 24581: // Mark of Honor Hold, of Thrallmar
        case 26044: case 26045: // Halaa Research Token, Battle Token
        case 28558:             // Spirit Shard
        case 32569: case 32572: // Apexis Shard, Crystal
        case 32897:             // Mark of the Illidari
        case 19182:             // Darkmoon Faire Prize Ticket
        case 21100:             // Coin of Ancestry
        case 23247:             // Burning Blossom
        case 33226:             // Tricky Treat
        case 37829:             // Brewfest Prize Token
            return true;
        default:
            return false;
    }
}

// The armor denominator from the core's formula (Unit::CalcArmorReducedDamage) for the attacker's level
static float ArmorConstant(float level)
{
    if (level > 59.0f)
        level += 4.5f * (level - 59.0f);

    return 10.0f * (8.5f * level + 40.0f);
}

static ArmorRule const& ArmorRuleFor(uint8 level)
{
    for (ArmorRule const& rule : ARMOR_RULES)
        if (level <= rule.maxLevel)
            return rule;

    return ARMOR_RULES[std::size(ARMOR_RULES) - 1];
}

// The share of damage my armor lets through
static float ArmorPasses(Unit* attacker, Unit* target)
{
    uint8 const level = attacker ? attacker->GetLevel() : target->GetLevel();
    ArmorRule const& rule = ArmorRuleFor(level);

    // 0 = no armor, 1 = enough for 100%
    float const for100 = rule.for100 * ArmorConstant(float(level)) / ArmorConstant(83.0f);
    float const x = std::min(1.0f, float(target->GetArmor()) / for100);
    return std::max((1.0f - x) / (1.0f + rule.curve * x), 1.0f - ARMOR_MAX);
}

// What to multiply damage to me by, so that armor follows our own formula.
// coreUsesArmor: the core will still apply armor with its usual formula, so allow for that.
static float ArmorFactor(Unit* attacker, Unit* target, bool coreUsesArmor)
{
    if (!coreUsesArmor && !ARMOR_VS_ALL)
        return 1.0f;

    float const passes = ArmorPasses(attacker, target);
    if (!coreUsesArmor)
        return passes;

    float const armor = float(target->GetArmor());
    float const constant = ArmorConstant(float(attacker ? attacker->GetLevel() : target->GetLevel()));
    float const corePasses = std::max(1.0f / (1.0f + armor / constant), 0.25f);
    return passes / corePasses;
}

// Healing goes through the same core functions as damage: leave it alone
static bool IsHostileHitOnMe(Unit* attacker, Unit* target, SpellInfo const* spellInfo)
{
    if (!IsMe(target) || attacker == target)
        return false;

    return attacker ? !attacker->IsFriendlyTo(target) : !(spellInfo && spellInfo->IsPositive());
}

// State lives in the player object: separate for each listed character, new after each login
// What battlegrounds give without the hooks for reputation and items: reputation with these factions,
// Alliance and Horde (Warsong Gulch, Arathi Basin, Alterac Valley), and marks of honor at the end
constexpr uint32 BG_FACTIONS[] = { 890, 889, 509, 510, 730, 729 };
constexpr uint32 BG_MARKS[] = { 20558, 20559, 20560, 29024, 42425, 47395 };

struct DoubleDamageState : public DataMap::Base
{
    std::array<int32, MAX_COMBAT_RATING> extraRating = {};
    float extraArmor = 0.0f;
    float extraBlock = 0.0f;
    int32 extraSpellDamage = 0;
    int32 extraSpellHealing = 0;
    int32 extraManaRegen = 0;
    int32 extraPenetration = 0;
    uint32 timer = 0;
    uint32 honorToday = 0; // today's honor already accounted for
    std::array<int32, std::size(BG_FACTIONS)> bgReputation = {}; // extra, to be given at the next update
    uint32 multipliedFaction = 0; // its next gain has been multiplied already
    std::array<uint32, std::size(BG_MARKS)> bgMarks = {}; // how many I had when the battleground ended
    bool bgEnded = false; // the marks for it are to be doubled at the next update
    std::unordered_map<ObjectGuid, float> threat; // on each enemy, after our multiplier
    bool selfHealTick = false; // the heal being computed is a tick of the self-heal
    bool healTick = false;     // the heal being computed is a tick of any other one
    bool healer = false;       // in a healing spec, looked up once a second
    bool enhancement = false;  // a shaman in the enhancement spec, likewise
    bool freeOfControl = false; // FREE_OF_CONTROL is in effect now
    bool keepsMount = false;    // KEEP_MOUNT is in effect now
    ObjectGuid selling;        // the item being sold to a vendor in this very update (sellingAt)
    uint32 sellingItem = 0;
    Milliseconds sellingAt = 0ms;
    std::vector<uint32> newRanks; // profession ranks just learned, to be completed at the next update
    std::unordered_map<ObjectGuid, uint32> soldAuctionUnits; // units from auctions among the sold items that can still be bought back
};

static DoubleDamageState& State(Player* player)
{
    return *player->CustomData.GetDefault<DoubleDamageState>("mod-double-damage");
}

// Bonuses to a single school exist only as auras, so more of them needs one more aura: these passive
// spells, hidden and with our own amount. No item, set or enchant uses them, except nature's, which is
// also on the Lightning Crown (item 31330).
struct SchoolHelper
{
    uint32 school;
    uint32 spell;
};
constexpr SchoolHelper SCHOOL_HELPERS[] =
{
    { SPELL_SCHOOL_MASK_HOLY,   25689 },
    { SPELL_SCHOOL_MASK_FIRE,   26696 },
    { SPELL_SCHOOL_MASK_NATURE, 38305 },
    { SPELL_SCHOOL_MASK_FROST,  26716 },
    { SPELL_SCHOOL_MASK_SHADOW, 26728 },
    { SPELL_SCHOOL_MASK_ARCANE, 26704 }
};

// The core keeps mana per 5 s from gear in a protected field without a getter, hence the derived class
struct PlayerManaRegen : public Player
{
    static int32 FromGear(Player* player) { return int32(player->*(&PlayerManaRegen::m_baseManaRegen)); }
};

// From mod-era-talents: talent points by tree in its Classic and TBC talents, which the core doesn't
// know. false = the character has the core's own talents.
extern bool EraTalentBots_SpecTabs(Player* player, uint32* tabs3);

// Talent points by tree
static std::array<uint32, 3> TalentPoints(Player* player)
{
    std::array<uint32, 3> points = {};
    if (!EraTalentBots_SpecTabs(player, points.data()))
    {
        uint8 own[3] = {};
        player->GetTalentTreePoints(own);
        std::copy(std::begin(own), std::end(own), std::begin(points));
    }
    return points;
}

// Most talent points in a healing tree
static bool IsHealer(Player* player, std::array<uint32, 3> const& points)
{
    uint32 const most = std::max({ points[0], points[1], points[2] });
    if (!most)
        return false;

    switch (player->getClass())
    {
        case CLASS_PRIEST:  return points[2] < most;  // discipline or holy
        case CLASS_PALADIN: return points[0] == most;
        case CLASS_DRUID:
        case CLASS_SHAMAN:  return points[2] == most;
        default:            return false;
    }
}

static bool IsEnhancement(Player* player, std::array<uint32, 3> const& points)
{
    return player->getClass() == CLASS_SHAMAN && points[1] > points[0] && points[1] > points[2];
}

// A certain gain for each attack, mine or on me. The core still rolls its own chance besides, which falls as the
// skill grows. The limits are the core's: nothing from players and their pets, nor above 5 points a level.
static void RaiseCombatSkill(Unit* attacker, Unit* victim, WeaponAttackType attType)
{
    if (!SKILL_EVERY_HIT || !attacker || !victim || attacker == victim)
        return;

    if (IsMe(attacker) && !victim->IsCharmedOwnedByPlayerOrPlayer() && attacker->GetShapeshiftForm() != FORM_GHOSTWOLF)
    {
        Player* me = attacker->ToPlayer();
        if (me->GetBaseWeaponSkillValue(attType) < 5 * me->GetLevel())
            me->UpdateWeaponSkill(victim, attType);
    }
    else if (IsMe(victim) && !attacker->IsCharmedOwnedByPlayerOrPlayer())
    {
        Player* me = victim->ToPlayer();
        if (me->GetBaseDefenseSkillValue() < 5 * me->GetLevel())
            me->UpdateDefense();
    }
}

// What to multiply damage from my attack by (see IsMyAttack); a pet or totem goes by its owner
static float DamageDone(Unit* attacker)
{
    Player* player = attacker->GetCharmerOrOwnerPlayerOrPlayerItself();
    if (IsMe(player) && player->getClass() == CLASS_MAGE)
        return MAGE_DAMAGE;
    return IsMyCaster(player) && !State(player).enhancement ? CASTER_DAMAGE : DAMAGE_DONE;
}

// Damage per second of a spell, for its tooltip in my interface (IztievUI/Defense.lua asks for it by addon message).
// One enemy, before its armor and resistances; the average roll, crits included. The core's own functions add spell and
// attack power, talents, gear and buffs; they want a victim, which is the caster itself, and only read from it. What
// the core does in code of its own for single spells is repeated here where it depends on the caster alone. Procs
// (Ignite) and cooldowns are left out. A spell this can't work out has no damage in the answer, and gets no lines.
class SpellDps
{
public:
    float main = 0.0f;    // damage per second without the periodic part
    float whole = 0.0f;   // with it; the same as main if the spell has none

    SpellDps(Player* player, SpellInfo const* spell) : me(player)
    {
        combo = me->GetComboPoints() ? me->GetComboPoints() : 5; // a finishing move shows its full strength until there are points

        Damage damage = Of(spell, 0);
        float time = Seconds(spell);
        if (unknown || time <= 0.0f)
            return;

        // Channels do nothing else meanwhile, so their ticks are their damage. Bladestorm is one in all but name.
        constexpr uint32 BLADESTORM = 46924;
        if (spell->IsChanneled() || spell->Id == BLADESTORM)
        {
            damage.direct += damage.periodic;
            damage.periodic = 0.0f;
        }

        main = damage.direct * DamageDone(me) / time;
        whole = (damage.direct + damage.periodic) * DamageDone(me) / time;
    }

private:
    struct Damage { float direct = 0.0f, periodic = 0.0f; };

    Player* me;
    uint8 combo;
    bool unknown = false;

    // SpellEffectInfo::CalcValue with the average roll
    float Value(SpellInfo const* spell, uint8 i) const
    {
        SpellEffectInfo const& effect = spell->Effects[i];
        float value = effect.BasePoints;
        if (effect.RealPointsPerLevel != 0.0f)
        {
            int32 level = me->GetLevel();
            if (spell->MaxLevel > 0)
                level = std::min(level, int32(spell->MaxLevel));
            level = std::max(level, int32(spell->BaseLevel)) - int32(std::max(spell->BaseLevel, spell->SpellLevel));
            value += int32(level * effect.RealPointsPerLevel);
        }
        if (effect.DieSides)
            value += (1 + effect.DieSides) / 2.0f;
        if (spell->NeedsComboPoints())
            value += effect.PointsPerComboPoint * combo;
        return me->ApplyEffectModifiers(spell, i, value);
    }

    float Bonus(SpellInfo const* spell, uint8 i, float damage, DamageEffectType type) const
    {
        return me->SpellDamageBonusDone(me, spell, uint32(std::max(0.0f, damage) + 0.5f), type, i);
    }

    // Shield block value, less above the soft cap and none above the hard one, each per level
    float Block(float soft, float hard) const
    {
        Unit const* unit = me; // Player hides the function
        return unit->GetShieldBlockValue(uint32(me->GetLevel() * soft), uint32(me->GetLevel() * hard));
    }

    float AttackPower(WeaponAttackType type = BASE_ATTACK) const { return me->GetTotalAttackPowerValue(type); }

    // As in the constructor of Spell
    static WeaponAttackType AttackType(SpellInfo const* spell)
    {
        if (spell->DmgClass == SPELL_DAMAGE_CLASS_MELEE)
            return spell->HasAttribute(SPELL_ATTR3_REQUIRES_OFF_HAND_WEAPON) ? OFF_ATTACK : BASE_ATTACK;
        if (spell->DmgClass == SPELL_DAMAGE_CLASS_RANGED)
            return spell->IsRangedWeaponSpell() ? RANGED_ATTACK : BASE_ATTACK;
        return spell->IsAutoRepeatRangedSpell() ? RANGED_ATTACK : BASE_ATTACK;
    }

    SpellSchoolMask School(SpellInfo const* spell, WeaponAttackType type) const
    {
        if (type == RANGED_ATTACK && (me->IsClass(CLASS_PRIEST, CLASS_CONTEXT_WAND_SCHOOL)
            || me->IsClass(CLASS_MAGE, CLASS_CONTEXT_WAND_SCHOOL) || me->IsClass(CLASS_WARLOCK, CLASS_CONTEXT_WAND_SCHOOL)))
            if (Item* wand = me->GetWeaponForAttack(RANGED_ATTACK); wand && wand->GetTemplate()->SubClass == ITEM_SUBCLASS_WEAPON_WAND)
                return SpellSchoolMask(1 << wand->GetTemplate()->Damage[0].DamageType);
        return spell->GetSchoolMask();
    }

    float WithCrits(SpellInfo const* spell, float damage, float chance) const
    {
        chance = std::clamp(chance, 0.0f, 100.0f) / 100.0f;
        // In large numbers, since the core rounds
        float const crit = Unit::SpellCriticalDamageBonus(me, spell, 100000, nullptr) / 100000.0f;
        return damage * (1.0f + chance * (crit - 1.0f));
    }

    static bool IsWeapon(SpellEffectInfo const& effect)
    {
        return effect.Effect == SPELL_EFFECT_WEAPON_DAMAGE || effect.Effect == SPELL_EFFECT_WEAPON_DAMAGE_NOSCHOOL
            || effect.Effect == SPELL_EFFECT_NORMALIZED_WEAPON_DMG || effect.Effect == SPELL_EFFECT_WEAPON_PERCENT_DAMAGE;
    }

    static bool OnMyself(SpellEffectInfo const& effect) { return effect.TargetA.GetTarget() == TARGET_UNIT_CASTER; }

    // One hit, and all ticks of what it leaves behind
    Damage Of(SpellInfo const* spell, int depth)
    {
        Damage damage;
        WeaponAttackType const type = AttackType(spell);
        SpellSchoolMask const school = School(spell, type);
        bool weapon = false;

        for (uint8 i = 0; i < MAX_SPELL_EFFECTS; ++i)
        {
            SpellEffectInfo const& effect = spell->Effects[i];
            if (IsWeapon(effect))
                weapon = true;
            else if (effect.Effect == SPELL_EFFECT_SCHOOL_DAMAGE && !OnMyself(effect))
                damage.direct += Bonus(spell, i, SchoolDamage(spell, i), SPELL_DIRECT_DAMAGE);
            else if (effect.Effect == SPELL_EFFECT_HEALTH_LEECH)
                damage.direct += Bonus(spell, i, Value(spell, i), SPELL_DIRECT_DAMAGE);
        }

        // 12809: Concussion Blow, a script sets its damage
        if (spell->Id == 12809)
            damage.direct = AttackPower() * Value(spell, EFFECT_2) / 100.0f;

        if (weapon)
            damage.direct += WeaponDamage(spell, type, school);
        damage.direct = WithCrits(spell, damage.direct, me->SpellDoneCritChance(me, spell, school, type, false));

        for (uint8 i = 0; i < MAX_SPELL_EFFECTS; ++i)
        {
            SpellEffectInfo const& effect = spell->Effects[i];
            if (effect.Effect == SPELL_EFFECT_TRIGGER_SPELL || effect.Effect == SPELL_EFFECT_TRIGGER_MISSILE)
            {
                Damage const more = Triggered(effect.TriggerSpell, depth);
                damage.direct += more.direct;
                damage.periodic += more.periodic;
            }
            else if (effect.IsAura())
                damage.periodic += Ticks(spell, i, depth);
        }

        return damage;
    }

    Damage Triggered(uint32 id, int depth)
    {
        SpellInfo const* spell = id && depth < 2 ? sSpellMgr->GetSpellInfo(id) : nullptr;
        return spell ? Of(spell, depth + 1) : Damage();
    }

    // Spell::EffectSchoolDMG, up to spell power
    float SchoolDamage(SpellInfo const* spell, uint8 i)
    {
        float damage = Value(spell, i);
        flag96 const& flags = spell->SpellFamilyFlags;

        switch (spell->SpellFamilyName)
        {
            case SPELLFAMILY_WARRIOR:
                if ((flags[1] & 0x200) && spell->GetCategory() == 1209) // Shield Slam
                {
                    float const limit = me->HasAura(2565) ? 2.0f : 1.0f; // Shield Block
                    damage += me->ApplyEffectModifiers(spell, i, Block(24.5f * limit, 34.5f * limit));
                }
                else if ((flags[1] & 0x100) || HasScript(spell, "spell_warr_bloodthirst") || HasScript(spell, "era_bloodthirst_vanilla"))
                    damage *= AttackPower() / 100.0f; // Victory Rush, Bloodthirst
                else if (spell->Id == 46968) // Shockwave
                    damage += AttackPower() * std::max(0.0f, Value(spell, EFFECT_2)) / 100.0f;
                break;
            case SPELLFAMILY_WARLOCK:
                // Conflagrate does a share of the Immolate that is on the enemy
                if (spell->TargetAuraState == AURA_STATE_CONFLAGRATE && spell->Effects[EFFECT_1].Effect)
                    unknown = true;
                break;
            case SPELLFAMILY_DRUID:
                if ((flags[0] & 0x800000) && spell->SpellVisual[0] == 6587) // Ferocious Bite
                {
                    damage += std::min<float>(30.0f, me->GetPower(POWER_ENERGY)) * (AttackPower() / 410.0f + spell->Effects[i].DamageMultiplier);
                    damage += AttackPower() * combo * 0.07f;
                }
                break;
            case SPELLFAMILY_ROGUE:
                if (flags[1] & 0x8) // Envenom: by the doses of poison on the enemy
                    unknown = true;
                else if (flags[0] & 0x20000) // Eviscerate
                    damage += AttackPower() * combo * 0.07f + (me->HasAura(37169) ? combo * 40.0f : 0.0f);
                break;
            case SPELLFAMILY_HUNTER:
                if (flags[1] & 0x1) // Steady Shot
                {
                    for (uint8 k = 0; k < MAX_ITEM_PROTO_DAMAGES; ++k)
                        damage += (me->GetWeaponDamageRange(RANGED_ATTACK, MINDAMAGE, k) + me->GetWeaponDamageRange(RANGED_ATTACK, MAXDAMAGE, k)) / 2.0f;
                    damage += me->GetAmmoDPS() * me->GetAttackTime(RANGED_ATTACK) / 1000.0f;
                }
                break;
            case SPELLFAMILY_PALADIN:
                if (flags[1] & 0x40000) // Hammer of the Righteous
                    damage += Value(spell, EFFECT_2) * Weapon(BASE_ATTACK, false, false) * 1000.0f / me->GetAttackTime(BASE_ATTACK);
                else if (flags[1] & 0x100000) // Shield of Righteousness
                    damage += (Block(29.5f, 34.5f) + (me->GetAuraEffect(64882, EFFECT_0) ? 225.0f : 0.0f)) * Value(spell, EFFECT_1) / 100.0f;
                break;
            default:
                break;
        }
        return damage;
    }

    static bool HasScript(SpellInfo const* spell, std::string_view name)
    {
        auto const bounds = sObjectMgr->GetSpellScriptsBounds(spell->Id);
        return std::any_of(bounds.first, bounds.second, [name](auto const& script) { return sObjectMgr->GetScriptName(script.second) == name; });
    }

    // Unit::CalculateDamage with the average roll
    float Weapon(WeaponAttackType type, bool normalized, bool addTotalPct) const
    {
        float sum = 0.0f;
        for (uint8 k = 0; k < MAX_ITEM_PROTO_DAMAGES; ++k)
        {
            float low = 0.0f, high = 0.0f;
            me->CalculateMinMaxDamage(type, normalized, addTotalPct, low, high, k);
            sum += (std::max(0.0f, low) + std::max(0.0f, high)) / 2.0f;
        }
        return sum;
    }

    // Spell::EffectWeaponDmg
    float WeaponDamage(SpellInfo const* spell, WeaponAttackType type, SpellSchoolMask school) const
    {
        flag96 const& flags = spell->SpellFamilyFlags;
        float total = 100.0f, percent = 100.0f, fixed = 0.0f, bonus = 0.0f;
        bool normalized = spell->Id == 53385; // Divine Storm

        for (uint8 i = 0; i < MAX_SPELL_EFFECTS; ++i)
        {
            SpellEffectInfo const& effect = spell->Effects[i];
            if (!IsWeapon(effect))
                continue;
            if (effect.Effect == SPELL_EFFECT_WEAPON_PERCENT_DAMAGE)
                percent *= Value(spell, i) / 100.0f;
            else
                fixed += Value(spell, i);
            normalized |= effect.Effect == SPELL_EFFECT_NORMALIZED_WEAPON_DMG;
        }

        switch (spell->SpellFamilyName)
        {
            case SPELLFAMILY_ROGUE: // Fan of Knives, Hemorrhage, Ghostly Strike: more with daggers
                if ((flags[1] & 0x40000) || (flags[0] & 0x6000000))
                    if (Item* item = me->GetWeaponForAttack(type, true); item && item->GetTemplate()->SubClass == ITEM_SUBCLASS_WEAPON_DAGGER)
                        total *= 1.5f;
                break;
            case SPELLFAMILY_PALADIN:
                if (spell->Id == 20467) // Judgement of Command
                    bonus = 0.08f * AttackPower() + 0.13f * me->SpellBaseDamageBonusDone(spell->GetSchoolMask());
                break;
            case SPELLFAMILY_SHAMAN: // Lava Lash with Flametongue, in the core and once more in its script
                if (me->GetAuraEffect(SPELL_AURA_DUMMY, SPELLFAMILY_SHAMAN, 688, EFFECT_0))
                    total *= 1.25f;
                if (HasScript(spell, "spell_sha_lava_lash") && me->GetAuraEffect(SPELL_AURA_DUMMY, SPELLFAMILY_SHAMAN, 0x200000, 0, 0))
                    for (uint8 i = 0; i < MAX_SPELL_EFFECTS; ++i)
                        if (spell->Effects[i].Effect == SPELL_EFFECT_DUMMY)
                            total *= 1.0f + Value(spell, i) / 100.0f;
                break;
            case SPELLFAMILY_HUNTER:
                if (flags[1] & 0x800000) // Kill Shot
                    bonus = 0.4f * AttackPower(RANGED_ATTACK);
                break;
            case SPELLFAMILY_DEATHKNIGHT:
                if (flags[0] & 0x1) // Plague Strike and its glyph
                {
                    if (AuraEffect const* glyph = me->GetAuraEffect(58657, EFFECT_0))
                        total *= 1.0f + glyph->GetAmount() / 100.0f;
                }
                else if (flags[0] & 0x10) // Death Strike and its glyph
                {
                    if (AuraEffect const* glyph = me->GetAuraEffect(59336, EFFECT_0))
                        total *= 1.0f + std::min<int32>(me->GetPower(POWER_RUNIC_POWER), glyph->GetSpellInfo()->Effects[EFFECT_1].CalcValue()) / 100.0f;
                }
                else if (flags[1] & 0x20000000) // Rune Strike
                    bonus = 0.15f * AttackPower();
                break;
            default:
                break;
        }

        bool const physical = school & SPELL_SCHOOL_MASK_NORMAL;
        float offHand = 1.0f; // what is left of the off hand's penalty for spells that aren't physical
        if (!physical && type == OFF_ATTACK)
            offHand = 0.5f * me->GetTotalAuraMultiplier(SPELL_AURA_MOD_OFFHAND_DAMAGE_PCT, [this](AuraEffect const* aura)
            {
                return me->CheckAttackFitToAuraRequirement(OFF_ATTACK, aura);
            });
        if (type == OFF_ATTACK && spell->SpellFamilyName == SPELLFAMILY_DEATHKNIGHT)
            fixed *= 2.0f;

        UnitMods const mod = type == OFF_ATTACK ? UNIT_MOD_DAMAGE_OFFHAND : type == RANGED_ATTACK ? UNIT_MOD_DAMAGE_RANGED : UNIT_MOD_DAMAGE_MAINHAND;
        float const share = physical ? me->GetPctModifierValue(mod, TOTAL_PCT) : offHand;
        float const damage = ((Weapon(type, normalized, physical) * offHand + fixed * share) * percent / 100.0f + bonus * share) * total / 100.0f;
        return me->MeleeDamageBonusDone(me, uint32(std::max(0.0f, damage) + 0.5f), type, spell, school);
    }

    // All ticks of an aura. Haste makes some shorter and faster alike, so it doesn't change their number.
    float Ticks(SpellInfo const* spell, uint8 i, int depth)
    {
        SpellEffectInfo const& effect = spell->Effects[i];
        AuraType const aura = AuraType(effect.ApplyAuraName);

        // Living Bomb: the explosion at the end
        if (aura == SPELL_AURA_DUMMY && spell->SpellFamilyName == SPELLFAMILY_MAGE && (spell->SpellFamilyFlags[1] & 0x20000))
            return Triggered(uint32(effect.CalcValue()), depth).direct;

        bool const damages = (aura == SPELL_AURA_PERIODIC_DAMAGE || aura == SPELL_AURA_PERIODIC_LEECH) && !OnMyself(effect);
        if (!damages && aura != SPELL_AURA_PERIODIC_TRIGGER_SPELL)
            return 0.0f;

        int32 every = effect.Amplitude;
        if (every <= 0)
            every = 1000;
        me->ApplySpellMod(spell->Id, SPELLMOD_ACTIVATION_TIME, every);
        int32 const lasts = Duration(spell);
        if (lasts <= 0 || every <= 0)
            return 0.0f;
        int32 const count = lasts / every + (spell->HasAttribute(SPELL_ATTR5_EXTRA_INITIAL_PERIOD) ? 1 : 0);

        if (!damages)
        {
            Damage const each = Triggered(effect.TriggerSpell, depth);
            return count * (each.direct + each.periodic);
        }

        float tick = Bonus(spell, i, Value(spell, i), DOT);
        if (HasScript(spell, "spell_warr_rend"))
        {
            float hit = 0.0f;
            for (uint8 k = 0; k < MAX_ITEM_PROTO_DAMAGES; ++k)
                hit += (me->GetWeaponDamageRange(BASE_ATTACK, MINDAMAGE, k) + me->GetWeaponDamageRange(BASE_ATTACK, MAXDAMAGE, k)) / 2.0f;
            tick += me->ApplyEffectModifiers(spell, i, (hit + AttackPower() * me->GetAttackTime(BASE_ATTACK) / 14000.0f) * 0.2f);
        }
        else if (HasScript(spell, "spell_dru_rip"))
        {
            for (uint32 idol : { 34241, 60774 }) // Idol of Feral Shadows, Idol of Worship
                if (AuraEffect const* bonus = me->GetAuraEffect(idol, EFFECT_0))
                {
                    tick += combo * bonus->GetAmount();
                    break;
                }
            tick += AttackPower() * combo / 100.0f;
        }
        else if (HasScript(spell, "spell_rog_rupture"))
        {
            constexpr float PER_COMBO[] = { 0.0f, 0.015f, 0.024f, 0.03f, 0.03428571f, 0.0375f };
            tick += AttackPower() * PER_COMBO[std::min<uint8>(combo, 5)];
        }
        return count * WithCrits(spell, tick, TickCrit(spell));
    }

    // AuraEffect::CalcPeriodicCritChance: ticks crit only with a talent or a set for it, and Rupture's
    float TickCrit(SpellInfo const* spell) const
    {
        Unit::AuraEffectList const& auras = me->GetAuraEffectsByType(SPELL_AURA_ABILITY_PERIODIC_CRIT);
        bool const crits = std::any_of(auras.begin(), auras.end(), [spell](AuraEffect const* aura) { return aura->IsAffectedOnSpell(spell); })
            || (spell->SpellFamilyName == SPELLFAMILY_ROGUE && (spell->SpellFamilyFlags[0] & 0x100000));
        return crits ? me->SpellDoneCritChance(nullptr, spell, spell->GetSchoolMask(),
            spell->DmgClass == SPELL_DAMAGE_CLASS_RANGED ? RANGED_ATTACK : BASE_ATTACK, true) : 0.0f;
    }

    // Before haste
    int32 Duration(SpellInfo const* spell) const
    {
        int32 lasts = spell->GetDuration();
        if (lasts > 0 && spell->NeedsComboPoints())
            lasts += (spell->GetMaxDuration() - lasts) * std::min<int32>(combo, 5) / 5;
        if (lasts > 0)
            me->ApplySpellMod(spell->Id, SPELLMOD_DURATION, lasts);
        return lasts;
    }

    // What the spell takes of my time
    float Seconds(SpellInfo const* spell) const
    {
        if (spell->HasAttribute(SPELL_ATTR0_ON_NEXT_SWING) || spell->HasAttribute(SPELL_ATTR0_ON_NEXT_SWING_NO_DAMAGE))
            return me->GetAttackTime(BASE_ATTACK) / 1000.0f;
        if (spell->IsAutoRepeatRangedSpell())
            return me->GetAttackTime(RANGED_ATTACK) / 1000.0f;

        float const haste = me->GetFloatValue(UNIT_MOD_CAST_SPEED);
        float time = spell->CalcCastTime(me);
        if (spell->IsChanneled() || spell->Id == 46924)
        {
            float lasts = Duration(spell);
            if (me->HasAuraTypeWithAffectMask(SPELL_AURA_PERIODIC_HASTE, spell) || spell->HasAttribute(SPELL_ATTR5_SPELL_HASTE_AFFECTS_PERIODIC))
                lasts *= haste;
            time += std::max(0.0f, lasts);
        }

        // Spell::TriggerGlobalCooldown
        int32 global = spell->StartRecoveryTime;
        if (global >= 1000 && global <= 1500)
        {
            me->ApplySpellMod(spell->Id, SPELLMOD_GLOBAL_COOLDOWN, global);
            if (spell->StartRecoveryCategory == 133 && spell->StartRecoveryTime == 1500 && spell->DmgClass != SPELL_DAMAGE_CLASS_MELEE
                && spell->DmgClass != SPELL_DAMAGE_CLASS_RANGED && !spell->HasAttribute(SPELL_ATTR0_USES_RANGED_SLOT)
                && !spell->HasAttribute(SPELL_ATTR0_IS_ABILITY))
                global = int32(global * haste);
            global = std::clamp(global, 1000, 1500);
        }
        return std::max(time, float(global)) / 1000.0f;
    }
};

// "IZTDPS\tQ <spell>" from my interface is answered with "IZTDPS\tR <spell> <main> <whole>". An addon message to myself is
// the client's way to talk to the server; the question comes back to the client as well, hence the letters.
static void AnswerSpellDps(Player* player, std::string const& message)
{
    constexpr std::string_view QUESTION = "IZTDPS\tQ ";
    if (message.compare(0, QUESTION.size(), QUESTION) != 0 || !IsMe(player))
        return;

    uint32 const id = uint32(std::strtoul(message.c_str() + QUESTION.size(), nullptr, 10));
    SpellInfo const* spell = sSpellMgr->GetSpellInfo(id);
    if (!spell || !player->HasSpell(id))
        return;

    SpellDps const dps(player, spell);
    player->Whisper(Acore::StringFormat("IZTDPS\tR {} {:.1f} {:.1f}", id, dps.main, dps.whole), LANG_ADDON, player);
}

class DoubleDamageUnitScript : public UnitScript
{
public:
    DoubleDamageUnitScript() : UnitScript("DoubleDamageUnitScript", true, {
        UNITHOOK_ON_DAMAGE,
        UNITHOOK_MODIFY_MELEE_DAMAGE,
        UNITHOOK_MODIFY_SPELL_DAMAGE_TAKEN,
        UNITHOOK_MODIFY_PERIODIC_DAMAGE_AURAS_TICK,
        UNITHOOK_MODIFY_HEAL_RECEIVED,
        UNITHOOK_ON_BEFORE_ROLL_MELEE_OUTCOME_AGAINST,
        UNITHOOK_ON_AURA_APPLY
    }) { }

    // For flasks and elixirs that an alchemist can make, the core has just written two hours over what I gave.
    // While a character loads, its buffs have what was left of them.
    void OnAuraApply(Unit* unit, Aura* aura) override
    {
        if (aura->GetMaxDuration() <= 0 || aura->GetMaxDuration() >= LONG_BUFF || !IsLongBuff(unit, aura->GetId()))
            return;

        Player const* player = unit->ToPlayer();
        if (!player || player->GetSession()->PlayerLoading())
            return;

        aura->SetMaxDuration(LONG_BUFF);
        aura->SetDuration(LONG_BUFF);
    }

    // Damage to me: reduced at the very end, after armor, block and absorbs
    void OnDamage(Unit* attacker, Unit* victim, uint32& damage) override
    {
        if (!damage || attacker == victim || !IsMe(victim))
            return;

        uint32 const original = damage;
        damage = uint32(original * DAMAGE_TAKEN);

        // Rage is based on damage before armor. The core gives part of it for the damage taken, the rest is added here
        float const beforeArmor = original / std::max(ArmorPasses(attacker, victim), 0.01f);
        float const missing = beforeArmor * RAGE_TAKEN - damage;
        if (missing > 0.0f && victim->HasActivePowerType(POWER_RAGE))
            victim->RewardRage(uint32(missing), 0, false);
    }

    // Healing on me and healing I do. The core passes the two units in a different order: (target,
    // healer) for periodic healing, (healer, target) for direct healing.
    void ModifyHealReceived(Unit* first, Unit* second, uint32& heal, SpellInfo const* spellInfo) override
    {
        if (spellInfo && spellInfo->Id == SELF_HEAL_SPELL && first == second && HasSelfHeal(first))
        {
            bool& tick = State(first->ToPlayer()).selfHealTick;
            heal = std::max(1u, uint32(first->GetMaxHealth() * (tick ? SELF_HEAL_TICK : SELF_HEAL_NOW)));
            tick = false;
            return;
        }

        Unit* me = MyCharacter(first, second);
        if (!me)
            return;

        bool& tick = State(me->ToPlayer()).healTick;
        Unit* target = tick ? first : second;
        tick = false;
        heal = uint32(heal * (target && IsMe(target->GetCharmerOrOwnerPlayerOrPlayerItself()) ? HEAL_TAKEN : HEAL_DONE));
    }

    // My damage
    void ModifyMeleeDamage(Unit* target, Unit* attacker, uint32& damage) override
    {
        if (IsMyAttack(attacker, target))
            damage = uint32(damage * DamageDone(attacker));
        else if (IsHostileHitOnMe(attacker, target, nullptr))
            damage = uint32(damage * ArmorFactor(attacker, target,
                Unit::IsDamageReducedByArmor(attacker ? attacker->GetMeleeDamageSchoolMask() : SPELL_SCHOOL_MASK_NORMAL)));
    }

    // Every plain melee attack, whether it hits or not
    void OnBeforeRollMeleeOutcomeAgainst(Unit const* attacker, Unit const* victim, WeaponAttackType attType,
        int32& /*attackerMaxSkill*/, int32& /*victimMaxSkill*/, int32& /*attackerSkill*/, int32& /*victimSkill*/,
        int32& /*crit*/, int32& /*miss*/, int32& /*dodge*/, int32& /*parry*/, int32& /*block*/) override
    {
        RaiseCombatSkill(const_cast<Unit*>(attacker), const_cast<Unit*>(victim), attType);
    }

    void ModifySpellDamageTaken(Unit* target, Unit* attacker, int32& damage, SpellInfo const* spellInfo) override
    {
        // Shots and abilities done with a weapon
        if (spellInfo->DmgClass == SPELL_DAMAGE_CLASS_RANGED || spellInfo->IsAutoRepeatRangedSpell())
            RaiseCombatSkill(attacker, target, RANGED_ATTACK);
        else if (spellInfo->DmgClass == SPELL_DAMAGE_CLASS_MELEE)
            RaiseCombatSkill(attacker, target,
                spellInfo->HasAttribute(SPELL_ATTR3_REQUIRES_OFF_HAND_WEAPON) ? OFF_ATTACK : BASE_ATTACK);

        if (damage > 0 && IsMyAttack(attacker, target))
            damage = int32(damage * DamageDone(attacker));
        else if (damage > 0 && IsHostileHitOnMe(attacker, target, spellInfo))
            damage = int32(damage * ArmorFactor(attacker, target,
                Unit::IsDamageReducedByArmor(spellInfo->GetSchoolMask(), spellInfo)
                && !spellInfo->HasAttribute(SPELL_ATTR4_IGNORE_DAMAGE_TAKEN_MODIFIERS)));
    }

    void ModifyPeriodicDamageAurasTick(Unit* target, Unit* attacker, uint32& damage, SpellInfo const* spellInfo) override
    {
        // The core calls this for healing ticks too, right before ModifyHealReceived
        if (spellInfo && spellInfo->Id == SELF_HEAL_SPELL && target == attacker && HasSelfHeal(target))
        {
            State(target->ToPlayer()).selfHealTick = true;
            return;
        }

        if (spellInfo && (spellInfo->HasAura(SPELL_AURA_PERIODIC_HEAL) || spellInfo->HasAura(SPELL_AURA_OBS_MOD_HEALTH))
            && !IsMyAttack(attacker, target) && !IsHostileHitOnMe(attacker, target, spellInfo))
        {
            if (Unit* me = MyCharacter(target, attacker))
                State(me->ToPlayer()).healTick = true;
            return;
        }

        if (IsMyAttack(attacker, target))
            damage = uint32(damage * DamageDone(attacker));
        else if (IsHostileHitOnMe(attacker, target, spellInfo))
            damage = uint32(damage * ArmorFactor(attacker, target,
                Unit::IsDamageReducedByArmor(spellInfo->GetSchoolMask(), spellInfo)));
    }
};

class DoubleDamagePlayerScript : public PlayerScript
{
public:
    DoubleDamagePlayerScript() : PlayerScript("DoubleDamagePlayerScript", {
        PLAYERHOOK_ON_LOAD_FROM_DB,
        PLAYERHOOK_ON_LOGIN,
        PLAYERHOOK_ON_LEARN_SPELL,
        PLAYERHOOK_ON_LOOT_ITEM,
        PLAYERHOOK_ON_CREATE_ITEM,
        PLAYERHOOK_ON_QUEST_REWARD_ITEM,
        PLAYERHOOK_ON_GROUP_ROLL_REWARD_ITEM,
        PLAYERHOOK_ON_UPDATE,
        PLAYERHOOK_ON_AFTER_UPDATE_MAX_HEALTH,
        PLAYERHOOK_ON_AFTER_UPDATE_MAX_POWER,
        PLAYERHOOK_ON_BEFORE_LOOT_MONEY,
        PLAYERHOOK_ON_MONEY_CHANGED,
        PLAYERHOOK_CAN_SELL_ITEM,
        PLAYERHOOK_ON_GIVE_EXP,
        PLAYERHOOK_ON_REWARD_KILL_REWARDER,
        PLAYERHOOK_ON_BEFORE_GET_LEVEL_FOR_XP_GAIN,
        PLAYERHOOK_ON_QUEST_COMPUTE_EXP,
        PLAYERHOOK_ON_GIVE_REPUTATION,
        PLAYERHOOK_ON_REPUTATION_CHANGE,
        PLAYERHOOK_ON_BEFORE_UPDATE_SKILL,
        PLAYERHOOK_ON_UPDATE_FISHING_SKILL,
        PLAYERHOOK_ON_UPDATE_GATHERING_SKILL,
        PLAYERHOOK_ON_UPDATE_CRAFTING_SKILL,
        PLAYERHOOK_ON_PLAYER_RESURRECT,
        PLAYERHOOK_ON_PLAYER_COMPLETE_QUEST,
        PLAYERHOOK_ON_AFTER_SPEC_SLOT_CHANGED,
        PLAYERHOOK_ON_AFTER_UPDATE_ATTACK_POWER_AND_DAMAGE,
        PLAYERHOOK_ON_BEFORE_SEND_CHAT_MESSAGE,
        PLAYERHOOK_CAN_APPLY_ENCHANTMENT
    }) { }

    // Oils, stones, poisons and lures: called just before the core reads how long the enchantment lasts. Only a new one
    // has exactly the time the core gives; what is left of an older one comes by here too, at login and when equipped.
    bool OnPlayerCanApplyEnchantment(Player* player, Item* item, EnchantmentSlot slot, bool apply, bool applyDuration, bool /*ignoreCondition*/) override
    {
        static constexpr uint32 NEW[] = { 5 * MINUTE, 10 * MINUTE, 30 * MINUTE, HOUR };

        if (CONSUMABLE_HOURS && apply && applyDuration && slot == TEMP_ENCHANTMENT_SLOT && IsMe(player)
            && longEnchants.contains(item->GetEnchantmentId(slot)))
        {
            uint32 const left = item->GetEnchantmentDuration(slot);
            if (std::any_of(std::begin(NEW), std::end(NEW), [left](uint32 seconds) { return left == seconds * IN_MILLISECONDS; }))
                item->SetEnchantmentDuration(slot, LONG_BUFF, player);
        }
        return true;
    }

    void OnPlayerBeforeSendChatMessage(Player* player, uint32& /*type*/, uint32& lang, std::string& message) override
    {
        if (lang == LANG_ADDON)
            AnswerSpellDps(player, message);
    }

    // The self-heal, the threat switch and the taunt are taught at each load and never saved: the core
    // deletes saved spells of another class. It has to be this hook: it comes before the action bars
    // load, and they drop buttons of unknown spells. addSpell and not learnSpell, which would teach a talent to one spec only.
    void OnPlayerLoadFromDB(Player* player) override
    {
        if (HasSelfHeal(player))
            player->addSpell(SELF_HEAL_SPELL, SPEC_MASK_ALL, true, true);

        if (THREAT_SWITCH && IsMe(player))
            player->addSpell(THREAT_SWITCH, SPEC_MASK_ALL, true, true);

        if (SHAMAN_TAUNT && IsMe(player) && player->getClass() == CLASS_SHAMAN)
            player->addSpell(SHAMAN_TAUNT, SPEC_MASK_ALL, true, true);

        if (IsMe(player) && player->getClass() == CLASS_SHAMAN)
            for (uint32 spell : SHAMAN_TOTEM_SPELLS)
                player->addSpell(spell, SPEC_MASK_ALL, true, true);

        AddRacials(player);
    }

    // Any profession rank, from a trainer, a book or a quest. The rest comes at the next update: the client is told
    // of this rank only after this hook, and must hear of the higher ones later.
    void OnPlayerLearnSpell(Player* player, uint32 spellId) override
    {
        if (!PROFESSIONS_AT_ONCE || completingProfession || !IsMe(player))
            return;

        if (SpellLearnSkillNode const* rank = sSpellMgr->GetSpellLearnSkill(spellId); rank && IsProfessionSkill(rank->skill))
            State(player).newRanks.push_back(spellId);
    }

    // Bonuses at each login; they aren't saved to the character
    void OnPlayerLogin(Player* player) override
    {
        if (!IsMe(player))
            return;

        if (ALWAYS_HIT)
            for (CombatRating rating : { CR_HIT_MELEE, CR_HIT_RANGED, CR_HIT_SPELL, CR_EXPERTISE })
                player->ApplyRatingMod(rating, 5000, true); // more than enough even at level 80

        if (STEADY_CASTING && IsMyCaster(player))
            for (uint32 effect : { SPELL_EFFECT_KNOCK_BACK, SPELL_EFFECT_KNOCK_BACK_DEST })
                player->ApplySpellImmune(0, IMMUNITY_EFFECT, effect, true);

        State(player).honorToday = player->GetUInt32Value(PLAYER_FIELD_TODAY_CONTRIBUTION);
        ResistControl(player);
        ApplyBonuses(player);
        ApplyRacialSkills(player);
        FillBagSlots(player);
        FixEraSpec(player);
    }

    void OnPlayerAfterSpecSlotChanged(Player* player, uint8 slot) override
    {
        SwitchEraSpec(player, slot);
    }

    // Currency: only from these four sources. Not OnPlayerStoreNewItem, which also covers vendors and
    // refunds: buying and returning would then multiply badges.
    void OnPlayerLootItem(Player* player, Item* item, uint32 count, ObjectGuid /*lootguid*/) override
    {
        GiveExtraCurrency(player, item, count);

        // mod-junk-to-gold sells gray items in this same hook and pays the normal price itself. It comes
        // after this module, by folder name, so the item still exists here.
        if (item && item->GetTemplate()->Quality == ITEM_QUALITY_POOR)
            GiveExtraMoney(player, item->GetTemplate()->SellPrice * count, item->GetTemplate()->SellPrice * count);
    }

    void OnPlayerCreateItem(Player* player, Item* item, uint32 count) override
    {
        GiveExtraCurrency(player, item, count);
    }

    void OnPlayerQuestRewardItem(Player* player, Item* item, uint32 count) override
    {
        GiveExtraCurrency(player, item, count);
    }

    void OnPlayerGroupRollRewardItem(Player* player, Item* item, uint32 count, RollVote /*voteType*/, Roll* /*roll*/) override
    {
        GiveExtraCurrency(player, item, count);
    }

    void OnPlayerUpdate(Player* player, uint32 diff) override
    {
        if (!IsMe(player))
            return;

        for (uint32 rankSpell : std::exchange(State(player).newRanks, {}))
            CompleteProfession(player, rankSpell);

        ResistControl(player);
        KeepMount(player);
        ScaleThreat(player);
        CalmFireTotem(player);
        GiveExtraFromBattleground(player);

        uint32& timer = State(player).timer;
        timer += diff;
        if (timer < 1000)
            return;
        timer = 0;

        ApplyBonuses(player);
        GiveExtraHonor(player);
        AllowAllProfessions(player);
        FreeFromReagents(player);
        BreatheUnderWater(player);
        RegenWhileCasting(player);

        // Druids in a form too. Classes without mana have a maximum of 0.
        if (MANA_PER_SEC > 0 && player->IsAlive() && player->GetPower(POWER_MANA) < player->GetMaxPower(POWER_MANA))
            player->ModifyPower(POWER_MANA, int32(player->GetMaxPower(POWER_MANA) * MANA_PER_SEC));

        if (RAGE_PER_SEC > 0 && player->IsAlive() && player->IsInCombat() && player->HasActivePowerType(POWER_RAGE))
            player->ModifyPower(POWER_RAGE, RAGE_PER_SEC * 10); // the core stores rage x10
    }

    // Flat health bonuses and the missing stamina (see MissingStat)
    void OnPlayerAfterUpdateMaxHealth(Player* player, float& value) override
    {
        if (!IsMe(player))
            return;

        float const stamina = player->GetStat(STAT_STAMINA);
        float const extra = player->GetFlatModifierValue(UNIT_MOD_HEALTH, TOTAL_VALUE) * (FLAT_BUFF_MULT - 1.0f)
            + FromStat(stamina + MissingStat(player, STAT_STAMINA), 10.0f) - FromStat(stamina, 10.0f);
        value += extra * player->GetPctModifierValue(UNIT_MOD_HEALTH, TOTAL_PCT);
    }

    // The same for mana and intellect; here flat bonuses from gear and enchants count too
    void OnPlayerAfterUpdateMaxPower(Player* player, Powers& power, float& value) override
    {
        if (power != POWER_MANA || !IsMe(player) || player->GetCreatePowers(POWER_MANA) <= 0)
            return;

        float const intellect = player->GetStat(STAT_INTELLECT);
        float const flat = player->GetFlatModifierValue(UNIT_MOD_MANA, BASE_VALUE) * player->GetPctModifierValue(UNIT_MOD_MANA, BASE_PCT)
            + player->GetFlatModifierValue(UNIT_MOD_MANA, TOTAL_VALUE);
        value += (flat * (FLAT_BUFF_MULT - 1.0f)
            + FromStat(intellect + MissingStat(player, STAT_INTELLECT), 15.0f) - FromStat(intellect, 15.0f))
            * player->GetPctModifierValue(UNIT_MOD_MANA, TOTAL_PCT);
    }

    // Looted money: the core splits it evenly in the group, here only my share gets more.
    // loot->gold is left alone, or the bots would get more too. A bot may be the one looting.
    void OnPlayerBeforeLootMoney(Player* looter, Loot* loot) override
    {
        if (!loot->gold)
            return;

        // A mob's; chests and lockboxes have no level
        Creature* creature = looter->GetMap()->GetCreature(looter->GetLootGUID());
        uint32 const level = MONEY_MY_LEVEL && creature && loot == &creature->loot ? creature->GetLevel() : 0;
        auto const give = [level](Player* player, uint32 share)
        {
            GiveExtraMoney(player, share, MoneyAtMyLevel(MOB_MONEY, share, level, player->GetLevel(), MOB_MONEY_MOST));
        };

        Group* group = IsSharedLoot(looter) ? looter->GetGroup() : nullptr;
        if (!group)
        {
            give(looter, loot->gold);
            return;
        }

        uint32 near = 0;
        for (GroupReference* itr = group->GetFirstMember(); itr; itr = itr->next())
            if (Player* member = itr->GetSource(); member && looter->IsAtLootRewardDistance(member))
                ++near;

        if (!near)
            return;

        for (GroupReference* itr = group->GetFirstMember(); itr; itr = itr->next())
            if (Player* member = itr->GetSource(); member && looter->IsAtLootRewardDistance(member))
                give(member, loot->gold / near);
    }

    // Selling to a vendor: the core asks here first, then puts the item among those that can be bought back, then pays
    bool OnPlayerCanSellItem(Player* player, Item* item, Creature* /*creature*/) override
    {
        if (IsMe(player) && SellsForMore(item->GetTemplate()))
        {
            DoubleDamageState& state = State(player);
            state.selling = item->GetGUID();
            state.sellingItem = item->GetEntry();
            state.sellingAt = GameTime::GetGameTimeMS();
        }
        return true;
    }

    void OnPlayerMoneyChanged(Player* player, int32& amount) override
    {
        if (SELL_MULT <= 1.0f || !amount || !IsMe(player))
            return;

        DoubleDamageState& state = State(player);
        if (amount < 0) // perhaps an item bought back: what came from an auction counts as that again
        {
            for (uint32 slot = BUYBACK_SLOT_START; slot < BUYBACK_SLOT_END; ++slot)
                if (Item* item = player->GetItemFromBuyBackSlot(slot); item && BuybackPrice(player, slot) == uint32(-amount))
                    if (auto const itr = state.soldAuctionUnits.find(item->GetGUID()); itr != state.soldAuctionUnits.end())
                    {
                        AddAuctionUnits(item->GetEntry(), itr->second);
                        state.soldAuctionUnits.erase(itr);
                        return;
                    }
            return;
        }

        if (!state.sellingItem)
            return;

        uint32 const entry = std::exchange(state.sellingItem, 0);
        if (state.sellingAt != GameTime::GetGameTimeMS()) // that sale was refused
            return;

        // The sold item, or for a part of a stack its new copy: the newest one with this price
        Item* sold = nullptr;
        uint32 soldSlot = 0;
        for (uint32 slot = BUYBACK_SLOT_START; slot < BUYBACK_SLOT_END; ++slot)
        {
            Item* item = player->GetItemFromBuyBackSlot(slot);
            if (!item || item->GetEntry() != entry || BuybackPrice(player, slot) != uint32(amount))
                continue;
            if (!sold || item->GetGUID() == state.selling
                || (sold->GetGUID() != state.selling && item->GetGUID().GetCounter() > sold->GetGUID().GetCounter()))
            {
                sold = item;
                soldSlot = slot;
            }
        }
        if (!sold || !sold->GetCount())
            return;

        uint32 const count = sold->GetCount();
        uint32 const fromAuction = TakeAuctionUnits(entry, count);
        if (fromAuction)
            state.soldAuctionUnits[sold->GetGUID()] = fromAuction;

        double const more = double(amount) * (1.0 + (SELL_MULT - 1.0) * (count - fromAuction) / count);
        if (player->GetMoney() + more >= double(MAX_MONEY_AMOUNT))
            return;

        amount = int32(more);
        // Buying it back costs what was paid for it
        player->SetUInt32Value(PLAYER_FIELD_BUYBACK_PRICE_1 + soldSlot - BUYBACK_SLOT_START, uint32(amount));
    }

    // Quest money: computed as in Player::RewardQuest; money a quest charges (below 0) is left
    // alone. It has to be this hook: it is called only on turn-in, while
    // OnPlayerQuestComputeXP is also called each time a quest window opens.
    void OnPlayerCompleteQuest(Player* player, Quest const* quest) override
    {
        if (!IsMe(player))
            return;

        int32 money = quest->GetRewOrReqMoney(player->GetLevel());

        // As if of my level, but not what can be turned in again and again, or what the core has already
        // raised to my level (some quests have a table for it)
        double raise = 0.0;
        if (MONEY_MY_LEVEL && money > 0 && quest->GetQuestLevel() > 0 && !quest->IsRepeatable()
            && money == quest->GetRewOrReqMoney(0))
            raise = MoneyAtMyLevel(QUEST_MONEY, money, quest->GetQuestLevel(), player->GetLevel(), QUEST_MONEY_MOST) - money;

        if (player->GetLevel() >= sWorld->getIntConfig(CONFIG_MAX_PLAYER_LEVEL)
            || sScriptMgr->OnPlayerShouldBeRewardedWithMoneyInsteadOfExp(player))
            money += int32(quest->GetRewMoneyMaxLevel());

        if (money > 0)
            GiveExtraMoney(player, uint32(money), money + raise);
    }

    // Experience from kills and quests: the heirlooms' part is taken out again. Both hooks come after the core has
    // added it; the one for quests also when a quest window opens, so that it shows what I get. A hunter's pet
    // gets its share of the kill from what is left here.
    void OnPlayerGiveXP(Player* player, uint32& amount, Unit* victim, uint8 xpSource) override
    {
        if (xpSource == PlayerXPSource::XPSOURCE_EXPLORE)
            RaiseAreaXP(player, amount);
        if (xpSource != PlayerXPSource::XPSOURCE_KILL)
            return;

        RaiseKillXP(player, victim, amount);
        RemoveHeirloomXP(player, amount, SPELL_AURA_MOD_XP_PCT);
    }

    // Called for each player rewarded for a kill, just before the core's experience. For a mob that is gray for me
    // the core gives none, in a group either, and doesn't call OnPlayerGiveXP, so it is given here.
    void OnPlayerRewardKillRewarder(Player* player, KillRewarder* rewarder, bool /*isDungeon*/, float& rate) override
    {
        GiveGrayXP(player, rewarder, rate);
    }

    void OnPlayerBeforeGetLevelForXPGain(Player const* /*player*/, uint8& level) override
    {
        if (xpAsLevel)
            level = xpAsLevel;
    }

    void OnPlayerQuestComputeXP(Player* player, Quest const* quest, uint32& amount) override
    {
        RaiseQuestXP(player, quest, amount);
        RemoveHeirloomXP(player, amount, SPELL_AURA_MOD_XP_QUEST_PCT);
    }

    void OnPlayerGiveReputation(Player* player, int32 factionID, float& amount, ReputationSource /*source*/) override
    {
        if (amount <= 0.0f || !IsMe(player))
            return;

        amount *= REPUTATION;
        State(player).multipliedFaction = uint32(factionID); // OnPlayerReputationChange comes right after
    }

    // Battlegrounds give their reputation straight, without OnPlayerGiveReputation. The new rank is
    // already worked out here, so the rest is given separately, at the next update.
    bool OnPlayerReputationChange(Player* player, uint32 factionID, int32& standing, bool incremental) override
    {
        if (!incremental || !IsMe(player))
            return true;

        DoubleDamageState& state = State(player);
        if (state.multipliedFaction == factionID) // not cleared by others: related factions gain first
        {
            state.multipliedFaction = 0;
            return true;
        }
        if (!player->InBattleground())
            return true;

        auto const faction = std::find(std::begin(BG_FACTIONS), std::end(BG_FACTIONS), factionID);
        if (faction == std::end(BG_FACTIONS))
            return true;

        int32 const gain = standing - player->GetReputationMgr().GetReputation(factionID);
        if (gain > 0)
            state.bgReputation[faction - std::begin(BG_FACTIONS)] += int32(gain * (REPUTATION - 1.0f));
        return true;
    }

    // Weapon and defense skills (defense is in the same category). The core adds step itself
    // afterwards, so raise value by the rest, but not up to max: the core would see nothing to gain.
    void OnPlayerBeforeUpdateSkill(Player* player, uint32 skillId, uint32& value, uint32 max, uint32 step) override
    {
        if (!value || value >= max || !IsMe(player))
            return;

        SkillLineEntry const* skill = sSkillLineStore.LookupEntry(skillId);
        if (skill && (skill->categoryId == SKILL_CATEGORY_WEAPON || skillId == SKILL_DEFENSE))
            value += std::min<uint32>(step * (SKILL_MULT - 1), max - 1 - value);
    }

    // Fishing: a certain gain (1000 of 1000) for each catch, instead of the core's chance, which falls
    // as the skill grows. false = the core doesn't make its own attempt.
    bool OnPlayerUpdateFishingSkill(Player* player, int32 /*skill*/, int32 /*zoneSkill*/, int32 /*chance*/, int32 /*roll*/) override
    {
        if (!FISHING_ALWAYS || !IsMe(player))
            return true;

        player->UpdateSkillPro(SKILL_FISHING, 1000, sWorld->getIntConfig(CONFIG_SKILL_GAIN_GATHERING) * PROFESSION_SKILL);
        return false;
    }

    void OnPlayerResurrect(Player* player, float /*restorePercent*/, bool& applySickness) override
    {
        if (NO_SICKNESS && IsMe(player))
            applySickness = false;
    }

    // Herbs, ore, skins, locks
    void OnPlayerUpdateGatheringSkill(Player* player, uint32 skillId, uint32 current, uint32 gray, uint32 /*green*/, uint32 /*yellow*/, uint32& gain) override
    {
        if (IsMe(player))
            gain *= SkillPoints(skillId);

        bool const always = GATHER_GRAY && IsGatheringSkill(skillId);
        GainSkill(player, skillId, current, always ? current + 1 : gray, gain);
    }

    // Recipes, smelting, enchanting and disenchanting
    void OnPlayerUpdateCraftingSkill(Player* player, SkillLineAbilityEntry const* skill, uint32 current, uint32& gain) override
    {
        if (IsMe(player))
            gain *= SkillPoints(skill->SkillLine);
        GainSkill(player, skill->SkillLine, current, skill->TrivialSkillLineRankHigh, gain);

        // The core has just made its own try to discover a recipe; these are the other nine
        SpellInfo const* craft = IsMe(player) ? sSpellMgr->GetSpellInfo(skill->Spell) : nullptr;
        if (craft && craft->Mechanic == MECHANIC_DISCOVERY)
            for (uint32 i = 1; i < DISCOVERY_MULT; ++i)
                if (uint32 const recipe = GetSkillDiscoverySpell(skill->SkillLine, skill->Spell, player))
                {
                    player->learnSpell(recipe);
                    break;
                }
    }

    // Flat attack power bonuses
    void OnPlayerAfterUpdateAttackPowerAndDamage(Player* player, float& /*level*/, float& /*base*/, float& attPowerMod, float& /*mult*/, bool ranged) override
    {
        if (IsMe(player))
            attPowerMod += player->GetFlatModifierValue(ranged ? UNIT_MOD_ATTACK_POWER_RANGED : UNIT_MOD_ATTACK_POWER, TOTAL_VALUE)
                * (FLAT_BUFF_MULT - 1.0f);
    }

private:
    // Off in raids, back on when I leave. Several entries for one aura would add up, so only on a change.
    static void ResistControl(Player* player)
    {
        Map const* map = player->FindMap();
        bool const wanted = FREE_OF_CONTROL && map && !map->IsRaid();
        if (std::exchange(State(player).freeOfControl, wanted) == wanted)
            return;

        for (AuraType aura : BLOCKED_AURAS)
            player->ApplySpellImmune(AGAINST_ENEMIES, IMMUNITY_STATE, aura, wanted);
    }

    // Only while I ride: on foot, dazes in raids and costumes, which have the same effect, work as usual
    static void KeepMount(Player* player)
    {
        bool const wanted = KEEP_MOUNT && player->HasMountedAura();
        if (std::exchange(State(player).keepsMount, wanted) == wanted)
            return;

        player->ApplySpellImmune(0, IMMUNITY_EFFECT, SPELL_EFFECT_DISPEL_MECHANIC, wanted);
        for (uint32 spell : DISMOUNTING_SPELLS)
            player->ApplySpellImmune(0, IMMUNITY_ID, spell, wanted);
    }

    // The game's own way, which the client knows too: a mask of class spells that need no reagents.
    // Recipes aren't class spells. Glyphs write the mask anew, so it is checked again and again.
    static void FreeFromReagents(Player* player)
    {
        if (!NO_REAGENTS)
            return;

        for (uint16 i = 0; i < 3; ++i)
            if (player->GetUInt32Value(PLAYER_NO_REAGENT_COST_1 + i) != 0xFFFFFFFF)
                player->SetUInt32Value(PLAYER_NO_REAGENT_COST_1 + i, 0xFFFFFFFF);

        // Reincarnation looks for an ankh, or for the glyph that spares it
        constexpr uint32 REINCARNATION = 20608;
        constexpr uint32 GLYPH_OF_RENEWED_LIFE = 58059;
        if (player->HasSpell(REINCARNATION) && player->IsAlive() && !player->HasAura(GLYPH_OF_RENEWED_LIFE))
            player->AddAura(GLYPH_OF_RENEWED_LIFE, player);
    }

    // A permanent, passive Water Breathing: no icon among the buffs, and it stays after death
    static void BreatheUnderWater(Player* player)
    {
        constexpr uint32 WATER_BREATHING = 11789;
        if (BREATH && player->IsAlive() && !player->HasAura(WATER_BREATHING))
            player->AddAura(WATER_BREATHING, player);
    }

    // Through a hidden passive aura of 5%, raised and made permanent. The core adds it to talents and
    // Mage Armor, and stops at 100%.
    static void RegenWhileCasting(Player* player)
    {
        constexpr uint32 MANA_REGEN = 32102;
        if (!CASTING_REGEN || !player->IsAlive() || !player->GetMaxPower(POWER_MANA))
            return;

        Aura* aura = player->GetAura(MANA_REGEN);
        if (!aura)
            aura = player->AddAura(MANA_REGEN, player);
        if (!aura)
            return;

        if (aura->GetDuration() != -1)
        {
            aura->SetMaxDuration(-1);
            aura->SetDuration(-1);
        }
        if (AuraEffect* effect = aura->GetEffect(EFFECT_0); effect && effect->GetAmount() != CASTING_REGEN)
            effect->ChangeAmount(CASTING_REGEN);
    }

    static bool IsGatheringSkill(uint32 skillId)
    {
        return skillId == SKILL_MINING || skillId == SKILL_HERBALISM || skillId == SKILL_SKINNING;
    }

    static uint32 SkillPoints(uint32 skillId)
    {
        return IsGatheringSkill(skillId) ? GATHER_SKILL : PROFESSION_SKILL;
    }

    // The hooks can't change the core's chance, so make a certain gain here and leave none for its own attempt
    static void GainSkill(Player* player, uint32 skillId, uint32 current, uint32 gray, uint32& gain)
    {
        if (!SKILL_ALWAYS || current >= gray || !IsMe(player))
            return;

        player->UpdateSkillPro(skillId, 1000, gain);
        gain = 0;
    }

    // The core has no hook for threat, so scale what was gained since the last look.
    // At every update: players are updated before the creatures, which choose their targets after this.
    static void ScaleThreat(Player* player)
    {
        float const mult = THREAT_SWITCH && player->HasAura(THREAT_SWITCH) ? THREAT_ON : THREAT_OFF;

        std::unordered_map<ObjectGuid, float>& seen = State(player).threat;
        std::unordered_map<ObjectGuid, float> now;
        for (auto const& [guid, ref] : player->GetThreatMgr().GetThreatenedByMeList())
        {
            float threat = ref->GetThreat();
            auto const last = seen.find(guid);
            float const before = last != seen.end() ? last->second : 0.0f;
            if (threat > before)
            {
                float const wanted = before + (threat - before) * mult;
                ref->ScaleThreat(wanted / threat);
                threat = ref->GetThreat();
            }
            now[guid] = threat;
        }
        seen = std::move(now);
    }

    // Searing, Magma and the other fire totems, through a hidden threat aura: it works on each hit at once.
    // Only the fire slot: Stoneclaw Totem is there to draw attacks. A totem has it before its first hit,
    // as the first cast takes longer than an update.
    static void CalmFireTotem(Player* player)
    {
        constexpr uint32 LESS_THREAT = 31745; // passive, all schools, no end
        ObjectGuid const guid = player->m_SummonSlot[SUMMON_SLOT_TOTEM_FIRE];
        if (!guid)
            return;

        Creature* totem = ObjectAccessor::GetCreature(*player, guid);
        if (!totem || !totem->IsTotem() || !totem->IsAlive() || totem->HasAura(LESS_THREAT))
            return;

        if (Aura* aura = totem->AddAura(LESS_THREAT, totem))
            if (AuraEffect* effect = aura->GetEffect(EFFECT_0))
                effect->ChangeAmount(int32(std::lround((THREAT_OFF - 1.0f) * 100.0f)));
    }

    // As in WorldSession::HandleLootMoneyOpcode: items, remains and pickpocketing aren't shared
    static bool IsSharedLoot(Player* looter)
    {
        ObjectGuid const guid = looter->GetLootGUID();
        if (guid.IsGameObject())
            return true;

        Creature* creature = guid.IsCreatureOrVehicle() ? looter->GetMap()->GetCreature(guid) : nullptr;
        return creature && !creature->IsAlive();
    }

    static void FillBagSlots(Player* player)
    {
        if (!START_BAG)
            return;

        for (uint8 slot = INVENTORY_SLOT_BAG_START; slot < INVENTORY_SLOT_BAG_END; ++slot)
        {
            uint16 dest;
            if (!player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot)
                && player->CanEquipNewItem(slot, dest, START_BAG, false) == EQUIP_ERR_OK)
                player->EquipNewItem(dest, START_BAG, true);
        }
    }

    static void GiveExtraCurrency(Player* player, Item const* item, uint32 count)
    {
        if (CURRENCY_MULT <= 1 || !item || !IsMe(player) || !IsCurrency(item->GetTemplate()))
            return;

        uint32 const id = item->GetEntry();
        player->AddItem(id, count * (CURRENCY_MULT - 1));

        // These are doubled now, so GiveExtraFromBattleground mustn't do it again
        DoubleDamageState& state = State(player);
        for (std::size_t i = 0; state.bgEnded && i < std::size(BG_MARKS); ++i)
            if (BG_MARKS[i] == id)
                state.bgMarks[i] += count * CURRENCY_MULT;
    }

    static void GiveExtraFromBattleground(Player* player)
    {
        DoubleDamageState& state = State(player);
        for (std::size_t i = 0; i < std::size(BG_FACTIONS); ++i)
            if (int32 const extra = std::exchange(state.bgReputation[i], 0))
            {
                state.multipliedFaction = BG_FACTIONS[i];
                player->GetReputationMgr().ModifyReputation(sFactionStore.LookupEntry(BG_FACTIONS[i]), float(extra), true);
            }

        if (!std::exchange(state.bgEnded, false))
            return;

        for (std::size_t i = 0; i < std::size(BG_MARKS); ++i)
            if (uint32 const now = player->GetItemCount(BG_MARKS[i]); CURRENCY_MULT > 1 && now > state.bgMarks[i])
                player->AddItem(BG_MARKS[i], (now - state.bgMarks[i]) * (CURRENCY_MULT - 1));
    }

    static uint32 BuybackPrice(Player* player, uint32 slot)
    {
        return player->GetUInt32Value(PLAYER_FIELD_BUYBACK_PRICE_1 + slot - BUYBACK_SLOT_START);
    }

    // Experience of a quest below my level, as if it were of my level. What the server's rate, auras and other
    // modules have made of the amount stays in it.
    static void RaiseQuestXP(Player* player, Quest const* quest, uint32& amount)
    {
        uint32 const level = player ? player->GetLevel() : 0;
        if (!QUESTS_MY_LEVEL || !IsMe(player) || quest->GetQuestLevel() <= 0 || uint32(quest->GetQuestLevel()) >= level)
            return;

        QuestXPEntry const* entry = sQuestXPStore.LookupEntry(level);
        if (!entry || quest->GetXPId() >= std::size(entry->Exp))
            return;

        uint32 const full = entry->Exp[quest->GetXPId()], given = quest->XPValue(level);
        if (amount && given)
            amount = std::max(amount, uint32(std::lround(double(amount) * full / given)));
        else if (!given && !player->IsQuestRewarded(quest->GetQuestId())) // so little that the core rounded it to nothing
            amount = uint32(full * player->GetQuestRate(quest->IsDFQuest()));
    }

    // Set while GiveGrayXP asks the core what a mob gives: the level to reckon with instead of mine
    static inline thread_local uint8 xpAsLevel = 0;

    static bool IsGray(Player const* player, Unit const* victim)
    {
        return victim->GetLevel() <= Acore::XP::GetGrayLevel(player->GetLevel());
    }

    // Experience of a mob that is below my level but not gray, as if it were of my level: the core's reduction is
    // taken out again. Rates, group shares and the bonuses of elites stay in the amount.
    static void RaiseKillXP(Player* player, Unit* victim, uint32& amount)
    {
        if (!MOBS_MY_LEVEL || !amount || !IsMe(player) || !victim || !victim->IsCreature()
            || victim->GetLevel() >= player->GetLevel() || IsGray(player, victim))
            return;

        uint8 const level = player->GetLevel();
        ContentLevels const content = GetContentLevelsForMapAndZone(victim->GetMapId(), victim->GetZoneId());
        uint32 const full = Acore::XP::BaseGain(level, level, content);
        if (uint32 const given = Acore::XP::BaseGain(level, victim->GetLevel(), content))
            amount = std::max(amount, uint32(std::lround(double(amount) * full / given)));
    }

    // Experience of discovering an area below my level: the core gives that of the area's level, less from 6 levels
    // on and none from 25 on. mod-individual-progression, whose level cap makes it 0, is asked after this module.
    static void RaiseAreaXP(Player* player, uint32& amount)
    {
        if (!AREAS_MY_LEVEL || !IsMe(player))
            return;

        AreaTableEntry const* area = sAreaTableStore.LookupEntry(player->GetAreaId());
        if (area && area->area_level > 0 && area->area_level < int32(player->GetLevel()))
            amount = std::max(amount, uint32(sObjectMgr->GetBaseXP(player->GetLevel()) * sWorld->getRate(RATE_XP_EXPLORE)));
    }

    // RaiseKillXP for a gray mob, following KillRewarder: rate is my share in a group
    static void GiveGrayXP(Player* player, KillRewarder* rewarder, float rate)
    {
        if (!MOBS_MY_LEVEL || !IsMe(player) || !player->IsAlive())
            return;

        Unit* victim = rewarder->GetVictim();
        if (!victim || !victim->IsCreature() || !IsGray(player, victim) || rewarder->GetKiller()->GetVehicle()
            || (victim->GetCharmerOrOwnerGUID().IsPlayer() && !victim->IsVehicle()))
            return;

        // What it gives to a player of its own level, with everything the core counts in (critters: nothing)
        uint8 const level = player->GetLevel(), mobLevel = victim->GetLevel();
        xpAsLevel = mobLevel;
        double xp = Acore::XP::Gain(player, victim);
        xpAsLevel = 0;

        float const health = victim->ToCreature()->GetCreatureTemplate()->ModHealth;
        if (health >= 0.0f && health <= 0.75f)
            xp *= health;

        ContentLevels const content = GetContentLevelsForMapAndZone(victim->GetMapId(), victim->GetZoneId());
        xp *= double(Acore::XP::BaseGain(level, level, content)) / Acore::XP::BaseGain(mobLevel, mobLevel, content);
        if (player->GetGroup())
            xp *= rate;

        uint32 amount = uint32(xp * player->GetTotalAuraMultiplier(SPELL_AURA_MOD_XP_PCT));
        if (!amount)
            return;

        sScriptMgr->OnPlayerGiveXP(player, amount, victim, PlayerXPSource::XPSOURCE_KILL);
        player->GiveXP(amount, victim);
        if (Pet* pet = player->GetPet())
            pet->GivePetXP(player->GetGroup() ? amount / 2 : amount);
    }

    // f(spell) for each racial ability of other races that suits my class
    template <typename F>
    static void ForOtherRacials(Player* player, F&& f)
    {
        uint32 const classMask = player->getClassMask();
        for (uint32 skill : RACIAL_SKILLS)
            if (!GetSkillRaceClassInfo(skill, player->getRace(), player->getClass())) // my own race's come from the core
                for (SkillLineAbilityEntry const* ability : GetSkillLineAbilitiesBySkillLine(skill))
                    if (!ability->ClassMask || (ability->ClassMask & classMask))
                        f(ability->Spell);
        for (RacialForClass const& racial : MISSING_RACIALS)
            if (racial.classMask & classMask)
                f(racial.spell);
    }

    // Like the self-heal, never saved
    static void AddRacials(Player* player)
    {
        if (ALL_RACIALS && IsMe(player))
            ForOtherRacials(player, [player](uint32 spell) { player->addSpell(spell, SPEC_MASK_ALL, true, true); });
    }

    // Engineering, herbalism, jewelcrafting and enchanting bonuses: the core loads the skills after AddRacials and
    // sets their bonuses to 0. A skill learned later gets them from the core.
    static void ApplyRacialSkills(Player* player)
    {
        if (ALL_RACIALS)
            ForOtherRacials(player, [player](uint32 spell)
            {
                if (AuraEffect* effect = player->GetAuraEffect(spell, EFFECT_0);
                    effect && effect->GetAuraType() == SPELL_AURA_MOD_SKILL_TALENT)
                    effect->HandleEffect(player, AURA_EFFECT_HANDLE_SKILL, true);
            });
    }

    // A rank of a profession brings the other ranks of its expansion, the full skill and all recipes up to it.
    // The ranks are learned one after another, as from a trainer, so the profession can be unlearned as usual.
    static inline thread_local bool completingProfession = false; // the ranks learned there come to OnPlayerLearnSpell too

    static void CompleteProfession(Player* player, uint32 rankSpell)
    {
        SpellLearnSkillNode const* rank = sSpellMgr->GetSpellLearnSkill(rankSpell);
        if (!rank || !player->HasSkill(rank->skill)) // unlearned at once
            return;

        uint32 const skill = rank->skill;
        uint16 const lastStep = std::max<uint16>(rank->step, 4); // 4 Artisan, 5 Master, 6 Grand Master
        completingProfession = true;
        for (uint32 next = sSpellMgr->GetNextSpellInChain(rankSpell); next; next = sSpellMgr->GetNextSpellInChain(next))
        {
            SpellLearnSkillNode const* node = sSpellMgr->GetSpellLearnSkill(next);
            if (!node || node->step > lastStep)
                break;
            player->learnSpell(next);
            rank = node;
        }

        // A higher rank may be known already
        if (player->GetPureMaxSkillValue(skill) <= rank->maxvalue)
            player->SetSkill(skill, rank->step, rank->maxvalue, rank->maxvalue);

        LearnRecipes(player, skill, CLASSIC_RECIPES);
        if (lastStep >= 5)
            LearnRecipes(player, skill, TBC_RECIPES);
        if (lastStep >= 6)
            LearnRecipes(player, skill, WOTLK_RECIPES);
        completingProfession = false;
    }

    template <std::size_t N>
    static void LearnRecipes(Player* player, uint32 skill, uint32 const (&recipes)[N])
    {
        for (uint32 spell : recipes)
        {
            SkillLineAbilityMapBounds const bounds = sSpellMgr->GetSkillLineAbilityMapBounds(spell);
            if (std::any_of(bounds.first, bounds.second, [player, skill](auto const& line)
                {
                    return line.second->SkillLine == skill && (!line.second->RaceMask || (line.second->RaceMask & player->getRaceMask()))
                        && (!line.second->ClassMask || (line.second->ClassMask & player->getClassMask()));
                }) && sSpellMgr->GetSpellInfo(spell) && !player->HasSpell(spell))
                player->learnSpell(spell);
        }
    }

    static void RemoveHeirloomXP(Player* player, uint32& amount, AuraType type)
    {
        if (!SAME_XP || !amount || !IsMe(player))
            return;

        // +10% of shoulders and chest, +5% of the Dread Pirate Ring. Other bonuses, of holidays for one, stay
        float const bonus = player->GetTotalAuraMultiplier(type, [](AuraEffect const* effect)
        {
            return effect->GetId() == 57353 || effect->GetId() == 71354;
        });
        if (bonus > 1.0f)
            amount = std::max(1u, uint32(std::lround(amount / bonus)));
    }

    // The core gives share itself. worth: what it is to count as before MONEY_MULT
    static void GiveExtraMoney(Player* player, uint32 share, double worth)
    {
        uint32 const extra = uint32(std::max(worth * MONEY_MULT - share, 0.0));
        if (!extra || !IsMe(player) || !player->ModifyMoney(int32(extra)))
            return;

        // a separate chat line; the core shows the normal share itself
        WorldPacket data(SMSG_LOOT_MONEY_NOTIFY, 4 + 1);
        data << uint32(extra);
        data << uint8(1);
        player->SendDirectMessage(&data);
    }

    // All honor gained goes through the "today" counter; spending and refunds don't change it.
    // So once a second, see how much was added and give the rest.
    static void GiveExtraHonor(Player* player)
    {
        uint32& seen = State(player).honorToday;
        uint32 const today = player->GetUInt32Value(PLAYER_FIELD_TODAY_CONTRIBUTION);
        uint32 const gained = today >= seen ? today - seen : today; // lower = a new day has begun
        uint32 const extra = gained * (HONOR_MULT - 1);
        seen = today + extra;
        if (!extra)
            return;

        player->ModifyHonorPoints(int32(extra));
        player->ApplyModUInt32Value(PLAYER_FIELD_TODAY_CONTRIBUTION, int32(extra), true);

        // a chat line, like the one for battleground honor
        WorldPacket data(SMSG_PVP_CREDIT, 4 + 8 + 4);
        data << uint32(extra);
        data << ObjectGuid::Empty;
        data << uint32(0);
        player->SendDirectMessage(&data);
    }

    // Free profession slots: at login and when unlearning one, the core counts from the usual two
    static void AllowAllProfessions(Player* player)
    {
        if (!ALL_PROFESSIONS)
            return;

        uint16 free = 0;
        for (uint32 skill : { SKILL_ALCHEMY, SKILL_BLACKSMITHING, SKILL_ENCHANTING, SKILL_ENGINEERING,
                              SKILL_HERBALISM, SKILL_INSCRIPTION, SKILL_JEWELCRAFTING, SKILL_LEATHERWORKING,
                              SKILL_MINING, SKILL_SKINNING, SKILL_TAILORING })
            if (!player->HasSkill(skill))
                ++free;

        if (player->GetFreePrimaryProfessionPoints() != free)
            player->SetFreePrimaryProfessions(free);
    }

    // The stat multiplier that should be in place: from buffs, times ours
    static float WantedStatPct(Player* player, uint8 stat)
    {
        return STATS_MULT * player->GetTotalAuraMultiplier(SPELL_AURA_MOD_TOTAL_STAT_PERCENTAGE, [stat](AuraEffect const* aurEff)
        {
            return aurEff->GetMiscValue() == stat || aurEff->GetMiscValue() == -1;
        });
    }

    // How much of a stat is missing while our multiplier isn't in place. When a percentage buff
    // changes, the core resets it, and ApplyBonuses restores it only within a second (at login it
    // isn't there yet either). Without this correction, maximum health and mana would drop by half
    // and current health would be cut to fit.
    static float MissingStat(Player* player, Stats stat)
    {
        float const current = player->GetPctModifierValue(UnitMods(UNIT_MOD_STAT_START + uint8(stat)), TOTAL_PCT);
        return current > 0.0f ? player->GetStat(stat) * (WantedStatPct(player, stat) / current - 1.0f) : 0.0f;
    }

    // Health from stamina and mana from intellect: the first 20 points give 1 each
    static float FromStat(float stat, float perPoint)
    {
        return std::min(stat, 20.0f) + std::max(stat - 20.0f, 0.0f) * perPoint;
    }

    // Checked once a second: the core recalculates the multipliers when buffs or gear change.
    void ApplyBonuses(Player* player)
    {
        std::array<uint32, 3> const points = TalentPoints(player);
        State(player).healer = IsHealer(player, points);
        State(player).enhancement = IsEnhancement(player, points);

        for (uint8 i = STAT_STRENGTH; i < MAX_STATS; ++i)
            if (SetTotalPct(player, UnitMods(UNIT_MOD_STAT_START + i), WantedStatPct(player, i)))
                player->UpdateStatBuffMod(Stats(i));

        float const armorFromAuras = player->GetTotalAuraMultiplierByMiscMask(SPELL_AURA_MOD_RESISTANCE_PCT, SPELL_SCHOOL_MASK_NORMAL);
        if (SetTotalPct(player, UNIT_MOD_ARMOR, armorFromAuras * ARMOR_MULT))
            player->UpdateResistanceBuffModsMod(SPELL_SCHOOL_NORMAL);

        ApplyTankArmor(player);
        ApplyRatings(player);
        ApplyBlockValue(player);
        ApplySpellPower(player);
        ApplySchoolPower(player);
        ApplyManaRegen(player);
        ApplyPenetration(player);
    }

    static bool SetTotalPct(Player* player, UnitMods mod, float wanted)
    {
        if (std::fabs(player->GetPctModifierValue(mod, TOTAL_PCT) - wanted) < 0.001f)
            return false;

        player->SetStatPctModifier(mod, TOTAL_PCT, wanted);
        return true;
    }

    // Tank armor, block, spell power and ratings all work the same way: subtract what was added
    // before from the current value to get the normal one, and compute the new bonus from that.
    static void ApplyTankArmor(Player* player)
    {
        if (!TANK_ARMOR || !IsMyCaster(player))
            return;

        float& extra = State(player).extraArmor;
        float const natural = std::max(0.0f, player->GetFlatModifierValue(UNIT_MOD_ARMOR, BASE_VALUE) - extra);
        // Bear and moonkin forms and armor talents multiply this value too (dire bear by 4.7). The two don't
        // add up: whichever gives more counts.
        float const ownPct = std::max(1.0f, player->GetPctModifierValue(UNIT_MOD_ARMOR, BASE_PCT));
        float const wanted = std::round(natural * (std::max(1.0f, TankArmorFactor(player) / ownPct) - 1.0f));
        if (std::fabs(wanted - extra) < 0.5f)
            return;

        player->HandleStatFlatModifier(UNIT_MOD_ARMOR, BASE_VALUE, wanted - extra, true);
        extra = wanted;
    }

    // How many times more armor a warrior's gear would give than what is worn now
    static float TankArmorFactor(Player* player)
    {
        bool const plate = player->GetLevel() >= 40;
        float worn = 0.0f, tank = 0.0f, shield = 0.0f;
        for (uint8 slot = EQUIPMENT_SLOT_START; slot < EQUIPMENT_SLOT_END; ++slot)
        {
            Item const* item = player->GetItemByPos(INVENTORY_SLOT_BAG_0, slot);
            if (!item || item->IsBroken() || item->GetTemplate()->Class != ITEM_CLASS_ARMOR)
                continue;

            float const armor = float(item->GetTemplate()->Armor);
            float toPlate = 0.0f;
            switch (item->GetTemplate()->SubClass)
            {
                case ITEM_SUBCLASS_ARMOR_CLOTH:   toPlate = PLATE_TO_CLOTH;   break;
                case ITEM_SUBCLASS_ARMOR_LEATHER: toPlate = PLATE_TO_LEATHER; break;
                case ITEM_SUBCLASS_ARMOR_MAIL:    toPlate = PLATE_TO_MAIL;    break;
                case ITEM_SUBCLASS_ARMOR_PLATE:   toPlate = 1.0f;             break;
                case ITEM_SUBCLASS_ARMOR_SHIELD:  shield += armor; worn += armor; continue;
                default: continue;
            }

            worn += armor;
            // cloaks are cloth for warriors too
            tank += slot == EQUIPMENT_SLOT_BACK ? armor : armor * (plate ? toPlate : std::max(1.0f, toPlate / PLATE_TO_MAIL));
        }

        if (worn <= 0.0f)
            return 1.0f;

        // a worn shield counts as it is, otherwise as much as a warrior's would add
        tank += shield > 0.0f ? shield : tank * SHIELD_SHARE;
        return std::max(1.0f, tank * (plate ? TOUGHNESS : 1.0f) / worn);
    }

    static void ApplyBlockValue(Player* player)
    {
        float& extra = State(player).extraBlock;
        float const natural = std::max(0.0f, player->GetBaseModValue(SHIELD_BLOCK_VALUE, FLAT_MOD) - extra);
        float const wanted = std::round(natural * (BLOCK_MULT - 1.0f));
        if (std::fabs(wanted - extra) < 0.5f)
            return;

        player->HandleBaseModFlatValue(SHIELD_BLOCK_VALUE, wanted - extra, true);
        extra = wanted;
    }

    // Some items give spell power through auras instead of a stat, so count those too
    static void ApplySpellPower(Player* player)
    {
        DoubleDamageState& state = State(player);
        int32 const power = int32(player->GetBaseSpellPowerBonus());

        int32 const damageAuras = player->GetTotalAuraModifier(SPELL_AURA_MOD_DAMAGE_DONE, [](AuraEffect const* aurEff)
        {
            // only for all magic schools at once; the item conditions are the core's (no wands)
            return aurEff->GetAmount() > 0
                && (aurEff->GetMiscValue() & SPELL_SCHOOL_MASK_MAGIC) == SPELL_SCHOOL_MASK_MAGIC
                && aurEff->GetSpellInfo()->EquippedItemClass == -1
                && aurEff->GetSpellInfo()->EquippedItemInventoryTypeMask == 0;
        });
        int32 const damage = power + damageAuras + int32(player->GetBaseSpellDamageBonus()) - state.extraSpellDamage;
        int32 const wantedDamage = int32(std::max(0, damage) * (SPELL_MULT - 1.0f));
        if (wantedDamage != state.extraSpellDamage)
        {
            player->ApplySpellDamageBonus(wantedDamage - state.extraSpellDamage, true);
            state.extraSpellDamage = wantedDamage;
        }

        int32 const healingAuras = player->GetTotalAuraModifier(SPELL_AURA_MOD_HEALING_DONE, [](AuraEffect const* aurEff)
        {
            return aurEff->GetAmount() > 0;
        });
        int32 const healing = power + healingAuras + int32(player->GetBaseSpellHealingBonus()) - state.extraSpellHealing;
        int32 const wantedHealing = int32(std::max(0, healing) * (SPELL_MULT - 1.0f));
        if (wantedHealing != state.extraSpellHealing)
        {
            player->ApplySpellHealingBonus(wantedHealing - state.extraSpellHealing, true);
            state.extraSpellHealing = wantedHealing;
        }
    }

    // Bonuses to some schools only, through the helper auras (see SCHOOL_HELPERS)
    static void ApplySchoolPower(Player* player)
    {
        if (!player->IsAlive())
            return; // the dead can't cast; passive auras outlast death anyway

        for (SchoolHelper const& helper : SCHOOL_HELPERS)
        {
            AuraEffect const* const present = player->GetAuraEffect(helper.spell, EFFECT_0);
            if (present && present->GetBase()->GetCastItemGUID())
                continue; // an item's own aura (see SCHOOL_HELPERS): leave it alone

            int32 const natural = player->GetTotalAuraModifier(SPELL_AURA_MOD_DAMAGE_DONE, [&helper](AuraEffect const* aurEff)
            {
                // all schools at once are ApplySpellPower's; the item conditions are the core's (no wands)
                return aurEff->GetAmount() > 0
                    && aurEff->GetId() != helper.spell
                    && (aurEff->GetMiscValue() & helper.school) != 0
                    && (aurEff->GetMiscValue() & SPELL_SCHOOL_MASK_MAGIC) != SPELL_SCHOOL_MASK_MAGIC
                    && aurEff->GetSpellInfo()->EquippedItemClass == -1
                    && aurEff->GetSpellInfo()->EquippedItemInventoryTypeMask == 0;
            });
            int32 const wanted = int32(natural * (SPELL_MULT - 1.0f));
            if (wanted == (present ? present->GetAmount() : 0))
                continue;

            player->RemoveAurasDueToSpell(helper.spell);
            if (wanted > 0)
                player->CastCustomSpell(helper.spell, SPELLVALUE_BASE_POINT0, wanted, player, TRIGGERED_FULL_MASK);
        }
    }

    static void ApplyManaRegen(Player* player)
    {
        int32& extra = State(player).extraManaRegen;
        int32 const auras = player->GetTotalAuraModifier(SPELL_AURA_MOD_POWER_REGEN, [](AuraEffect const* aurEff)
        {
            return aurEff->GetAmount() > 0 && aurEff->GetMiscValue() == POWER_MANA; // drinks too
        });
        // Classic's and TBC's Mana Spring and Classic's Mana Tide give mana in ticks instead, to the whole
        // party from one aura, so add mine here: 4 mana every 2 s = 10 per 5 s. The later Mana Tide gives
        // a share of maximum mana, which has already grown with intellect.
        int32 totems = 0;
        for (AuraEffect const* aurEff : player->GetAuraEffectsByType(SPELL_AURA_PERIODIC_ENERGIZE))
            if (aurEff->GetAmount() > 0 && aurEff->GetMiscValue() == POWER_MANA && aurEff->GetAmplitude() > 0)
                if (Unit const* caster = aurEff->GetCaster(); caster && caster->IsTotem())
                    totems += aurEff->GetAmount() * 5000 / aurEff->GetAmplitude();

        int32 const natural = PlayerManaRegen::FromGear(player) - extra + auras + totems;
        // Mana from spirit, per second, as Player::UpdateManaRegen counts it. More spirit instead would also
        // give more crit and spell power (Molten Armor, Fel Armor and so on). Added flat, so it goes on
        // while casting as well, as all of it does with CASTING_REGEN at 100.
        float const spirit = std::sqrt(player->GetStat(STAT_INTELLECT)) * player->OCTRegenMPPerSpirit()
            * player->GetTotalAuraMultiplierByMiscValue(SPELL_AURA_MOD_POWER_REGEN_PERCENT, POWER_MANA);
        int32 const wanted = int32(std::max(0, natural) * (MANA_REGEN_MULT * MANA_REGEN_BOOST - 1.0f)
            + spirit * 5.0f * (MANA_REGEN_BOOST - 1.0f));
        if (wanted == extra)
            return;

        player->ApplyManaRegenBonus(wanted - extra, true);
        extra = wanted;
    }

    static void ApplyPenetration(Player* player)
    {
        int32& extra = State(player).extraPenetration;
        // Negative, as it lowers the target's resistance. Items leave out holy, which has none.
        int32 const auras = -player->GetTotalAuraModifier(SPELL_AURA_MOD_TARGET_RESISTANCE, [](AuraEffect const* aurEff)
        {
            return aurEff->GetAmount() < 0
                && (aurEff->GetMiscValue() & SPELL_SCHOOL_MASK_SPELL) == SPELL_SCHOOL_MASK_SPELL;
        });
        int32 const natural = player->GetSpellPenetrationItemMod() - extra + auras;
        int32 const wanted = int32(std::max(0, natural) * (PENETRATION_MULT - 1.0f));
        if (wanted == extra)
            return;

        player->ApplySpellPenetrationBonus(wanted - extra, true);
        extra = wanted;
    }

    // Adds enough to each rating to make the total RATING_MULT times the normal one
    void ApplyRatings(Player* player)
    {
        std::array<int32, MAX_COMBAT_RATING>& extraRating = State(player).extraRating;

        for (uint8 i = 0; i < MAX_COMBAT_RATING; ++i)
        {
            CombatRating const cr = CombatRating(i);

            // these are already raised far enough
            if (ALWAYS_HIT && (cr == CR_HIT_MELEE || cr == CR_HIT_RANGED || cr == CR_HIT_SPELL || cr == CR_EXPERTISE))
                continue;

            int32 const total = int32(player->GetUInt32Value(uint16(PLAYER_FIELD_COMBAT_RATING_1) + i));
            int32 const natural = std::max(0, total - extraRating[i]);
            int32 const wanted = int32(natural * (RATING_MULT - 1.0f));
            if (wanted == extraRating[i])
                continue;

            player->ApplyRatingMod(cr, wanted - extraRating[i], true);
            extraRating[i] = wanted;
        }
    }
};

// The core lets hits delay a cast twice. Its counter is protected, hence the derived class; not a
// SpellModifier (SPELLMOD_NOT_LOSE_CASTING_TIME), which crashes the core unless an aura owns it.
struct SpellDelays : public Spell
{
    static void UseUp(Spell* spell) { spell->*(&SpellDelays::m_delayAtDamageCount) = 2; }
};

class DoubleDamageSpellScript : public AllSpellScript
{
public:
    DoubleDamageSpellScript() : AllSpellScript("DoubleDamageSpellScript", {
        ALLSPELLHOOK_ON_CALC_MAX_DURATION,
        ALLSPELLHOOK_ON_SPELL_CHECK_CAST
    }) { }

    // Control effects on me. Called while the aura is being created, already with its owner.
    // An effect that also does something else (e.g. damage over time) is shortened as a whole.
    void OnCalcMaxDuration(Aura const* aura, int32& maxDuration) override
    {
        if (CONTROL_TAKEN == 1.0f || maxDuration <= 0 || !aura->GetOwner())
            return;

        Unit* target = aura->GetOwner()->ToUnit();
        if (!IsMe(target) || aura->GetCasterGUID() == target->GetGUID())
            return;

        SpellInfo const* spellInfo = aura->GetSpellInfo();
        if (spellInfo->IsPositive() // e.g. Hand of Protection, which stops attacks too
            || std::none_of(std::begin(CONTROL_AURAS), std::end(CONTROL_AURAS),
                [spellInfo](AuraType type) { return spellInfo->HasAura(type); }))
            return;

        Map* map = target->FindMap();
        if (map && !map->IsDungeon()) // IsDungeon covers raids too
            maxDuration = std::max(1, int32(maxDuration * CONTROL_TAKEN));
    }

    // The self-heal always lands on me, whoever is targeted. Called at the start of each cast, so
    // it is also where my casters' spells are marked as already delayed twice, the core's limit.
    void OnSpellCheckCast(Spell* spell, bool /*strict*/, SpellCastResult& /*res*/) override
    {
        Unit* caster = spell->GetCaster() ? spell->GetCaster()->ToUnit() : nullptr;
        if (STEADY_CASTING && IsMyCaster(caster))
            SpellDelays::UseUp(spell);

        if (IsMe(caster) && spell->m_CastItem && spell->m_CastItem->GetTemplate()->IsPotion())
            RaisePotionMana(spell);

        if (spell->GetSpellInfo()->Id == SELF_HEAL_SPELL && HasSelfHeal(caster))
            spell->m_targets.SetUnitTarget(caster);
    }

private:
    // An effect gives its base points plus a roll from 1 to DieSides. The roll stays the core's, so
    // the base is raised until the average is POTION_MANA times the normal one. Computed from the
    // spell's own data, so calling it again for the same cast changes nothing.
    static void RaisePotionMana(Spell* spell)
    {
        for (uint8 i = 0; i < MAX_SPELL_EFFECTS; ++i)
        {
            SpellEffectInfo const& effect = spell->GetSpellInfo()->Effects[i];
            if (effect.Effect != SPELL_EFFECT_ENERGIZE || effect.MiscValue != POWER_MANA)
                continue;

            int32 const base = effect.BasePoints * POTION_MANA + (POTION_MANA - 1) * (effect.DieSides + 1) / 2;
            // SetSpellValue takes the value for the lowest roll and turns it back into base points
            spell->SetSpellValue(SpellValueMod(SPELLVALUE_BASE_POINT0 + i), effect.DieSides ? base + 1 : base);
        }
    }
};

// Better drops if one of my characters is the looter or in their party on the same map: needed quest
// items are certain, rare mounts and recipes likelier. The loot is shared, so the party gains too.
class DoubleDamageGlobalScript : public GlobalScript
{
public:
    DoubleDamageGlobalScript() : GlobalScript("DoubleDamageGlobalScript", { GLOBALHOOK_ON_ITEM_ROLL }) { }

    bool OnItemRoll(Player const* looter, LootStoreItem const* item, float& chance, Loot& loot, LootStore const& /*store*/) override
    {
        if (extraBossRoll && !item->reference && !CanDropTwice(item, loot))
        {
            chance = 0.0f;
            return item->groupid != 0; // in a group false would end the roll for its other items too
        }

        if (looter && chance < 100.0f)
            chance = std::max(chance, BetterChance(looter, item, chance));

        return true; // false = no drop
    }

    // The looter may be a bot of the party
    template <typename Check>
    static bool IsForMe(Player const* looter, Check const& check)
    {
        if (IsMe(looter) && check(looter))
            return true;

        if (Group const* group = looter->GetGroup())
            for (GroupReference const* itr = group->GetFirstMember(); itr; itr = itr->next())
                if (Player const* member = itr->GetSource(); member && IsMe(member)
                    && member->IsInMap(looter) && check(member))
                    return true;

        return false;
    }

    // Set while a boss's loot is rolled again (see DoubleDamageMiscScript). Maps are updated in several threads.
    static inline thread_local bool extraBossRoll = false;

private:
    // Not quest items, not badges and the like (CURRENCY_MULT), not a second one of what can be owned only once
    static bool CanDropTwice(LootStoreItem const* item, Loot const& loot)
    {
        ItemTemplate const* proto = sObjectMgr->GetItemTemplate(item->itemid);
        if (!proto || item->needs_quest || IsCurrency(proto))
            return false;

        return proto->MaxCount != 1 || std::none_of(loot.items.begin(), loot.items.end(),
            [item](LootItem const& dropped) { return dropped.itemid == item->itemid; });
    }

    // Loot table shared by the Vault of Archavon bosses, holds nothing but the Grand Black War Mammoth
    static constexpr int32 MAMMOTH_TABLE = 34203;

    static float BetterChance(Player const* looter, LootStoreItem const* item, float chance)
    {
        auto const any = [](Player const*) { return true; };

        if (item->reference)
            return std::abs(item->reference) == MAMMOTH_TABLE && IsForMe(looter, any) ? MOUNT_CHANCE : chance;

        if (item->needs_quest)
        {
            // In a group of the loot table only one item drops: a certain one would shut out the others
            bool const certain = QUEST_DROPS && !item->groupid
                && IsForMe(looter, [item](Player const* me) { return me->HasQuestForItem(item->itemid); });
            return certain ? 100.0f : chance;
        }

        ItemTemplate const* proto = sObjectMgr->GetItemTemplate(item->itemid);
        if (!proto)
            return chance;

        if (proto->Class == ITEM_CLASS_MISC && proto->SubClass == ITEM_SUBCLASS_JUNK_MOUNT)
            return IsForMe(looter, any) ? MOUNT_CHANCE : chance;

        if (proto->Class == ITEM_CLASS_RECIPE && !item->groupid)
            return IsForMe(looter, any) ? chance * RECIPE_MULT : chance;

        return chance;
    }
};

// More ore, herbs, leather, fish, dust, gems and pigments when one of my characters gathers them,
// and the loot of dungeon, raid and world bosses rolled again.
class DoubleDamageMiscScript : public MiscScript
{
public:
    DoubleDamageMiscScript() : MiscScript("DoubleDamageMiscScript", { MISCHOOK_ON_AFTER_LOOT_TEMPLATE_PROCESS }) { }

    void OnAfterLootTemplateProcess(Loot* loot, LootTemplate const* tab, LootStore const& store, Player* looter,
        bool personal, bool /*noEmptyError*/, uint16 lootMode) override
    {
        if (!looter)
            return;

        if (BOSS_LOOT > 1 && IsBossLoot(*loot, store, looter)
            && DoubleDamageGlobalScript::IsForMe(looter, [](Player const*) { return true; }))
        {
            DoubleDamageGlobalScript::extraBossRoll = true;
            std::size_t const first = loot->items.size();
            for (uint32 i = 1; i < BOSS_LOOT; ++i)
                tab->Process(*loot, store, lootMode, looter, 0, true, personal);
            if (BOSS_REROLLS)
                PreferUseful(*loot, first, tab, store, lootMode, looter, personal);
            DoubleDamageGlobalScript::extraBossRoll = false;
            return;
        }

        if (!IsMe(looter) || !IsGathering(*loot, store))
            return;

        if (FISHING_NO_JUNK && &store == &LootTemplates_Fishing)
            SwapJunk(*loot, tab, store, lootMode, looter, personal);

        bool const crafting = &store == &LootTemplates_Prospecting || &store == &LootTemplates_Milling;
        uint32 const mult = crafting ? MATERIAL_MULT : GATHER_MULT;

        // Quest items are kept in another list. Gear, bags and unique items stay single.
        for (LootItem& item : loot->items)
            if (ItemTemplate const* proto = sObjectMgr->GetItemTemplate(item.itemid))
                if (proto->GetMaxStackSize() > 1 && proto->MaxCount <= 0)
                    item.count = std::min<uint32>(item.count * mult, 255); // the core's limit for one line
    }

private:
    static bool IsBossLoot(Loot const& loot, LootStore const& store, Player* looter)
    {
        bool const dungeon = looter->GetMap()->IsDungeon(); // raids too

        if (&store == &LootTemplates_Gameobject)
            return dungeon && loot.sourceGameObject && std::find(std::begin(BOSS_CHESTS), std::end(BOSS_CHESTS),
                loot.sourceGameObject->GetEntry()) != std::end(BOSS_CHESTS);

        if (&store != &LootTemplates_Creature)
            return false;

        Creature const* boss = looter->GetMap()->GetCreature(loot.sourceWorldObjectGUID);
        if (!boss)
            return false;

        if (!dungeon) // Azuregos, Kazzak, the four dragons, Doomwalker
            return boss->isWorldBoss();

        uint32 const rank = boss->GetCreatureTemplate()->rank;
        return boss->IsDungeonBoss() || boss->isWorldBoss() || rank == CREATURE_ELITE_RARE || rank == CREATURE_ELITE_RAREELITE
            || std::find(std::begin(MORE_BOSSES), std::end(MORE_BOSSES), boss->GetEntry()) != std::end(MORE_BOSSES);
    }

    // Junk from the usual fishing loot is rolled again. Where nothing else comes in a few tries, it stays.
    // Gray things with a use aren't in the list: the coins of Dalaran's fountain, the fish worth gold.
    static void SwapJunk(Loot& loot, LootTemplate const* tab, LootStore const& store, uint16 lootMode, Player* looter, bool personal)
    {
        static constexpr uint32 JUNK[] =
        {
            3671, 4875, 6297, 6301, 25447,  // skulls and bones
            6299, 36794, 43653,             // sickly looking fish, fishbones, partially eaten fish
            6455, 6456, 6457, 43645, 43694  // wagonwheel, slime, rusted parts, bent hook, drowned rat
        };
        constexpr uint32 TRIES = 10;
        auto const isJunk = [](LootItem const& item)
        {
            return std::find(std::begin(JUNK), std::end(JUNK), item.itemid) != std::end(JUNK);
        };

        for (LootItem& item : loot.items)
            for (uint32 i = 0; i < TRIES && isJunk(item); ++i)
            {
                Loot again;
                again.lootOwnerGUID = loot.lootOwnerGUID;
                again.sourceWorldObjectGUID = loot.sourceWorldObjectGUID;
                again.sourceGameObject = loot.sourceGameObject;
                tab->Process(again, store, lootMode, looter, 0, true, personal);

                auto const fish = std::find_if(again.items.begin(), again.items.end(), [&isJunk, looter, &loot](LootItem const& other)
                {
                    return !isJunk(other) && !other.freeforall && other.conditions.empty()
                        && other.AllowedForPlayer(looter, loot.sourceWorldObjectGUID);
                });
                if (fish == again.items.end())
                    continue;

                uint32 const index = item.itemIndex;
                item = *fish;
                item.itemIndex = index;
            }
    }

    // From the item number first on: gear that none of my characters here can use, or that they have, is
    // exchanged for gear that one can, from the same loot rolled again. Never for better quality, so
    // that rare drops stay rare.
    static void PreferUseful(Loot& loot, std::size_t first, LootTemplate const* tab, LootStore const& store, uint16 lootMode,
        Player* looter, bool personal)
    {
        auto const useful = [looter](ItemTemplate const* proto)
        {
            return DoubleDamageGlobalScript::IsForMe(looter, [proto](Player const* me) { return IsUseful(me, proto); });
        };
        // Items with conditions, one for each player or of the other faction are counted in other ways
        auto const plain = [looter, &loot](LootItem const& item)
        {
            return item.conditions.empty() && !item.freeforall && item.AllowedForPlayer(looter, loot.sourceWorldObjectGUID);
        };

        for (uint32 i = 0; i < BOSS_REROLLS; ++i)
        {
            std::vector<std::size_t> useless;
            for (std::size_t slot = first; slot < loot.items.size(); ++slot)
                if (ItemTemplate const* proto = sObjectMgr->GetItemTemplate(loot.items[slot].itemid);
                    proto && IsGear(proto) && plain(loot.items[slot]) && !useful(proto))
                    useless.push_back(slot);
            if (useless.empty())
                return;

            Loot again;
            again.lootOwnerGUID = loot.lootOwnerGUID;
            again.sourceWorldObjectGUID = loot.sourceWorldObjectGUID;
            again.sourceGameObject = loot.sourceGameObject;
            tab->Process(again, store, lootMode, looter, 0, true, personal);

            for (LootItem const& item : again.items)
            {
                ItemTemplate const* proto = sObjectMgr->GetItemTemplate(item.itemid);
                if (!proto || !IsGear(proto) || !plain(item) || !useful(proto)
                    || std::any_of(loot.items.begin(), loot.items.end(), [&item](LootItem const& other) { return other.itemid == item.itemid; }))
                    continue;

                auto const slot = std::find_if(useless.begin(), useless.end(), [&loot, proto](std::size_t index)
                {
                    return sObjectMgr->GetItemTemplate(loot.items[index].itemid)->Quality >= proto->Quality;
                });
                if (slot == useless.end())
                    continue;

                uint32 const index = loot.items[*slot].itemIndex;
                loot.items[*slot] = item;
                loot.items[*slot].itemIndex = index;
                useless.erase(slot);
            }
        }
    }

    // Armor, weapons, and the tokens that some classes exchange for them
    static bool IsGear(ItemTemplate const* proto)
    {
        return proto->Class == ITEM_CLASS_ARMOR || proto->Class == ITEM_CLASS_WEAPON
            || (uint32(proto->AllowableClass) & CLASSMASK_ALL_PLAYABLE) != CLASSMASK_ALL_PLAYABLE;
    }

    static bool IsUseful(Player const* me, ItemTemplate const* proto)
    {
        if (!(uint32(proto->AllowableClass) & me->getClassMask()) || !(uint32(proto->AllowableRace) & me->getRaceMask()))
            return false;

        if (proto->Class != ITEM_CLASS_ARMOR && proto->Class != ITEM_CLASS_WEAPON)
            return true; // a token

        if (me->HasItemCount(proto->ItemId, 1, true))
            return false;

        bool const armorType = proto->Class == ITEM_CLASS_ARMOR && proto->InventoryType != INVTYPE_CLOAK
            && proto->SubClass >= ITEM_SUBCLASS_ARMOR_CLOTH && proto->SubClass <= ITEM_SUBCLASS_ARMOR_PLATE;
        if (armorType)
        {
            // The class's own armor and the type below it; for a rogue only leather. Paladins and shamans
            // who heal or cast wear any, much of their best gear is cloth and leather.
            uint32 const best = ArmorType(me);
            DoubleDamageState const& state = State(const_cast<Player*>(me));
            bool const casts = (me->getClass() == CLASS_PALADIN && state.healer)
                || (me->getClass() == CLASS_SHAMAN && !state.enhancement);
            return proto->SubClass == best || (proto->SubClass < best && casts)
                || (proto->SubClass + 1 == best && me->getClass() != CLASS_ROGUE);
        }

        uint32 const skill = proto->GetSkill(); // weapons and shields; cloaks are cloth
        return !skill || GetSkillRaceClassInfo(skill, me->getRace(), me->getClass());
    }

    static uint32 ArmorType(Player const* me)
    {
        bool const adult = me->GetLevel() >= 40;
        switch (me->getClass())
        {
            case CLASS_WARRIOR:
            case CLASS_PALADIN:
                return adult ? ITEM_SUBCLASS_ARMOR_PLATE : ITEM_SUBCLASS_ARMOR_MAIL;
            case CLASS_DEATH_KNIGHT:
                return ITEM_SUBCLASS_ARMOR_PLATE;
            case CLASS_HUNTER:
            case CLASS_SHAMAN:
                return adult ? ITEM_SUBCLASS_ARMOR_MAIL : ITEM_SUBCLASS_ARMOR_LEATHER;
            case CLASS_ROGUE:
            case CLASS_DRUID:
                return ITEM_SUBCLASS_ARMOR_LEATHER;
            default:
                return ITEM_SUBCLASS_ARMOR_CLOTH;
        }
    }

    // Bosses that the core doesn't mark as such. The normal entry covers heroic too.
    static constexpr uint32 MORE_BOSSES[] =
    {
        3976,                                       // Scarlet Commander Mograine
        7354, 7356,                                 // Razorfen Downs: Ragglesnout, Plaguemaw the Rotting
        8929, 10076,                                // Princess Moira Bronzebeard, or the priestess in her place
        9027, 9028, 9029, 9030, 9031, 9032,         // Blackrock Depths' arena
        10339, 10899, 16042,                        // Blackrock Spire: Gyth, Goraluk Anvilcrack, Lord Valthalak
        11143,                                      // Postmaster Malown
        11467, 14506, 14516,                        // Dire Maul: Tsu'zee, Lord Hel'nurath, Scholomance: Death Knight Darkreaver
        16080, 16097, 16118,                        // the summoned bosses Mor Grayhoof, Isalien, Kormok
        14682, 14684, 14686, 14690, 14693, 14695,   // Scourge Invasion, in dungeons
        614682, 614684, 614686, 614690, 614693, 614695,
        18478,                                      // Avatar of the Martyred, loot in heroic only
        23682, 23872, 36296,                        // Headless Horseman, Coren Direbrew, Apothecary Hummel
        24200,                                      // Skarvald; only the last of him and Dalronn has loot
        26632, 26798, 35451,                        // The Prophet Tharon'ja, Commander Kolurg, The Black Knight
        29266, 29312, 29313, 29314                  // Violet Hold: Xevozz, Lavanthor, Ichoron, Zuramat
    };

    // Chests that hold a boss's loot
    static constexpr uint32 BOSS_CHESTS[] =
    {
        169243, 179564, 179703, 181366, 361000,         // The Seven, Gordok tribute, Majordomo, Four Horsemen (Vanilla)
        161495, 181074, 181083,                         // Blackrock Depths' safe and arena, Sothos and Jarien (Stratholme)
        184465, 184849, 185119, 185168, 185169,         // Mechanar, Karazhan's chess, Hellfire Ramparts
        186648, 186667, 186672, 187021,                 // Zul'Aman's four captives
        187892, 188192,                                 // Ahune
        190586, 193996, 190663, 193597, 191349, 193603, // Halls of Stone, Culling of Stratholme, Oculus
        193426, 193905, 193967,                         // Four Horsemen (WotLK), Malygos
        // Ulduar
        194200, 194201, 194307, 194308, 194312, 194313, 194314, 194315, 194324, 194325, 194326, 194327, 194328, 194329,
        194330, 194331, 194789, 194821, 194822, 194956, 194957, 194958, 195046, 195047,
        195323, 195324, 195374, 195375, 195709, 195710, // Trial of the Champion
        195631, 195632, 195633, 195635,                 // Trial of the Crusader
        195665, 195666, 195667, 195668, 195669, 195670, 195671, 195672,
        201710, 202212, 202336, 202337,                 // Halls of Reflection
        201872, 201873, 201874, 201875, 202177, 202178, 202179, 202180, // Icecrown Citadel's Gunship, Alliance and Horde
        201959, 202338, 202339, 202340, 202238, 202239, 202240, 202241 // Icecrown Citadel
    };

    static bool IsGathering(Loot const& loot, LootStore const& store)
    {
        if (&store == &LootTemplates_Skinning || &store == &LootTemplates_Fishing || &store == &LootTemplates_Disenchant
            || &store == &LootTemplates_Prospecting || &store == &LootTemplates_Milling)
            return true;

        // Veins, herbs and fishing pools share a store with chests, only the lock tells them apart
        return &store == &LootTemplates_Gameobject && loot.sourceGameObject
            && loot.sourceGameObject->GetGatheringLockType() != 0;
    }
};

// 33757 - Windfury Weapon (Passive), instead of the core's spell_sha_windfury_weapon (windfury.sql
// swaps them), for everyone. The core's always takes rank 1 and adds its attack power as plain damage
// per second of weapon speed; this one takes the rank on the weapon and 14 attack power as 1.
class spell_dd_windfury_weapon : public AuraScript
{
    PrepareAuraScript(spell_dd_windfury_weapon);

    static constexpr uint32 WEAPON_R1 = 8232;
    static constexpr uint32 ATTACK_MH = 25504;
    static constexpr uint32 ATTACK_OH = 33750;

    bool Validate(SpellInfo const* /*spellInfo*/) override
    {
        return ValidateSpellInfo({ WEAPON_R1, ATTACK_MH, ATTACK_OH });
    }

    Item* GetWeapon(Player* player) const
    {
        Item* item = player ? player->GetItemByGuid(GetAura()->GetCastItemGUID()) : nullptr;
        return item && item->IsEquipped() ? item : nullptr;
    }

    bool CheckProc(ProcEventInfo& eventInfo)
    {
        Item* item = GetWeapon(eventInfo.GetActor()->ToPlayer());
        if (!item)
            return false;

        switch (Player::GetAttackBySlot(item->GetSlot()))
        {
            case BASE_ATTACK: return eventInfo.GetTypeMask() & PROC_FLAG_DONE_MAINHAND_ATTACK;
            case OFF_ATTACK:  return eventInfo.GetTypeMask() & PROC_FLAG_DONE_OFFHAND_ATTACK;
            default:          return false;
        }
    }

    void HandleProc(AuraEffect const* aurEff, ProcEventInfo& eventInfo)
    {
        PreventDefaultAction();

        Player* player = eventInfo.GetActor()->ToPlayer();
        Unit* target = eventInfo.GetActionTarget();
        Item* item = GetWeapon(player);
        if (!item || !target)
            return;

        bool const mainHand = item->GetSlot() == EQUIPMENT_SLOT_MAINHAND;
        float const seconds = player->GetAttackTime(mainHand ? BASE_ATTACK : OFF_ATTACK) / 1000.0f;
        int32 const bonus = int32(std::round(DamagePerSecond(player, item) * seconds));

        for (uint8 i = 0; i < 2; ++i)
            player->CastCustomSpell(mainHand ? ATTACK_MH : ATTACK_OH, SPELLVALUE_BASE_POINT0, bonus, target, true, item, aurEff);
    }

    // By the rank whose enchantment is on the weapon
    static float DamagePerSecond(Player* player, Item* item)
    {
        uint32 const enchant = item->GetEnchantmentId(TEMP_ENCHANTMENT_SLOT);
        std::size_t index = 0;
        for (SpellInfo const* rank = sSpellMgr->GetSpellInfo(WEAPON_R1); rank; rank = rank->GetNextRankSpell(), ++index)
        {
            if (uint32(rank->Effects[EFFECT_0].MiscValue) != enchant)
                continue;

            float const damage = rank->Effects[EFFECT_1].CalcValue(player) / 14.0f;
            if (!IsMe(player))
                return damage;
            return std::max(damage * WINDFURY_MULT, index < std::size(WINDFURY_LOW_RANKS) ? WINDFURY_LOW_RANKS[index] : 0.0f);
        }
        return 0.0f;
    }

    void Register() override
    {
        DoCheckProc += AuraCheckProcFn(spell_dd_windfury_weapon::CheckProc);
        OnEffectProc += AuraEffectProcFn(spell_dd_windfury_weapon::HandleProc, EFFECT_0, SPELL_AURA_DUMMY);
    }
};

// mod-individual-progression gives the marks of honor in this same hook, after this module (by folder name),
// so what I have here is from before. If the bags are full, it mails them: those aren't doubled.
class DoubleDamageBattlegroundScript : public AllBattlegroundScript
{
public:
    DoubleDamageBattlegroundScript() : AllBattlegroundScript("DoubleDamageBattlegroundScript", {
        ALLBATTLEGROUNDHOOK_ON_BATTLEGROUND_END_REWARD
    }) { }

    void OnBattlegroundEndReward(Battleground* /*bg*/, Player* player, TeamId /*winnerTeamId*/) override
    {
        if (!IsMe(player))
            return;

        DoubleDamageState& state = State(player);
        for (std::size_t i = 0; i < std::size(BG_MARKS); ++i)
            state.bgMarks[i] = player->GetItemCount(BG_MARKS[i]);
        state.bgEnded = true;
    }
};

class DoubleDamageAllSpellScript : public AllSpellScript
{
public:
    DoubleDamageAllSpellScript() : AllSpellScript("DoubleDamageAllSpellScript", {
        ALLSPELLHOOK_ON_CALC_MAX_DURATION,
        ALLSPELLHOOK_ON_CAST,
        ALLSPELLHOOK_ON_IS_AURA_EXCLUSIVE_BY_SPECIFIC_WITH
    }) { }

    void OnCalcMaxDuration(Aura const* aura, int32& maxDuration) override
    {
        if (maxDuration > 0 && aura->GetType() == UNIT_AURA_TYPE && IsLongBuff(aura->GetUnitOwner(), aura->GetId()))
            maxDuration = LONG_BUFF;
    }

    // The cooldown has started by now, here and in the client
    void OnSpellCast(Spell* /*spell*/, Unit* caster, SpellInfo const* spell, bool /*skipCheck*/) override
    {
        constexpr uint32 HEARTHSTONE_SPELL = 8690;
        bool const hearthstone = HEARTHSTONE && spell->Id == HEARTHSTONE_SPELL;
        if (!hearthstone && !(CRAFT_COOLDOWN && spell->HasAttribute(SPELL_ATTR0_IS_TRADESKILL)))
            return;

        Player* player = caster ? caster->ToPlayer() : nullptr;
        if (!player || !IsMe(player))
            return;

        uint32 const left = player->GetSpellHistory()->GetRemainingCooldown(spell->Id);
        uint32 const wanted = hearthstone ? HEARTHSTONE * MINUTE * IN_MILLISECONDS
            : std::min<uint32>(CRAFT_COOLDOWN * MINUTE * IN_MILLISECONDS, uint64(left) * CRAFT_COOLDOWN / (24 * 60));
        if (wanted < left)
            SetCooldown(player, spell->Id, wanted);
    }

    // The core lets one tracking ability be on at a time. The client shows all that are.
    void OnIsAuraExclusiveBySpecificWith(SpellInfo const* spell, SpellInfo const* other, bool& isExclusive) override
    {
        // A hunter's tracking of creatures still turns off, and is turned off by, everything else
        if (TRACK_ALL && isExclusive && spell->HasAura(SPELL_AURA_TRACK_RESOURCES) && other->HasAura(SPELL_AURA_TRACK_RESOURCES))
            isExclusive = false;
    }

private:
    static void SetCooldown(Player* player, uint32 spellId, uint32 milliseconds)
    {
        SpellHistory* history = player->GetSpellHistory();
        auto const running = history->GetSpellCooldowns().find(spellId);
        if (running == history->GetSpellCooldowns().end())
            return;

        uint32 const itemId = running->second.ItemId;
        uint32 const category = running->second.CategoryId;
        history->ResetCooldown(spellId, true); // in the client as well, for the whole category

        auto const now = GameTime::GetSystemTime();
        auto const end = now + std::chrono::milliseconds(milliseconds);
        history->AddCooldown(spellId, itemId, end, category, category ? end : now);

        // All transmutes share one: the client has to be told of each
        PacketCooldowns cooldowns;
        cooldowns[spellId] = milliseconds;
        if (auto const spells = sSpellsByCategoryStore.find(category); category && spells != sSpellsByCategoryStore.end())
            for (auto const& [fromItem, other] : spells->second)
                if (!fromItem && !itemId && player->HasSpell(other))
                    cooldowns[other] = milliseconds;

        WorldPacket packet;
        player->BuildCooldownPacket(packet, SPELL_COOLDOWN_FLAG_NONE, cooldowns);
        player->SendDirectMessage(&packet);
    }
};

// Which buffs last long, and that they stay after death. At startup, since the core loads the groups of elixirs
// after its last hook for changing spells.
class DoubleDamageWorldScript : public WorldScript
{
public:
    DoubleDamageWorldScript() : WorldScript("DoubleDamageWorldScript", { WORLDHOOK_ON_STARTUP }) { }

    void OnStartup() override
    {
        LoadSellPrices();
        CreateSpecTable();

        LoadLongBuffs();

        if (CONSUMABLES_SURVIVE)
            for (uint32 id : longBuffs)
                if (SpellInfo const* spell = sSpellMgr->GetSpellInfo(id))
                    const_cast<SpellInfo*>(spell)->AttributesEx3 |= SPELL_ATTR3_ALLOW_AURA_WHILE_DEAD;

        // The potion's own spell: Water Walking and Path of Frost of shamans and death knights are others
        constexpr uint32 POTION_OF_WATER_WALKING = 11319;
        if (WATER_WALKING_HOLDS)
            if (SpellInfo const* spell = sSpellMgr->GetSpellInfo(POTION_OF_WATER_WALKING))
                const_cast<SpellInfo*>(spell)->AuraInterruptFlags &= ~AURA_INTERRUPT_FLAG_TAKE_DAMAGE;

        // The Qiraji Battle Tanks end with any damage or hostile spell; no other mount that players have does
        if (KEEP_MOUNT)
            for (uint32 id : { 25953, 26054, 26055, 26056 })
                if (SpellInfo const* spell = sSpellMgr->GetSpellInfo(id))
                    const_cast<SpellInfo*>(spell)->AuraInterruptFlags &= ~AURA_INTERRUPT_FLAG_NOT_VICTIM;
    }
};

// What my characters win at auction sells to vendors at the normal price (see SellsForMore)
class DoubleDamageAuctionScript : public AuctionHouseScript
{
public:
    DoubleDamageAuctionScript() : AuctionHouseScript("DoubleDamageAuctionScript",
        { AUCTIONHOUSEHOOK_ON_BEFORE_AUCTIONHOUSEMGR_SEND_AUCTION_WON_MAIL }) { }

    void OnBeforeAuctionHouseMgrSendAuctionWonMail(AuctionHouseMgr* /*mgr*/, AuctionEntry* auction, Player* /*bidder*/, uint32& /*account*/,
        bool& /*sendNotification*/, bool& /*updateAchievementCriteria*/, bool& /*sendMail*/) override
    {
        std::string name; // the winner may be offline
        if (!sCharacterCache->GetCharacterNameByGuid(auction->bidder, name) || !IsMyName(name))
            return;

        if (ItemTemplate const* proto = sObjectMgr->GetItemTemplate(auction->item_template); proto && SellsForMore(proto))
            AddAuctionUnits(auction->item_template, auction->itemCount);
    }
};

// Quests below my level look like quests of my level. The client greys them by the level in the lists of quest givers,
// and the marks over their heads come from the server. Both are changed in the packets on their way to me. The bots
// choose their quests by the server's own setting (Quests.LowLevelHideDiff), so that one stays as it is.
class DoubleDamageServerScript : public ServerScript
{
public:
    DoubleDamageServerScript() : ServerScript("DoubleDamageServerScript", { SERVERHOOK_CAN_PACKET_SEND }) { }

    bool CanPacketSend(WorldSession* session, WorldPacket const& packet) override
    {
        uint16 const opcode = packet.GetOpcode();
        if (!QUESTS_MY_LEVEL || (opcode != SMSG_GOSSIP_MESSAGE && opcode != SMSG_QUESTGIVER_QUEST_LIST
            && opcode != SMSG_QUESTGIVER_STATUS && opcode != SMSG_QUESTGIVER_STATUS_MULTIPLE))
            return true;

        Player* player = session->GetPlayer();
        if (!IsMe(player))
            return true;

        // Read from a copy, written into the original: these four are made for one player and sent at once
        WorldPacket data(packet);
        WorldPacket& out = const_cast<WorldPacket&>(packet);
        data.rpos(0);

        try
        {
            if (opcode == SMSG_QUESTGIVER_STATUS)
                Mark(player, data, out);
            else if (opcode == SMSG_QUESTGIVER_STATUS_MULTIPLE)
                for (uint32 count = data.read<uint32>(); count; --count)
                    Mark(player, data, out);
            else
                Levels(player, opcode, data, out);
        }
        catch (ByteBufferException const&) { } // the packet's form has changed: it goes out as it is

        return true;
    }

private:
    static void Levels(Player* player, uint16 opcode, WorldPacket& data, WorldPacket& out)
    {
        std::string text;
        uint32 count;
        data.read_skip<uint64>(); // the quest giver
        if (opcode == SMSG_GOSSIP_MESSAGE)
        {
            data.read_skip<uint32>(); // menu
            data.read_skip<uint32>(); // text
            for (uint32 options = data.read<uint32>(); options; --options)
            {
                data.read_skip<uint32>(); // number
                data.read_skip<uint8>();  // icon
                data.read_skip<uint8>();  // asks for a code
                data.read_skip<uint32>(); // price
                data >> text >> text;
            }
            count = data.read<uint32>();
        }
        else
        {
            data >> text;             // greeting
            data.read_skip<uint32>(); // emote's delay
            data.read_skip<uint32>(); // emote
            count = data.read<uint8>();
        }

        for (; count; --count)
        {
            data.read_skip<uint32>(); // quest
            data.read_skip<uint32>(); // icon
            std::size_t const pos = data.rpos();
            int32 const level = data.read<int32>();
            if (level > 0 && level < int32(player->GetLevel()))
                out.put<int32>(pos, player->GetLevel());
            data.read_skip<uint32>(); // flags
            data.read_skip<uint8>();  // repeatable
            data >> text;             // title
        }
    }

    static void Mark(Player* player, WorldPacket& data, WorldPacket& out)
    {
        ObjectGuid const guid(data.read<uint64>());
        std::size_t const pos = data.rpos();
        uint8 const status = data.read<uint8>();
        uint8 mark = status;
        switch (status)
        {
            case DIALOG_STATUS_LOW_LEVEL_AVAILABLE:
                mark = DIALOG_STATUS_AVAILABLE;
                break;
            case DIALOG_STATUS_LOW_LEVEL_REWARD_REP:
                mark = DIALOG_STATUS_REWARD_REP;
                break;
            case DIALOG_STATUS_LOW_LEVEL_AVAILABLE_REP:
                mark = DIALOG_STATUS_AVAILABLE_REP;
                break;
            case DIALOG_STATUS_INCOMPLETE:
            case DIALOG_STATUS_REWARD_REP:
            case DIALOG_STATUS_AVAILABLE_REP:
                break;
            default:
                return;
        }

        // The core shows the most important mark only, and a low level quest is the least to it
        if (mark != DIALOG_STATUS_AVAILABLE && HasNewQuest(player, guid))
            mark = DIALOG_STATUS_AVAILABLE;
        if (mark != status)
            out.put<uint8>(pos, mark);
    }

    static bool HasNewQuest(Player* player, ObjectGuid guid)
    {
        if (!guid.IsAnyTypeCreature() && !guid.IsGameObject())
            return false;

        QuestRelationBounds const quests = guid.IsGameObject()
            ? sObjectMgr->GetGOQuestRelationBounds(guid.GetEntry()) : sObjectMgr->GetCreatureQuestRelationBounds(guid.GetEntry());
        return std::any_of(quests.first, quests.second, [player](auto const& relation)
        {
            Quest const* quest = sObjectMgr->GetQuestTemplate(relation.second);
            return quest && !quest->IsRepeatable() && player->GetQuestStatus(quest->GetQuestId()) == QUEST_STATUS_NONE
                && player->CanTakeQuest(quest, false);
        });
    }
};

// Fishing: quick bites, and the catch goes into the bags by itself. Everything else is the core's: it uses
// the bobber as my click would, so that the skill, pools, quest fish and achievements work as usual.
class DoubleDamageAllGameObjectScript : public AllGameObjectScript
{
public:
    DoubleDamageAllGameObjectScript() : AllGameObjectScript("DoubleDamageAllGameObjectScript") { }

    // The bobber gets its time before this. It bites when less than 5 s of that are left (FISHING_BOBBER_READY_TIME),
    // counted in whole seconds. The channel is longer and ends with the catch.
    void OnGameObjectAddWorld(GameObject* go) override
    {
        if (FISHING_BITE_MAX && MyFisher(go))
            go->SetRespawnTime(int32(urand(FISHING_BITE_MIN, std::max(FISHING_BITE_MIN, FISHING_BITE_MAX) - 1) + FISHING_BOBBER_READY_TIME));
    }

    void OnGameObjectUpdate(GameObject* go, uint32 /*diff*/) override
    {
        if (!FISHING_CATCH || go->GetGoType() != GAMEOBJECT_TYPE_FISHINGNODE || go->getLootState() != GO_READY)
            return;

        // A second after the bite, so that the splash is seen and heard
        if (GameTime::GetGameTime().count() <= go->GetRespawnTime() - FISHING_BOBBER_READY_TIME + 1)
            return;

        if (Player* player = MyFisher(go))
            Catch(player, go);
    }

    // My own clicks do nothing: too early, they would lose the fish
    bool CanGameObjectGossipHello(Player* /*player*/, GameObject* go) override
    {
        return FISHING_CATCH && !catching && MyFisher(go);
    }

private:
    static inline thread_local bool catching = false; // the bobber is used by Catch, not by a click

    static Player* MyFisher(GameObject* go)
    {
        if (go->GetGoType() != GAMEOBJECT_TYPE_FISHINGNODE)
            return nullptr;

        Unit* owner = go->GetOwner();
        return IsMe(owner) ? owner->ToPlayer() : nullptr;
    }

    static void Catch(Player* player, GameObject* bobber)
    {
        // Enough skill for any place while the core decides between fish and junk. The skill point goes by
        // the skill without bonuses, and the client sees no change.
        constexpr int32 ANYWHERE = 1000;

        catching = true;
        if (FISHING_NO_JUNK)
            player->ModifySkillBonus(SKILL_FISHING, ANYWHERE, false);
        bobber->Use(player);
        if (FISHING_NO_JUNK)
            player->ModifySkillBonus(SKILL_FISHING, -ANYWHERE, false);
        catching = false;

        // The loot window is open now, for the bobber or for the pool it was in
        ObjectGuid const guid = player->GetLootGUID();
        GameObject* source = guid.IsGameObject() ? player->GetMap()->GetGameObject(guid) : nullptr;
        if (!source || (source != bobber && source->GetGoType() != GAMEOBJECT_TYPE_FISHINGHOLE))
            return;

        Loot& loot = source->loot;
        for (uint32 slot = 0, count = loot.GetMaxSlotInLootFor(player); slot < count; ++slot)
            if (loot.LootItemInSlot(slot, player))
            {
                InventoryResult result = EQUIP_ERR_OK;
                player->StoreLootItem(uint8(slot), &loot, result);
            }

        // What found no room stays in the window
        if (loot.isLooted() && player->GetLootGUID() == guid)
            player->GetSession()->DoLootRelease(guid);
    }
};

void Addmod_double_damageScripts()
{
    RegisterSpellScript(spell_dd_windfury_weapon);
    new DoubleDamageUnitScript();
    new DoubleDamagePlayerScript();
    new DoubleDamageSpellScript();
    new DoubleDamageGlobalScript();
    new DoubleDamageMiscScript();
    new DoubleDamageBattlegroundScript();
    new DoubleDamageAllSpellScript();
    new DoubleDamageWorldScript();
    new DoubleDamageAllGameObjectScript();
    new DoubleDamageAuctionScript();
    new DoubleDamageServerScript();
}
