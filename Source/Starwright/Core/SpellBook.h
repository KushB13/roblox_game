#pragma once
#include "SwMath.h"

namespace sw
{
/** Every castable power. The first group is known from the start; the last four are locked behind tomes. */
enum class ESpell : int { Blades, Wards, Lash, Gates, Echoes, Hourwheel, GravityWell, PrismShatter, SpearBarrage, SkySteps, Count };
constexpr int NumSpells = static_cast<int>(ESpell::Count);

struct FSpellInfo
{
	const char* Name;
	const char* Key;
	const char* Blurb;
	double Cooldown;
	bool bNeedsTome;
	float R, G, B;
};

inline const FSpellInfo& SpellInfo(ESpell S)
{
	static const FSpellInfo Infos[NumSpells] = {
		{"Zenith Blades", "LMB", "Three-hit starglass combo", 0, false, 0.10f, 0.95f, 0.80f},
		{"Halo Wards", "RMB", "Hold to block, tap to parry", 0, false, 0.45f, 0.75f, 1.00f},
		{"Comet Lash", "E", "Grapple anchors, bind and yank foes", 4, false, 1.00f, 0.72f, 0.20f},
		{"Eclipse Gates", "Q", "Linked doorways across the arena", 9, false, 0.70f, 0.72f, 1.00f},
		{"Parallax Echoes", "C", "Three selves mirror your blades", 16, false, 0.35f, 0.40f, 1.00f},
		{"The Hourwheel", "T", "Stillness Dome / Unwind", 12, false, 1.00f, 0.38f, 0.66f},
		{"Astral Gravity Well", "1", "Drags everything inward, then bursts", 14, true, 0.62f, 0.24f, 1.00f},
		{"Mirror-Prism Shatter", "2", "Encase nearby foes in glass, then break it", 12, true, 0.80f, 0.98f, 1.00f},
		{"Celestial Spear Barrage", "3", "Six golden spears from above", 15, true, 1.00f, 0.84f, 0.30f},
		{"Runic Sky-Steps", "R", "Five solid steps up into the air", 5, true, 1.00f, 0.90f, 0.45f},
	};
	return Infos[static_cast<int>(S)];
}

/** Which spells are known and when each is ready again. */
class FSpellBook
{
public:
	bool IsUnlocked(ESpell S) const { return !SpellInfo(S).bNeedsTome || bLearned[Idx(S)]; }
	/** Returns true only the first time, so a tome cannot be claimed twice. */
	bool Unlock(ESpell S)
	{
		if (IsUnlocked(S)) { return false; }
		bLearned[Idx(S)] = true;
		return true;
	}
	double Remaining(ESpell S, double Now) const { return std::max(0.0, ReadyAt[Idx(S)] - Now); }
	bool IsReady(ESpell S, double Now) const { return IsUnlocked(S) && Remaining(S, Now) <= 0; }
	/** Checks and pays the cooldown in one step. */
	bool TryCast(ESpell S, double Now)
	{
		if (!IsReady(S, Now)) { return false; }
		ReadyAt[Idx(S)] = Now + SpellInfo(S).Cooldown;
		return true;
	}
	/** Gives the cooldown back when a cast found no valid target. */
	void Refund(ESpell S) { ReadyAt[Idx(S)] = 0; }
	int NumTomesClaimed() const { int N = 0; for (bool b : bLearned) { N += b ? 1 : 0; } return N; }
private:
	static int Idx(ESpell S) { return static_cast<int>(S); }
	bool bLearned[NumSpells] = {};
	double ReadyAt[NumSpells] = {};
};
}
