#pragma once
#include "SwMath.h"

// Every humanoid in the game (hero, echoes, archivist, acolytes, Archon) shares this twelve-joint rig.
// Poses are plain functions of time, so blades line up with their hit frames by construction.
// Angles are (pitch, yaw, roll) in Unreal's convention: + pitch swings a hanging limb forward,
// + roll swings it to the character's left.
namespace sw
{
enum EJoint : int { Pelvis, Chest, Head, ArmUL, ArmLL, ArmUR, ArmLR, LegUL, LegLL, LegUR, LegLR, Tail, NumJoints };

struct FJointDef { const char* Name; int Parent; V3 Offset; };
inline const FJointDef& JointDef(int j)
{
	static const FJointDef Defs[NumJoints] = {
		{"Pelvis", -1, {0, 0, 95}}, {"Chest", Pelvis, {0, 0, 12}}, {"Head", Chest, {1, 0, 50}},
		{"ArmUL", Chest, {0, -21, 41}}, {"ArmLL", ArmUL, {0, 0, -29}}, {"ArmUR", Chest, {0, 21, 41}}, {"ArmLR", ArmUR, {0, 0, -29}},
		{"LegUL", Pelvis, {0, -9.5, -3}}, {"LegLL", LegUL, {0, 0, -43}}, {"LegUR", Pelvis, {0, 9.5, -3}}, {"LegLR", LegUR, {0, 0, -43}},
		{"Tail", Pelvis, {-8, 0, 2}},
	};
	return Defs[j];
}
constexpr double HandDrop = 30; // hand centre below the elbow joint

struct FPose
{
	V3 Root;          // pelvis offset
	V3 J[NumJoints];  // pitch, yaw, roll
};
inline FPose Blend(const FPose& A, const FPose& B, double t)
{
	FPose P;
	P.Root = Lerp(A.Root, B.Root, t);
	for (int i = 0; i < NumJoints; ++i) { P.J[i] = Lerp(A.J[i], B.J[i], t); }
	return P;
}

enum class EMove { Ground, Air, Dash, Float };
enum class EAct : int { None, Blade1, Blade2, Blade3, Ward, Cast, CastUp, Lash, Time, Hurt, Down, Claw, Throw, Slam, Beam, Bound, Count };

inline double ActDuration(EAct A)
{
	switch (A)
	{
	case EAct::Blade1: return 0.38; case EAct::Blade2: return 0.42; case EAct::Blade3: return 0.80;
	case EAct::Cast: return 0.45; case EAct::CastUp: return 0.75; case EAct::Lash: return 0.50; case EAct::Time: return 0.70;
	case EAct::Hurt: return 0.35; case EAct::Down: return 1.10; case EAct::Claw: return 0.70; case EAct::Throw: return 0.90;
	case EAct::Slam: return 1.30; default: return 1.0;
	}
}
/** Held poses stay until cleared; everything else plays once. */
inline bool ActHolds(EAct A) { return A == EAct::Ward || A == EAct::Down || A == EAct::Beam || A == EAct::Bound; }
/** Actions that own the legs as well as the upper body. */
inline bool ActFullBody(EAct A) { return A == EAct::Blade3 || A == EAct::Down || A == EAct::Slam || A == EAct::Hurt; }

/** Movement layer. Phase is in stride cycles, Speed01 is current speed over run speed. */
inline FPose MovePose(EMove M, double Time, double Phase, double Speed01)
{
	FPose P;
	const double B = std::sin(Time * 2.1);
	P.Root = {0, 0, B * 0.7 - 0.7};
	P.J[Chest] = {-2 + B * 1.2, 0, 0};
	P.J[Head] = {1 - B, 0, 0};
	P.J[ArmUL] = {5 + B * 2, 0, 11};   P.J[ArmLL] = {16, 0, 0};
	P.J[ArmUR] = {5 + B * 2, 0, -11};  P.J[ArmLR] = {16, 0, 0};
	P.J[LegUL] = {4, 0, 4};  P.J[LegLL] = {-6, 0, 0};
	P.J[LegUR] = {-3, 0, -5}; P.J[LegLR] = {-5, 0, 0};
	P.J[Tail] = {-4 + B * 2, 0, 0};
	if (M == EMove::Ground && Speed01 > 0.01)
	{
		FPose R;
		const double S = std::sin(Phase * 2 * Pi), C = std::cos(Phase * 2 * Pi);
		R.Root = {3, 0, -5 + std::abs(C) * 6};
		R.J[Pelvis] = {-7, S * 7, 0};
		R.J[Chest] = {-9, -S * 14, 0};
		R.J[Head] = {11, S * 7, 0};
		R.J[LegUL] = {S * 46 + 8, 0, 1};  R.J[LegLL] = {-24 - 48 * std::max(0.0, C), 0, 0};
		R.J[LegUR] = {-S * 46 + 8, 0, -1}; R.J[LegLR] = {-24 - 48 * std::max(0.0, -C), 0, 0};
		R.J[ArmUL] = {-S * 42 - 4, 0, 12}; R.J[ArmLL] = {62 - S * 16, 0, 0};
		R.J[ArmUR] = {S * 42 - 4, 0, -12}; R.J[ArmLR] = {62 + S * 16, 0, 0};
		R.J[Tail] = {-38 + S * 5, S * 8, 0};
		return Blend(P, R, Smooth(Speed01));
	}
	if (M == EMove::Air)
	{
		P.J[Pelvis] = {-6, 0, 0};
		P.J[LegUL] = {42, 0, 3}; P.J[LegLL] = {-68, 0, 0};
		P.J[LegUR] = {-8, 0, -3}; P.J[LegLR] = {-32, 0, 0};
		P.J[ArmUL] = {18, 0, 46}; P.J[ArmLL] = {30, 0, 0};
		P.J[ArmUR] = {-14, 0, -52}; P.J[ArmLR] = {26, 0, 0};
		P.J[Tail] = {-24 + B * 4, 0, 0};
	}
	else if (M == EMove::Dash)
	{
		P.J[Pelvis] = {-38, 0, 0}; P.J[Chest] = {-8, 0, 0}; P.J[Head] = {36, 0, 0};
		P.J[LegUL] = {-6, 0, 3}; P.J[LegLL] = {-22, 0, 0};
		P.J[LegUR] = {-20, 0, -3}; P.J[LegLR] = {-36, 0, 0};
		P.J[ArmUL] = {-32, 0, 24}; P.J[ArmLL] = {10, 0, 0};
		P.J[ArmUR] = {-32, 0, -24}; P.J[ArmLR] = {10, 0, 0};
		P.J[Tail] = {-52 + B * 6, 0, 0};
	}
	else if (M == EMove::Float)
	{
		// Acolytes and the Archon never touch the ground.
		P.Root = {0, 0, 14 + std::sin(Time * 1.7) * 6};
		P.J[Pelvis] = {-10 * Speed01, 0, std::sin(Time * 1.1) * 2};
		P.J[ArmUL] = {14, 0, 24 + B * 4}; P.J[ArmLL] = {34, 0, 0};
		P.J[ArmUR] = {14, 0, -24 - B * 4}; P.J[ArmLR] = {34, 0, 0};
		P.J[Tail] = {-10 - 24 * Speed01 + B * 4, 0, 0};
	}
	return P;
}

struct FPoseKey { double T; FPose P; };

/** Fills an upper-body key: chest, head, then left and right arm as shoulder + elbow. */
inline FPoseKey Key(double T, V3 C, V3 H, V3 UL, V3 LL, V3 UR, V3 LR)
{
	FPoseKey K; K.T = T;
	K.P.J[Chest] = C; K.P.J[Head] = H; K.P.J[ArmUL] = UL; K.P.J[ArmLL] = LL; K.P.J[ArmUR] = UR; K.P.J[ArmLR] = LR;
	return K;
}
inline FPoseKey Legs(FPoseKey K, V3 Root, V3 Pel, V3 UL, V3 LL, V3 UR, V3 LR, V3 T)
{
	K.P.Root = Root; K.P.J[Pelvis] = Pel; K.P.J[LegUL] = UL; K.P.J[LegLL] = LL; K.P.J[LegUR] = UR; K.P.J[LegLR] = LR; K.P.J[Tail] = T;
	return K;
}
template <int N>
inline FPose SampleKeys(const FPoseKey (&K)[N], double T)
{
	if (T <= K[0].T) { return K[0].P; }
	for (int i = 1; i < N; ++i)
	{
		if (T <= K[i].T) { return Blend(K[i - 1].P, K[i].P, Smooth((T - K[i - 1].T) / (K[i].T - K[i - 1].T))); }
	}
	return K[N - 1].P;
}

/** Action layer. T is seconds since the action began. Hit frames match FComboMachine::Step. */
inline FPose ActPose(EAct A, double T)
{
	const double W = std::sin(T * 5.0);
	switch (A)
	{
	case EAct::Blade1:
	{
		static const FPoseKey K[] = { // right blade: out to the right, cuts across to the left
			Key(0.00, {-2, 34, 0}, {0, -28, 0}, {20, 0, 26}, {50, 0, 0}, {34, 0, -96}, {52, 0, 0}),
			Key(0.13, {-10, -12, 0}, {4, 10, 0}, {-22, 0, 34}, {58, 0, 0}, {82, 0, -18}, {8, 0, 0}),
			Key(0.24, {-10, -42, 0}, {4, 32, 0}, {-34, 0, 34}, {62, 0, 0}, {70, 0, 44}, {22, 0, 0}),
			Key(0.38, {-4, -20, 0}, {2, 16, 0}, {4, 0, 20}, {40, 0, 0}, {40, 0, 10}, {40, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Blade2:
	{
		static const FPoseKey K[] = { // left blade answers, right trails behind
			Key(0.00, {-4, -40, 0}, {0, 32, 0}, {34, 0, 98}, {52, 0, 0}, {30, 0, 26}, {50, 0, 0}),
			Key(0.15, {-12, 12, 0}, {4, -10, 0}, {84, 0, 16}, {8, 0, 0}, {-20, 0, -30}, {58, 0, 0}),
			Key(0.27, {-12, 44, 0}, {4, -34, 0}, {72, 0, -44}, {20, 0, 0}, {-34, 0, -36}, {62, 0, 0}),
			Key(0.42, {-4, 18, 0}, {2, -14, 0}, {40, 0, -8}, {40, 0, 0}, {4, 0, -20}, {40, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Blade3:
	{
		static const FPoseKey K[] = { // both hands overhead, a small leap, then the floor
			Legs(Key(0.00, {8, 0, 0}, {6, 0, 0}, {110, 0, -14}, {60, 0, 0}, {110, 0, 14}, {60, 0, 0}), {0, 0, -8}, {-4, 0, 0}, {34, 0, 3}, {-56, 0, 0}, {10, 0, -3}, {-40, 0, 0}, {-10, 0, 0}),
			Legs(Key(0.20, {24, 0, 0}, {10, 0, 0}, {178, 0, -16}, {42, 0, 0}, {178, 0, 16}, {42, 0, 0}), {4, 0, 34}, {10, 0, 0}, {48, 0, 3}, {-86, 0, 0}, {-20, 0, -3}, {-50, 0, 0}, {-34, 0, 0}),
			Legs(Key(0.36, {-38, 0, 0}, {24, 0, 0}, {62, 0, -16}, {10, 0, 0}, {62, 0, 16}, {10, 0, 0}), {14, 0, -30}, {-16, 0, 0}, {70, 0, 6}, {-78, 0, 0}, {-26, 0, -6}, {-52, 0, 0}, {-52, 0, 0}),
			Legs(Key(0.60, {-36, 0, 0}, {24, 0, 0}, {54, 0, -16}, {12, 0, 0}, {54, 0, 16}, {12, 0, 0}), {14, 0, -32}, {-16, 0, 0}, {72, 0, 6}, {-80, 0, 0}, {-26, 0, -6}, {-54, 0, 0}, {-20, 0, 0}),
			Legs(Key(0.80, {-6, 0, 0}, {4, 0, 0}, {24, 0, 8}, {30, 0, 0}, {24, 0, -8}, {30, 0, 0}), {2, 0, -4}, {-3, 0, 0}, {14, 0, 4}, {-18, 0, 0}, {-6, 0, -5}, {-12, 0, 0}, {-6, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Ward:
		return Key(0, {-6, 0, 0}, {2, 0, 0}, {68, 0, 22}, {34, 0, 0}, {68, 0, -22}, {34 + W, 0, 0}).P;
	case EAct::Cast:
	{
		static const FPoseKey K[] = {
			Key(0.00, {0, 22, 0}, {0, -18, 0}, {12, 0, 22}, {46, 0, 0}, {40, 0, -20}, {104, 0, 0}),
			Key(0.14, {-8, -20, 0}, {4, 16, 0}, {-16, 0, 26}, {40, 0, 0}, {88, 0, -4}, {4, 0, 0}),
			Key(0.45, {-4, -8, 0}, {2, 6, 0}, {4, 0, 18}, {28, 0, 0}, {60, 0, -8}, {22, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::CastUp:
	{
		static const FPoseKey K[] = {
			Key(0.00, {-14, 0, 0}, {8, 0, 0}, {30, 0, 12}, {70, 0, 0}, {30, 0, -12}, {70, 0, 0}),
			Key(0.24, {14, 0, 0}, {16, 0, 0}, {150, 0, 26}, {14, 0, 0}, {150, 0, -26}, {14, 0, 0}),
			Key(0.55, {14, 0, 0}, {16, 0, 0}, {154, 0, 30}, {10, 0, 0}, {154, 0, -30}, {10, 0, 0}),
			Key(0.75, {0, 0, 0}, {4, 0, 0}, {40, 0, 16}, {30, 0, 0}, {40, 0, -16}, {30, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Lash:
	{
		static const FPoseKey K[] = {
			Key(0.00, {6, 40, 0}, {0, -34, 0}, {30, 0, 20}, {40, 0, 0}, {130, 0, -40}, {70, 0, 0}),
			Key(0.13, {-14, -24, 0}, {6, 20, 0}, {-24, 0, 30}, {40, 0, 0}, {92, 0, 2}, {2, 0, 0}),
			Key(0.32, {4, 26, 0}, {0, -22, 0}, {10, 0, 22}, {40, 0, 0}, {44, 0, -28}, {84, 0, 0}),
			Key(0.50, {-2, 6, 0}, {0, -4, 0}, {6, 0, 14}, {24, 0, 0}, {24, 0, -14}, {40, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Time:
	{
		static const FPoseKey K[] = { // hands meet at the chest, then turn the dial open
			Key(0.00, {-6, 0, 0}, {-8, 0, 0}, {44, 0, -18}, {86, 0, 0}, {44, 0, 18}, {86, 0, 0}),
			Key(0.22, {-6, 0, 0}, {-6, 0, 0}, {70, 0, -26}, {60, 0, 0}, {36, 0, 26}, {60, 0, 0}),
			Key(0.42, {8, 0, 0}, {6, 0, 0}, {82, 0, 72}, {18, 0, 0}, {82, 0, -72}, {18, 0, 0}),
			Key(0.70, {0, 0, 0}, {0, 0, 0}, {24, 0, 20}, {28, 0, 0}, {24, 0, -20}, {28, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Hurt:
	{
		static const FPoseKey K[] = {
			Legs(Key(0.00, {18, 14, 6}, {-22, 0, 8}, {24, 0, 40}, {30, 0, 0}, {24, 0, -40}, {30, 0, 0}), {-8, 0, -6}, {12, 0, 0}, {22, 0, 4}, {-20, 0, 0}, {-14, 0, -6}, {-18, 0, 0}, {-4, 0, 0}),
			Legs(Key(0.35, {-2, 0, 0}, {1, 0, 0}, {6, 0, 12}, {18, 0, 0}, {6, 0, -12}, {18, 0, 0}), {0, 0, -1}, {0, 0, 0}, {4, 0, 4}, {-6, 0, 0}, {-3, 0, -5}, {-5, 0, 0}, {-4, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Down:
	{
		static const FPoseKey K[] = {
			Legs(Key(0.00, {16, 0, 0}, {-18, 0, 0}, {20, 0, 40}, {20, 0, 0}, {20, 0, -40}, {20, 0, 0}), {0, 0, 0}, {6, 0, 0}, {10, 0, 4}, {-20, 0, 0}, {-6, 0, -5}, {-14, 0, 0}, {-6, 0, 0}),
			Legs(Key(0.45, {-24, 0, 0}, {-26, 0, 0}, {10, 0, 14}, {12, 0, 0}, {10, 0, -14}, {12, 0, 0}), {4, 0, -46}, {-4, 0, 0}, {4, 0, 6}, {-92, 0, 0}, {0, 0, -6}, {-90, 0, 0}, {-30, 0, 0}),
			Legs(Key(1.10, {-34, 0, 0}, {-34, 0, 0}, {26, 0, 10}, {8, 0, 0}, {26, 0, -10}, {8, 0, 0}), {8, 0, -50}, {-12, 0, 0}, {12, 0, 6}, {-100, 0, 0}, {8, 0, -6}, {-98, 0, 0}, {-34, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Claw:
	{
		static const FPoseKey K[] = { // long wind-up so the player can read it
			Key(0.00, {4, 0, 0}, {0, 0, 0}, {30, 0, 30}, {40, 0, 0}, {30, 0, -30}, {40, 0, 0}),
			Key(0.36, {18, 30, 0}, {-6, -24, 0}, {40, 0, 50}, {40, 0, 0}, {160, 0, -50}, {48, 0, 0}),
			Key(0.46, {-30, -26, 0}, {20, 18, 0}, {-10, 0, 40}, {40, 0, 0}, {58, 0, 20}, {8, 0, 0}),
			Key(0.70, {-4, 0, 0}, {0, 0, 0}, {14, 0, 24}, {34, 0, 0}, {14, 0, -24}, {34, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Throw:
	{
		static const FPoseKey K[] = {
			Key(0.00, {-4, 0, 0}, {0, 0, 0}, {50, 0, -10}, {80, 0, 0}, {50, 0, 10}, {80, 0, 0}),
			Key(0.50, {14, 0, 0}, {2, 0, 0}, {60, 0, -14}, {110, 0, 0}, {60, 0, 14}, {110, 0, 0}),
			Key(0.60, {-16, 0, 0}, {8, 0, 0}, {92, 0, -6}, {4, 0, 0}, {92, 0, 6}, {4, 0, 0}),
			Key(0.90, {-2, 0, 0}, {0, 0, 0}, {20, 0, 22}, {34, 0, 0}, {20, 0, -22}, {34, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Slam:
	{
		static const FPoseKey K[] = { // the Archon telegraphs for 0.8 s before the blow
			Legs(Key(0.00, {4, 0, 0}, {0, 0, 0}, {60, 0, 20}, {40, 0, 0}, {60, 0, -20}, {40, 0, 0}), {0, 0, 14}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {-10, 0, 0}),
			Legs(Key(0.70, {26, 0, 0}, {10, 0, 0}, {172, 0, 10}, {30, 0, 0}, {172, 0, -10}, {30, 0, 0}), {-6, 0, 58}, {12, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {-30, 0, 0}),
			Legs(Key(0.80, {-46, 0, 0}, {30, 0, 0}, {56, 0, 8}, {6, 0, 0}, {56, 0, -8}, {6, 0, 0}), {16, 0, -14}, {-20, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {-44, 0, 0}),
			Legs(Key(1.30, {-6, 0, 0}, {4, 0, 0}, {20, 0, 24}, {34, 0, 0}, {20, 0, -24}, {34, 0, 0}), {0, 0, 12}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {-12, 0, 0})};
		return SampleKeys(K, T);
	}
	case EAct::Beam:
		return Key(0, {-6 + W, 0, 0}, {4, 0, 0}, {86, 0, -10}, {6, 0, 0}, {86, 0, 10}, {6, 0, 0}).P;
	case EAct::Bound:
		return Key(0, {-10, W * 6, 0}, {-12, -W * 8, 0}, {4, 0, -6}, {30, 0, 0}, {4, 0, 6}, {30, 0, 0}).P;
	default: return {};
	}
}

/** How strongly the action layer covers the movement layer: quick in, softer out. */
inline double ActWeight(EAct A, double T)
{
	if (A == EAct::None) { return 0; }
	const double In = Smooth(T / 0.06);
	return ActHolds(A) ? In : In * Smooth((ActDuration(A) - T) / 0.14);
}
inline FPose Layer(const FPose& Move, EAct A, double T)
{
	const double W = ActWeight(A, T);
	if (W <= 0) { return Move; }
	const FPose Act = ActPose(A, T);
	FPose Out = Blend(Move, Act, W);
	if (!ActFullBody(A))
	{
		Out.Root = Move.Root;
		for (int j : {int(Pelvis), int(LegUL), int(LegLL), int(LegUR), int(LegLR), int(Tail)}) { Out.J[j] = Move.J[j]; }
	}
	return Out;
}
}
