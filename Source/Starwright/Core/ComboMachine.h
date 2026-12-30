#pragma once
#include "SwMath.h"

namespace sw
{
/** What the caller must do after advancing the combo. */
enum class EComboEvent { None, SwingStarted, HitFrame, Finished };

struct FComboStep
{
	double Duration;   // whole swing, seconds
	double HitTime;    // when damage lands
	double CancelTime; // earliest moment the next swing may start
	double Damage;
	double Reach;
	double ArcDeg;     // half-angle of the damage cone
	double HitStop;    // freeze length on contact, real seconds
	double Lunge;      // forward impulse
	bool bGreatblade;
};

/**
 * Three-hit blade chain. Swings 1 and 2 use twin wrist-blades, swing 3 is the two-handed slam.
 * A press made during a swing is buffered, so mashing and careful timing both chain cleanly.
 */
class FComboMachine
{
public:
	static constexpr int NumSteps = 3;
	static constexpr double ChainGrace = 0.45; // time after a swing in which the chain can continue

	static const FComboStep& Step(int i)
	{
		static const FComboStep Steps[NumSteps] = {
			{0.38, 0.13, 0.24, 18, 260, 70, 0.045, 420, false},
			{0.42, 0.15, 0.27, 22, 270, 75, 0.055, 460, false},
			{0.80, 0.36, 0.62, 48, 360, 65, 0.110, 620, true},
		};
		return Steps[i];
	}

	bool IsSwinging() const { return Current >= 0; }
	int CurrentStep() const { return Current; }
	double Alpha() const { return Current < 0 ? 0 : Clamp01(Time / Step(Current).Duration); }

	/** Returns true when the press started a swing at once; otherwise it is buffered or dropped. */
	bool Press()
	{
		if (Current < 0)
		{
			Begin(GraceLeft > 0 ? NextStep : 0);
			return true;
		}
		bBuffered = true;
		return false;
	}

	/** Call every frame. Can report several events in one long frame, so drain it in a loop with dt = 0. */
	EComboEvent Tick(double dt)
	{
		if (bPendingStart) { bPendingStart = false; return EComboEvent::SwingStarted; }
		if (Current < 0)
		{
			GraceLeft = std::max(0.0, GraceLeft - dt);
			return EComboEvent::None;
		}
		Time += dt;
		const FComboStep& S = Step(Current);
		if (!bHitDone && Time >= S.HitTime) { bHitDone = true; return EComboEvent::HitFrame; }
		if (bBuffered && Time >= S.CancelTime && Current + 1 < NumSteps)
		{
			Begin(Current + 1);
			bPendingStart = false;
			return EComboEvent::SwingStarted;
		}
		if (Time >= S.Duration)
		{
			const bool bRestart = bBuffered;
			NextStep = (Current + 1) % NumSteps;
			GraceLeft = NextStep == 0 ? 0 : ChainGrace;
			Current = -1;
			bBuffered = false;
			if (bRestart) { Begin(NextStep); }
			return EComboEvent::Finished;
		}
		return EComboEvent::None;
	}

	void Cancel() { Current = -1; bBuffered = bPendingStart = false; GraceLeft = 0; NextStep = 0; }

private:
	void Begin(int i) { Current = i; Time = 0; bHitDone = bBuffered = false; bPendingStart = true; GraceLeft = 0; }

	int Current = -1, NextStep = 0;
	double Time = 0, GraceLeft = 0;
	bool bHitDone = false, bBuffered = false, bPendingStart = false;
};

/** Detects two presses inside a window; the pair is consumed so a triple tap is not two double taps. */
class FDoubleTap
{
public:
	explicit FDoubleTap(double InWindow = 0.28) : Window(InWindow) {}
	bool Press(double Now)
	{
		const bool bDouble = Last >= 0 && Now - Last <= Window;
		Last = bDouble ? -1 : Now;
		return bDouble;
	}
private:
	double Window, Last = -1;
};

/** Hold to block; the first moments after raising the ward are a parry that returns projectiles. */
class FWardState
{
public:
	static constexpr double ParryWindow = 0.22;
	static constexpr double ReRaiseDelay = 0.30; // stops button-mashing from parrying everything
	static constexpr double BlockedDamageScale = 0.2;

	void Raise(double Now)
	{
		bUp = true;
		RaisedAt = Now;
		bParryArmed = Now - LoweredAt >= ReRaiseDelay;
	}
	void Lower(double Now) { if (bUp) { bUp = false; LoweredAt = Now; } }
	bool IsUp() const { return bUp; }
	/** A quick tap still parries for the full window even though the button is already released. */
	bool IsParrying(double Now) const { return bParryArmed && Now - RaisedAt <= ParryWindow; }
	bool IsBlocking(double Now) const { return bUp || IsParrying(Now); }
private:
	bool bUp = false, bParryArmed = false;
	double RaisedAt = -100, LoweredAt = -100;
};
}
