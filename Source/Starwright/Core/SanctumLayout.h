#pragma once
#include <vector>
#include "SpellBook.h"

// The whole Astral Sanctum as data, in centimetres. Z is always the walkable top surface.
// ASwSanctumBuilder turns it into actors; Tests/core_tests.cpp proves every island can be reached.
namespace sw
{
/** Player movement limits. The character reads these, so the reachability test and the game agree. */
struct FMoveTuning
{
	static constexpr double RunSpeed = 640, JumpZ = 640, Gravity = 1370;
	static constexpr double DashSpeed = 1700, DashTime = 0.34, HoverTime = 0.55, HoverSpeed = 520;
	static constexpr int StepCount = 5;
	static constexpr double StepFirst = 170, StepSpacing = 165, StepRise = 110, StepHalf = 85, StepLife = 14;
	static constexpr double LashRange = 1900;
	static constexpr double CapsuleStep = 45;

	static constexpr double JumpHeight() { return JumpZ * JumpZ / (2 * Gravity); }
	static constexpr double JumpGap() { return RunSpeed * 2 * JumpZ / Gravity * 0.8; }
	static constexpr double DashGap() { return DashSpeed * DashTime + HoverSpeed * HoverTime; }
	static constexpr double StepsGap() { return StepFirst + StepSpacing * (StepCount - 1) + StepHalf; }
	static constexpr double StepsRise() { return StepRise * StepCount; }
};

enum class EIsle : int { Courtyard, Shrine, Arena, RiftTerrace, Lantern, MirrorHollow, SpearPerch, Count };

struct FIsle { const char* Name; V3 Top; double Radius; double Depth; };
struct FStairs { V3 From, To; double Width; int Steps; };
struct FTome { ESpell Spell; EIsle Isle; V3 Offset; };
struct FProp { const char* Mesh; V3 Pos; double Yaw; double Scale; bool bBlocks; };
enum class ERoute { Stairs, Jump, SkySteps, Lash };
struct FLink { EIsle From, To; ERoute How; };

struct FLayout
{
	std::vector<FIsle> Isles;
	std::vector<FStairs> Stairs;
	std::vector<FTome> Tomes;
	std::vector<FProp> Props;
	std::vector<V3> Anchors;       // Comet Lash grapple points
	std::vector<V3> Wisps;         // training targets
	std::vector<V3> WaveSpawns;
	std::vector<FLink> Links;
	V3 PlayerStart, Mentor, BossSpawn;
	double PlayerYaw = 0, MentorYaw = 0;
	double KillZ = -1800;

	const FIsle& Isle(EIsle I) const { return Isles[static_cast<int>(I)]; }
	V3 TomePos(const FTome& T) const { return Isle(T.Isle).Top + T.Offset; }
};

inline FLayout MakeLayout()
{
	FLayout L;
	L.Isles = {
		{"Courtyard",     {-4000, 0, 0},       1400, 900},
		{"Dawn Shrine",   {-4000, -2030, 115},  460, 420},
		{"Ritual Arena",  {0, 0, 300},         1900, 1200},
		{"Rift Terrace",  {2950, 0, 520},       720, 700},
		{"Lantern Isle",  {-4000, 2690, 480},   600, 620},
		{"Mirror Hollow", {-5740, 3190, 930},   500, 520},
		{"Spear Perch",   {-2150, 3850, 800},   500, 560},
	};
	L.Stairs = {
		{{-2700, 0, 0}, {-1840, 0, 300}, 520, 9},
		{{1800, 0, 300}, {2330, 0, 520}, 420, 6},
	};
	L.Tomes = {
		{ESpell::SkySteps,     EIsle::Shrine,       {0, -160, 0}},
		{ESpell::GravityWell,  EIsle::Lantern,      {0, 260, 0}},
		{ESpell::PrismShatter, EIsle::MirrorHollow, {-220, 120, 0}},
		{ESpell::SpearBarrage, EIsle::SpearPerch,   {180, 180, 0}},
	};
	L.Links = {
		{EIsle::Courtyard, EIsle::Shrine, ERoute::Jump},
		{EIsle::Courtyard, EIsle::Arena, ERoute::Stairs},
		{EIsle::Arena, EIsle::RiftTerrace, ERoute::Stairs},
		{EIsle::Courtyard, EIsle::Lantern, ERoute::SkySteps},
		{EIsle::Lantern, EIsle::MirrorHollow, ERoute::SkySteps},
		{EIsle::Lantern, EIsle::SpearPerch, ERoute::Lash},
	};
	L.Anchors = {{-3080, 3280, 1130}, {-1300, 1500, 900}, {-1300, -1500, 900}, {1300, 1300, 950}, {1300, -1300, 950}};
	L.Wisps = {{-3500, -500, 110}, {-3350, 0, 110}, {-3500, 500, 110}};
	L.WaveSpawns = {{1100, 900, 300}, {1100, -900, 300}, {1400, 0, 300}, {-200, 1350, 300}, {-200, -1350, 300}, {700, 1300, 300}};
	L.PlayerStart = {-5000, 0, 100};
	L.Mentor = {-4350, 620, 0};
	L.MentorYaw = -120;
	L.BossSpawn = {900, 0, 300};

	// Courtyard ring of pillars, leaving the ways out clear.
	for (int i = 0; i < 12; ++i)
	{
		const double A = 15 + i * 30.0;
		const V3 P = L.Isle(EIsle::Courtyard).Top + RotateYaw({1230, 0, 0}, A);
		const bool bGap = std::abs(WrapDeg(A)) < 20 || std::abs(WrapDeg(A - 90)) < 20 || std::abs(WrapDeg(A + 90)) < 20;
		if (!bGap) { L.Props.push_back({i % 3 == 0 ? "PillarBroken" : "Pillar", P, A, 1.0, true}); }
	}
	// Arena: eight sentinels at the rim looking in, and the ritual dial set into the floor.
	for (int i = 0; i < 8; ++i)
	{
		const double A = 22.5 + i * 45.0;
		L.Props.push_back({"Statue", L.Isle(EIsle::Arena).Top + RotateYaw({1700, 0, 0}, A), WrapDeg(A + 180), 1.25, true});
	}
	L.Props.push_back({"ArenaDial", L.Isle(EIsle::Arena).Top + V3(0, 0, 1), 0, 1.0, false});
	L.Props.push_back({"ArenaDial", L.Isle(EIsle::Courtyard).Top + V3(0, 0, 1), 0, 0.55, false});
	L.Props.push_back({"RiftArch", L.Isle(EIsle::RiftTerrace).Top + V3(220, 0, 0), 180, 1.0, true});
	L.Props.push_back({"Arch", {-2780, 0, 0}, 0, 1.0, false});
	L.Props.push_back({"Arch", {-4000, -1290, 0}, 90, 0.8, false});
	for (const V3& P : {V3(-4300, -1980, 115), V3(-3700, -1980, 115), V3(-4330, 2560, 480), V3(-3670, 2560, 480),
		V3(-5450, 3400, 930), V3(-1880, 3560, 800), V3(-2450, 4080, 800), V3(-4700, -760, 0), V3(-4700, 760, 0)})
	{
		L.Props.push_back({"Lantern", P, 0, 1.0, true});
	}
	// Mirror Hollow is tucked behind tall crystals, so it reads as a secret from below.
	for (const V3& P : {V3(-5420, 2850, 930), V3(-5300, 3080, 930), V3(-5600, 2760, 930)})
	{
		L.Props.push_back({"Crystal", P, P.x, 1.6, true});
	}
	return L;
}
}
