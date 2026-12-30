#pragma once
#include "SwMath.h"

namespace sw
{
/** Arena waves. A wave starts after a short breather once the previous one is dead. */
class FWaveDirector
{
public:
	static constexpr int NumWaves = 3;
	static constexpr double Breather = 3.0;
	static int WaveSize(int i) { static const int Sizes[NumWaves] = {3, 5, 6}; return Sizes[i]; }
	static int WaveCasters(int i) { static const int Casters[NumWaves] = {1, 2, 3}; return Casters[i]; }

	void Start() { if (State == EState::Idle) { State = EState::Waiting; Timer = 1.0; } }
	bool IsRunning() const { return State == EState::Waiting || State == EState::Fighting; }
	bool AllCleared() const { return State == EState::Done; }
	int Wave() const { return Index; }

	/** Returns the index of a wave to spawn now, or -1. bCleared is set on the frame a wave dies. */
	int Tick(double dt, int Alive, bool& bCleared)
	{
		bCleared = false;
		if (State == EState::Waiting)
		{
			Timer -= dt;
			if (Timer <= 0) { State = EState::Fighting; return Index; }
		}
		else if (State == EState::Fighting && Alive == 0)
		{
			bCleared = true;
			++Index;
			State = Index >= NumWaves ? EState::Done : EState::Waiting;
			Timer = Breather;
		}
		return -1;
	}
private:
	enum class EState { Idle, Waiting, Fighting, Done };
	EState State = EState::Idle;
	int Index = 0;
	double Timer = 0;
};

enum class EBossAttack { None, OrbFan, GroundSlam, SummonAcolytes, RiftBeam, BlinkStrike };

/**
 * The Dread Archon. Three phases at 66% and 33% health. Attacks follow a fixed rota per phase,
 * so a player can learn them, and the gap between them shortens each phase.
 */
class FBossBrain
{
public:
	static constexpr double StaggerTime = 2.5;
	int Phase() const { return CurrentPhase; }
	bool IsStaggered() const { return Stagger > 0; }

	/** Returns true when this damage broke a shell and moved the fight on a phase. */
	bool OnHealth(double Fraction)
	{
		const int Wanted = Fraction > 0.66 ? 0 : Fraction > 0.33 ? 1 : 2;
		if (Wanted <= CurrentPhase) { return false; }
		++CurrentPhase; // one at a time: a huge hit cannot skip a phase
		Stagger = StaggerTime;
		Rota = 0;
		Cool = 0.5;
		return true;
	}
	/** Health cannot fall through the floor of the current phase in one blow. */
	double HealthFloor() const { return CurrentPhase == 0 ? 0.65 : CurrentPhase == 1 ? 0.32 : 0.0; }

	EBossAttack Tick(double dt)
	{
		if (Stagger > 0) { Stagger -= dt; return EBossAttack::None; }
		Cool -= dt;
		if (Cool > 0) { return EBossAttack::None; }
		static const EBossAttack Rotas[3][4] = {
			{EBossAttack::OrbFan, EBossAttack::GroundSlam, EBossAttack::OrbFan, EBossAttack::BlinkStrike},
			{EBossAttack::SummonAcolytes, EBossAttack::OrbFan, EBossAttack::BlinkStrike, EBossAttack::GroundSlam},
			{EBossAttack::RiftBeam, EBossAttack::BlinkStrike, EBossAttack::GroundSlam, EBossAttack::OrbFan},
		};
		static const double Gap[3] = {3.2, 2.7, 2.1};
		Cool = Gap[CurrentPhase];
		const EBossAttack A = Rotas[CurrentPhase][Rota];
		Rota = (Rota + 1) % 4;
		return A;
	}
private:
	int CurrentPhase = 0, Rota = 0;
	double Cool = 2.0, Stagger = 0;
};
}
