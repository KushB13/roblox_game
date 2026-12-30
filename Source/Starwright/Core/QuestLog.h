#pragma once
#include <vector>

namespace sw
{
enum class EQuestEvent : int { BladeHit, TimeFreeze, SkyStepsLearned, IslandReached, TomeClaimed, WaveCleared, SpellKill, EchoesCast, BossPhase, BossDefeated };

struct FObjective { EQuestEvent Event; const char* Text; int Goal; int Progress = 0; bool Done() const { return Progress >= Goal; } };
struct FQuest { const char* Title; std::vector<FObjective> Objectives; bool Done() const { for (const FObjective& O : Objectives) { if (!O.Done()) { return false; } } return true; } };

/**
 * Three quests in order. Tome claims are counted from the first moment, because a player can
 * explore ahead; everything else only counts while its quest is active.
 */
class FQuestLog
{
public:
	FQuestLog()
	{
		Quests = {
			{"The Sorcerer's Arsenal", {
				{EQuestEvent::BladeHit, "Land blade hits on training wisps", 6},
				{EQuestEvent::TimeFreeze, "Freeze a foe with the Stillness Dome (T)", 1},
				{EQuestEvent::SkyStepsLearned, "Take the Sky-Steps tome from the courtyard shrine", 1},
				{EQuestEvent::IslandReached, "Climb to the high island with Runic Sky-Steps (R)", 1},
				{EQuestEvent::TomeClaimed, "Claim your first combat tome", 1}}},
			{"Master the Forbidden Arts", {
				{EQuestEvent::TomeClaimed, "Collect all three combat tomes", 3},
				{EQuestEvent::WaveCleared, "Break the Shadow Acolyte waves in the arena", 3},
				{EQuestEvent::SpellKill, "Defeat Acolytes with tome spells", 4},
				{EQuestEvent::EchoesCast, "Fight beside your Parallax Echoes (C)", 1}}},
			{"Seal the Rift", {
				{EQuestEvent::BossPhase, "Break the Dread Archon's shells", 2},
				{EQuestEvent::BossDefeated, "Defeat the Dread Archon", 1}}},
		};
	}

	/** Returns true when this event completed the active quest. */
	bool Notify(EQuestEvent E, int Amount = 1)
	{
		for (int q = Active; q < Num(); ++q)
		{
			if (q != Active && E != EQuestEvent::TomeClaimed) { continue; }
			for (FObjective& O : Quests[q].Objectives)
			{
				if (O.Event == E && !O.Done()) { O.Progress += Amount; if (O.Progress > O.Goal) { O.Progress = O.Goal; } }
			}
		}
		if (Active < Num() && Quests[Active].Done()) { ++Active; return true; }
		return false;
	}
	int ActiveIndex() const { return Active; }
	int Num() const { return static_cast<int>(Quests.size()); }
	bool AllDone() const { return Active >= Num(); }
	const FQuest& Quest(int i) const { return Quests[i]; }
	const FQuest* ActiveQuest() const { return AllDone() ? nullptr : &Quests[Active]; }
private:
	std::vector<FQuest> Quests;
	int Active = 0;
};
}
