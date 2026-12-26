#include "DBCStores.h"
#include "Group.h"
#include "LootMgr.h"
#include "Map.h"
#include "Player.h"
#include "QuestDef.h"
#include "ScriptMgr.h"
#include "Spell.h"
#include "SpellAuraEffects.h"
#include "SpellInfo.h"
#include "Util.h"
#include "World.h"
#include "WorldPacket.h"
#include <algorithm>
#include <array>
#include <cmath>
#include <iterator>
#include <string_view>

// Characters, in any case. Filled in by Nix: services.azeroth-server.characters
constexpr std::string_view CHAR_NAMES[] = { "@characters@" };

constexpr float STATS_MULT     = 2.0f;  // strength, agility, stamina, intellect, spirit, buffs included: x2
constexpr float ARMOR_MULT     = 2.0f;  // armor from gear and buffs: x2
constexpr float RATING_MULT    = 2.0f;  // ratings: defense, dodge, parry, block, crit, haste and so on
constexpr float FLAT_BUFF_MULT = 2.0f;  // flat attack power (gear and buffs, e.g. warrior shouts) and flat health from buffs
constexpr float BLOCK_MULT     = 2.0f;  // shield block value: shield, gear, buffs (the part from strength is already doubled with it)
constexpr float SPELL_MULT     = 2.0f;  // spell power and healing from gear and buffs (except bonuses to a single school)
constexpr float DAMAGE_DONE    = 1.5f;  // all my damage, pets included, everywhere: x1.5; 1 = off
constexpr float ARMOR_MAX      = 0.95f; // reduction cap: 0.95 = 95% (keep below 1, or hits taken give no rage)
constexpr bool  ARMOR_VS_ALL   = true;  // armor also reduces magic, bleeds and all other damage
constexpr float DAMAGE_TAKEN   = 1.0f;  // plain multiplier for damage I take, 1 = off
constexpr float HEAL_TAKEN     = 3.0f;  // healing I receive: x3
constexpr float CONTROL_TAKEN  = 0.5f;  // how long control effects on me last (see CONTROL_AURAS), outside dungeons and raids: half; 1 = off
constexpr float RAGE_TAKEN     = 0.5f;  // rage from hits I take, based on damage BEFORE armor; 0.33 = about a normal tank's
constexpr int32 RAGE_PER_SEC   = 4;     // extra rage per second in combat, 0 = off
constexpr float MONEY_MULT     = 5.0f;  // looted money (my share only) and quest money, only outside dungeons and raids: x5
constexpr float REPUTATION     = 5.0f;  // reputation from kills and quests, everywhere: x5 (losses aren't multiplied)
constexpr uint32 HONOR_MULT    = 3;     // honor from any source: kills, battlegrounds, quests, items: x3
constexpr uint32 SKILL_MULT    = 2;     // weapon and defense skill gains: x2 (2 points instead of 1)
constexpr bool  FISHING_ALWAYS = true;  // every fish caught raises fishing (junk doesn't)
constexpr bool  ALL_PROFESSIONS = true; // all primary professions can be learned, not just two
constexpr bool  ALWAYS_HIT     = true;  // my attacks are never missed, dodged or parried

// Self-heal for my warrior: the shaman's Riptide, which every client already has. Free, 6 s cooldown,
// always lands on me. The tooltip shows the shaman's numbers; these are the real ones, and
// HEAL_TAKEN, spell power, crits and healing debuffs don't change them.
constexpr uint32 SELF_HEAL_SPELL = 61295; // Riptide, rank 1; 0 = off
constexpr float SELF_HEAL_NOW  = 0.3f; // at once: 30% of maximum health
constexpr float SELF_HEAL_TICK = 0.06f; // then every 3 s for 15 s: 6% of maximum health, 30% in total

// What counts as control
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

static bool IsMe(Unit const* unit)
{
    if (!unit || !unit->IsPlayer())
        return false;

    return std::any_of(std::begin(CHAR_NAMES), std::end(CHAR_NAMES),
        [unit](std::string_view name) { return StringEqualI(unit->GetName(), name); });
}

static bool HasSelfHeal(Unit const* unit)
{
    return SELF_HEAL_SPELL != 0 && IsMe(unit) && unit->getClass() == CLASS_WARRIOR;
}

// Me or my pet attacking, and attacking an enemy (healing doesn't count)
static bool IsMyAttack(Unit* attacker, Unit* target)
{
    return attacker && target
        && IsMe(attacker->GetCharmerOrOwnerPlayerOrPlayerItself())
        && !attacker->IsFriendlyTo(target);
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
struct DoubleDamageState : public DataMap::Base
{
    std::array<int32, MAX_COMBAT_RATING> extraRating = {};
    float extraBlock = 0.0f;
    int32 extraSpellDamage = 0;
    int32 extraSpellHealing = 0;
    uint32 timer = 0;
    uint32 honorToday = 0; // today's honor already accounted for
    bool selfHealTick = false; // the heal being computed is a tick of the self-heal
};

static DoubleDamageState& State(Player* player)
{
    return *player->CustomData.GetDefault<DoubleDamageState>("mod-double-damage");
}

class DoubleDamageUnitScript : public UnitScript
{
public:
    DoubleDamageUnitScript() : UnitScript("DoubleDamageUnitScript", true, {
        UNITHOOK_ON_DAMAGE,
        UNITHOOK_MODIFY_MELEE_DAMAGE,
        UNITHOOK_MODIFY_SPELL_DAMAGE_TAKEN,
        UNITHOOK_MODIFY_PERIODIC_DAMAGE_AURAS_TICK,
        UNITHOOK_MODIFY_HEAL_RECEIVED
    }) { }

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

    // Healing on me. The core passes the two units in a different order: (target, healer) for
    // periodic healing, (healer, target) for direct healing, so check both.
    // Side effect: healing I do to others (e.g. bandages) is multiplied too.
    void ModifyHealReceived(Unit* first, Unit* second, uint32& heal, SpellInfo const* spellInfo) override
    {
        if (spellInfo && spellInfo->Id == SELF_HEAL_SPELL && first == second && HasSelfHeal(first))
        {
            bool& tick = State(first->ToPlayer()).selfHealTick;
            heal = std::max(1u, uint32(first->GetMaxHealth() * (tick ? SELF_HEAL_TICK : SELF_HEAL_NOW)));
            tick = false;
            return;
        }

        if (IsMe(first) || IsMe(second))
            heal = uint32(heal * HEAL_TAKEN);
    }

    // My damage
    void ModifyMeleeDamage(Unit* target, Unit* attacker, uint32& damage) override
    {
        if (IsMyAttack(attacker, target))
            damage = uint32(damage * DAMAGE_DONE);
        else if (IsHostileHitOnMe(attacker, target, nullptr))
            damage = uint32(damage * ArmorFactor(attacker, target,
                Unit::IsDamageReducedByArmor(attacker ? attacker->GetMeleeDamageSchoolMask() : SPELL_SCHOOL_MASK_NORMAL)));
    }

    void ModifySpellDamageTaken(Unit* target, Unit* attacker, int32& damage, SpellInfo const* spellInfo) override
    {
        if (damage > 0 && IsMyAttack(attacker, target))
            damage = int32(damage * DAMAGE_DONE);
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

        if (IsMyAttack(attacker, target))
            damage = uint32(damage * DAMAGE_DONE);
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
        PLAYERHOOK_ON_UPDATE,
        PLAYERHOOK_ON_AFTER_UPDATE_MAX_HEALTH,
        PLAYERHOOK_ON_AFTER_UPDATE_MAX_POWER,
        PLAYERHOOK_ON_BEFORE_LOOT_MONEY,
        PLAYERHOOK_ON_GIVE_REPUTATION,
        PLAYERHOOK_ON_BEFORE_UPDATE_SKILL,
        PLAYERHOOK_ON_UPDATE_FISHING_SKILL,
        PLAYERHOOK_ON_PLAYER_COMPLETE_QUEST,
        PLAYERHOOK_ON_AFTER_UPDATE_ATTACK_POWER_AND_DAMAGE
    }) { }

    // The self-heal is taught at each load and never saved: the core deletes saved spells of another
    // class. It has to be this hook: it comes before the action bars load, and they drop buttons of
    // unknown spells. addSpell and not learnSpell, which would teach a talent to one spec only.
    void OnPlayerLoadFromDB(Player* player) override
    {
        if (HasSelfHeal(player))
            player->addSpell(SELF_HEAL_SPELL, SPEC_MASK_ALL, true, true);
    }

    // Bonuses at each login; they aren't saved to the character
    void OnPlayerLogin(Player* player) override
    {
        if (!IsMe(player))
            return;

        if (ALWAYS_HIT)
            for (CombatRating rating : { CR_HIT_MELEE, CR_HIT_RANGED, CR_HIT_SPELL, CR_EXPERTISE })
                player->ApplyRatingMod(rating, 5000, true); // more than enough even at level 80

        State(player).honorToday = player->GetUInt32Value(PLAYER_FIELD_TODAY_CONTRIBUTION);
        ApplyBonuses(player);
    }

    void OnPlayerUpdate(Player* player, uint32 diff) override
    {
        if (!IsMe(player))
            return;

        uint32& timer = State(player).timer;
        timer += diff;
        if (timer < 1000)
            return;
        timer = 0;

        ApplyBonuses(player);
        GiveExtraHonor(player);
        AllowAllProfessions(player);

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

    // The same for mana and intellect
    void OnPlayerAfterUpdateMaxPower(Player* player, Powers& power, float& value) override
    {
        if (power != POWER_MANA || !IsMe(player) || player->GetCreatePowers(POWER_MANA) <= 0)
            return;

        float const intellect = player->GetStat(STAT_INTELLECT);
        value += (FromStat(intellect + MissingStat(player, STAT_INTELLECT), 15.0f) - FromStat(intellect, 15.0f))
            * player->GetPctModifierValue(UNIT_MOD_MANA, TOTAL_PCT);
    }

    // Looted money: the core splits it evenly in the group, here only my share gets more.
    // loot->gold is left alone, or the bots would get more too. A bot may be the one looting.
    void OnPlayerBeforeLootMoney(Player* looter, Loot* loot) override
    {
        if (!loot->gold || looter->GetMap()->IsDungeon()) // IsDungeon covers raids too
            return;

        Group* group = IsSharedLoot(looter) ? looter->GetGroup() : nullptr;
        if (!group)
        {
            GiveExtraMoney(looter, loot->gold);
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
                GiveExtraMoney(member, loot->gold / near);
    }

    // Quest money: computed as in Player::RewardQuest; money a quest charges (below 0) is left
    // alone. It has to be this hook: it is called only on turn-in, while
    // OnPlayerQuestComputeXP is also called each time a quest window opens.
    void OnPlayerCompleteQuest(Player* player, Quest const* quest) override
    {
        if (!IsMe(player) || player->GetMap()->IsDungeon())
            return;

        int32 money = quest->GetRewOrReqMoney(player->GetLevel());
        if (player->GetLevel() >= sWorld->getIntConfig(CONFIG_MAX_PLAYER_LEVEL)
            || sScriptMgr->OnPlayerShouldBeRewardedWithMoneyInsteadOfExp(player))
            money += int32(quest->GetRewMoneyMaxLevel());

        if (money > 0)
            GiveExtraMoney(player, uint32(money));
    }

    void OnPlayerGiveReputation(Player* player, int32 /*factionID*/, float& amount, ReputationSource /*source*/) override
    {
        if (amount > 0.0f && IsMe(player))
            amount *= REPUTATION;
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
    // as the skill grows. false = the core doesn't make its own attempt. chance < roll means junk.
    bool OnPlayerUpdateFishingSkill(Player* player, int32 /*skill*/, int32 /*zoneSkill*/, int32 chance, int32 roll) override
    {
        if (!FISHING_ALWAYS || chance < roll || !IsMe(player))
            return true;

        player->UpdateSkillPro(SKILL_FISHING, 1000, sWorld->getIntConfig(CONFIG_SKILL_GAIN_GATHERING));
        return false;
    }

    // Flat attack power bonuses
    void OnPlayerAfterUpdateAttackPowerAndDamage(Player* player, float& /*level*/, float& /*base*/, float& attPowerMod, float& /*mult*/, bool ranged) override
    {
        if (IsMe(player))
            attPowerMod += player->GetFlatModifierValue(ranged ? UNIT_MOD_ATTACK_POWER_RANGED : UNIT_MOD_ATTACK_POWER, TOTAL_VALUE)
                * (FLAT_BUFF_MULT - 1.0f);
    }

private:
    // As in WorldSession::HandleLootMoneyOpcode: items, remains and pickpocketing aren't shared
    static bool IsSharedLoot(Player* looter)
    {
        ObjectGuid const guid = looter->GetLootGUID();
        if (guid.IsGameObject())
            return true;

        Creature* creature = guid.IsCreatureOrVehicle() ? looter->GetMap()->GetCreature(guid) : nullptr;
        return creature && !creature->IsAlive();
    }

    static void GiveExtraMoney(Player* player, uint32 share)
    {
        uint32 const extra = uint32(share * (MONEY_MULT - 1.0f));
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
    static float WantedStatPct(Player const* player, uint8 stat)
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
    static float MissingStat(Player const* player, Stats stat)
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
        for (uint8 i = STAT_STRENGTH; i < MAX_STATS; ++i)
            if (SetTotalPct(player, UnitMods(UNIT_MOD_STAT_START + i), WantedStatPct(player, i)))
                player->UpdateStatBuffMod(Stats(i));

        float const armorFromAuras = player->GetTotalAuraMultiplierByMiscMask(SPELL_AURA_MOD_RESISTANCE_PCT, SPELL_SCHOOL_MASK_NORMAL);
        if (SetTotalPct(player, UNIT_MOD_ARMOR, armorFromAuras * ARMOR_MULT))
            player->UpdateResistanceBuffModsMod(SPELL_SCHOOL_NORMAL);

        ApplyRatings(player);
        ApplyBlockValue(player);
        ApplySpellPower(player);
    }

    static bool SetTotalPct(Player* player, UnitMods mod, float wanted)
    {
        if (std::fabs(player->GetPctModifierValue(mod, TOTAL_PCT) - wanted) < 0.001f)
            return false;

        player->SetStatPctModifier(mod, TOTAL_PCT, wanted);
        return true;
    }

    // Block, spell power and ratings all work the same way: subtract what was added before from
    // the current value to get the normal one, and compute the new bonus from that.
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

    // The self-heal always lands on me, whoever is targeted
    void OnSpellCheckCast(Spell* spell, bool /*strict*/, SpellCastResult& /*res*/) override
    {
        if (spell->GetSpellInfo()->Id != SELF_HEAL_SPELL || !spell->GetCaster())
            return;

        Unit* caster = spell->GetCaster()->ToUnit();
        if (HasSelfHeal(caster))
            spell->m_targets.SetUnitTarget(caster);
    }
};

void Addmod_double_damageScripts()
{
    new DoubleDamageUnitScript();
    new DoubleDamagePlayerScript();
    new DoubleDamageSpellScript();
}
