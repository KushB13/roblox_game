#pragma once
#include "SwMath.h"

namespace sw
{
struct FRewindSample { double Time = 0; V3 Pos; double Yaw = 0; double Health = 0; };

/** Fixed-size ring of the last few seconds of the player's state. Never allocates. */
template <int Capacity>
class TRewindBuffer
{
public:
	explicit TRewindBuffer(double InSeconds = 4.0) : Seconds(InSeconds) {}

	/** Records at most Capacity samples per window, whatever the frame rate. */
	void Record(const FRewindSample& S)
	{
		if (Count > 0 && S.Time - Newest().Time < Seconds / (Capacity - 1)) { return; }
		Head = (Head + 1) % Capacity;
		Data[Head] = S;
		Count = std::min(Count + 1, Capacity);
	}
	void Clear() { Count = 0; Head = -1; }
	int Num() const { return Count; }

	/** i = 0 is the newest sample. */
	const FRewindSample& Get(int i) const { return Data[((Head - i) % Capacity + Capacity) % Capacity]; }
	const FRewindSample& Newest() const { return Get(0); }

	/** Seconds of history available, capped at the window. */
	double Span(double Now) const { return Count == 0 ? 0 : std::min(Seconds, Now - Get(Count - 1).Time); }

	/** State `Ago` seconds before Now, interpolated between samples and clamped to the recorded range. */
	bool SampleAgo(double Now, double Ago, FRewindSample& Out) const
	{
		if (Count == 0) { return false; }
		const double T = Now - std::min(Ago, Seconds); // slow frame rates can leave older samples in the ring
		if (T >= Newest().Time) { Out = Newest(); return true; }
		for (int i = 1; i < Count; ++i)
		{
			const FRewindSample& Old = Get(i);
			if (Old.Time <= T)
			{
				const FRewindSample& New = Get(i - 1);
				const double A = (T - Old.Time) / std::max(1e-9, New.Time - Old.Time);
				Out = {T, Lerp(Old.Pos, New.Pos, A), LerpDeg(Old.Yaw, New.Yaw, A), Lerp(Old.Health, New.Health, A)};
				return true;
			}
		}
		Out = Get(Count - 1);
		return true;
	}
private:
	FRewindSample Data[Capacity];
	double Seconds;
	int Head = -1, Count = 0;
};

/** Plays history backwards: 4 s of recording unwinds in 1.1 s, easing in and out. */
struct FRewindPlayback
{
	static constexpr double PlaySeconds = 1.1;
	double StartNow = 0, Span = 0, Elapsed = 0;
	bool bActive = false;

	void Begin(double Now, double InSpan) { StartNow = Now; Span = InSpan; Elapsed = 0; bActive = Span > 0.05; }
	/** Returns how many seconds before StartNow to show. Clears bActive on the last frame. */
	double Advance(double dt)
	{
		Elapsed += dt;
		if (Elapsed >= PlaySeconds) { bActive = false; }
		return Span * Smooth(Elapsed / PlaySeconds);
	}
};
}
