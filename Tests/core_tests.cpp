// Unit tests for the engine-free gameplay core. Run with Tests/run_tests.sh.
#include <cstdio>
#include <set>
#include "../Source/Starwright/Core/ComboMachine.h"
#include "../Source/Starwright/Core/RewindBuffer.h"
#include "../Source/Starwright/Core/GateMath.h"
#include "../Source/Starwright/Core/SpellBook.h"
#include "../Source/Starwright/Core/QuestLog.h"
#include "../Source/Starwright/Core/BattleDirector.h"
#include "../Source/Starwright/Core/SanctumLayout.h"
#include "../Source/Starwright/Core/PoseLibrary.h"

using namespace sw;
static int Checks = 0, Failures = 0;
#define CHECK(c) do { ++Checks; if (!(c)) { ++Failures; std::printf("  FAIL %s:%d  %s\n", __FILE__, __LINE__, #c); } } while (0)
static bool Near(double a, double b, double e = 1e-6) { return std::abs(a - b) <= e; }

struct FComboLog { int Starts = 0, Hits = 0, Ends = 0; std::vector<int> HitSteps; };
static void Run(FComboMachine& C, FComboLog& L, double Seconds, double dt)
{
	for (double t = 0; t < Seconds; t += dt)
	{
		double Step = dt;
		for (EComboEvent E; (E = C.Tick(Step)) != EComboEvent::None; Step = 0)
		{
			if (E == EComboEvent::SwingStarted) { ++L.Starts; }
			if (E == EComboEvent::HitFrame) { ++L.Hits; L.HitSteps.push_back(C.CurrentStep()); }
			if (E == EComboEvent::Finished) { ++L.Ends; }
		}
	}
}

static void TestCombo()
{
	for (double dt : {1 / 240.0, 1 / 60.0, 1 / 30.0, 1 / 12.0})
	{
		FComboMachine C; FComboLog L;
		CHECK(C.Press());
		Run(C, L, 0.05, dt); CHECK(!C.Press());
		Run(C, L, 0.30, dt); CHECK(!C.Press());
		Run(C, L, 2.0, dt);
		CHECK(L.Starts == 3 && L.Hits == 3);
		CHECK((L.HitSteps == std::vector<int>{0, 1, 2}));
		CHECK(!C.IsSwinging());
	}
	{ // one press is one swing; a press inside the grace window continues, a late one restarts
		FComboMachine C; FComboLog L; C.Press(); Run(C, L, 0.5, 1 / 60.0);
		CHECK(L.Hits == 1); C.Press(); Run(C, L, 0.5, 1 / 60.0); CHECK(L.HitSteps.back() == 1);
		Run(C, L, 1.0, 1 / 60.0); C.Press(); Run(C, L, 0.5, 1 / 60.0); CHECK(L.HitSteps.back() == 0);
	}
	CHECK(FComboMachine::Step(2).bGreatblade && !FComboMachine::Step(0).bGreatblade && !FComboMachine::Step(1).bGreatblade);
	{ FDoubleTap D; CHECK(!D.Press(1.0)); CHECK(D.Press(1.2)); CHECK(!D.Press(1.3)); CHECK(!D.Press(2.0)); }
	{
		FWardState W; W.Raise(1.0); W.Lower(1.05);
		CHECK(W.IsParrying(1.2) && !W.IsParrying(1.3));
		W.Raise(1.1); CHECK(!W.IsParrying(1.12) && W.IsBlocking(1.12)); W.Lower(1.2);
		W.Raise(2.0); CHECK(W.IsParrying(2.1)); CHECK(!W.IsParrying(2.5) && W.IsBlocking(2.5));
	}
}

static void TestRewind()
{
	for (double Fps : {24.0, 60.0, 240.0})
	{
		TRewindBuffer<128> B(4.0);
		double Now = 0;
		for (; Now < 11; Now += 1 / Fps) { B.Record({Now, {Now * 100, 0, 0}, WrapDeg(Now * 90), 100 - Now}); }
		Now -= 1 / Fps;
		CHECK(B.Span(Now) > 3.85 && B.Span(Now) <= 4.0);
		FRewindSample S;
		for (double Ago : {0.5, 1.7, 3.8})
		{
			CHECK(B.SampleAgo(Now, Ago, S));
			CHECK(Near(S.Pos.x, (Now - Ago) * 100, 0.5) && Near(S.Health, 100 - (Now - Ago), 0.05));
			CHECK(std::abs(WrapDeg(S.Yaw - (Now - Ago) * 90)) < 0.5);
		}
		CHECK(B.SampleAgo(Now, 99, S) && S.Pos.x >= (Now - 4.3) * 100);
	}
	TRewindBuffer<8> E(4.0); FRewindSample S; CHECK(!E.SampleAgo(1, 1, S) && E.Span(1) == 0);
	FRewindPlayback P; P.Begin(10, 4.0); double Last = 0; int Frames = 0;
	while (P.bActive) { const double A = P.Advance(1 / 60.0); CHECK(A >= Last); Last = A; ++Frames; }
	CHECK(Near(Last, 4.0) && Frames >= 65 && Frames <= 68);
	P.Begin(10, 0); CHECK(!P.bActive);
}

static void TestGates()
{
	const FGateFrame A{{0, 0, 150}, 180}, B{{1000, 500, 450}, 90};
	const V3 In = MapDirThroughGate({1, 0, 0}, A, B); // walking +X into A, which faces -X
	CHECK(Near(In.x, 0, 1e-9) && Near(In.y, 1, 1e-9)); // leaves along B's facing
	const V3 P = MapPointThroughGate({-10, 30, 100}, A, B);
	const V3 Back = MapPointThroughGate(P, B, A);
	CHECK(Near(Back.x, -10) && Near(Back.y, 30) && Near(Back.z, 100) && Near(P.z, 400));
	CHECK(CrossesGate({-50, 0, 150}, {50, 0, 150}, A) && !CrossesGate({50, 0, 150}, {-50, 0, 150}, A));
	CHECK(!CrossesGate({-50, 300, 150}, {50, 300, 150}, A));
	CHECK(CrossesGate({-5000, 0, 150}, {5000, 0, 150}, A)); // a fast projectile cannot tunnel past
}

static void TestSpells()
{
	FSpellBook B;
	CHECK(B.IsUnlocked(ESpell::Blades) && !B.IsUnlocked(ESpell::GravityWell) && !B.TryCast(ESpell::GravityWell, 0));
	CHECK(B.Unlock(ESpell::GravityWell) && !B.Unlock(ESpell::GravityWell) && !B.Unlock(ESpell::Lash));
	CHECK(B.TryCast(ESpell::GravityWell, 5) && !B.TryCast(ESpell::GravityWell, 18.9) && B.TryCast(ESpell::GravityWell, 19.01));
	B.Refund(ESpell::GravityWell); CHECK(B.IsReady(ESpell::GravityWell, 19.02));
	CHECK(B.NumTomesClaimed() == 1);
	int Tomes = 0; for (int i = 0; i < NumSpells; ++i) { Tomes += SpellInfo(ESpell(i)).bNeedsTome; }
	CHECK(Tomes == 4 && MakeLayout().Tomes.size() == 4);
}

static void TestQuests()
{
	FQuestLog Q;
	CHECK(!Q.Notify(EQuestEvent::WaveCleared, 3)); // wrong quest, ignored
	CHECK(Q.Quest(1).Objectives[1].Progress == 0);
	Q.Notify(EQuestEvent::BladeHit, 99); Q.Notify(EQuestEvent::TimeFreeze); Q.Notify(EQuestEvent::SkyStepsLearned); Q.Notify(EQuestEvent::IslandReached);
	CHECK(Q.ActiveIndex() == 0 && Q.Quest(0).Objectives[0].Progress == 6);
	CHECK(Q.Notify(EQuestEvent::TomeClaimed) && Q.ActiveIndex() == 1);
	CHECK(Q.Quest(1).Objectives[0].Progress == 1); // the first tome also counts toward the set of three
	Q.Notify(EQuestEvent::TomeClaimed); Q.Notify(EQuestEvent::TomeClaimed);
	for (int i = 0; i < 3; ++i) { Q.Notify(EQuestEvent::WaveCleared); }
	Q.Notify(EQuestEvent::SpellKill, 4); CHECK(Q.Notify(EQuestEvent::EchoesCast));
	Q.Notify(EQuestEvent::BossPhase); Q.Notify(EQuestEvent::BossPhase); CHECK(!Q.AllDone());
	CHECK(Q.Notify(EQuestEvent::BossDefeated) && Q.AllDone() && Q.ActiveQuest() == nullptr);
	CHECK(!Q.Notify(EQuestEvent::BladeHit));
}

static void TestBattle()
{
	FWaveDirector W; bool bCleared = false; int Alive = 0, Spawned = 0, Clears = 0;
	CHECK(W.Tick(5, 0, bCleared) == -1); W.Start();
	for (int i = 0; i < 2000; ++i)
	{
		const int S = W.Tick(1 / 30.0, Alive, bCleared);
		Clears += bCleared; if (S >= 0) { CHECK(S == Spawned); ++Spawned; Alive = FWaveDirector::WaveSize(S); CHECK(FWaveDirector::WaveCasters(S) < Alive); }
		else if (Alive > 0 && i % 20 == 0) { --Alive; }
	}
	CHECK(Spawned == 3 && Clears == 3 && W.AllCleared());

	FBossBrain B; std::set<EBossAttack> Seen;
	auto Fight = [&](double Secs) { int N = 0; for (double t = 0; t < Secs; t += 1 / 60.0) { const EBossAttack A = B.Tick(1 / 60.0); if (A != EBossAttack::None) { Seen.insert(A); ++N; } } return N; };
	const int N0 = Fight(20); CHECK(!B.OnHealth(0.8));
	CHECK(B.OnHealth(0.05) && B.Phase() == 1 && B.IsStaggered()); // a huge hit still stops at phase 2
	CHECK(Fight(2.4) == 0); Fight(20);
	CHECK(B.OnHealth(0.05) && B.Phase() == 2 && !B.OnHealth(0.01)); Fight(2.5);
	const int N2 = Fight(20); CHECK(N2 > N0 && Seen.size() == 5);
	CHECK(FBossBrain().HealthFloor() > 0.33 && B.HealthFloor() == 0);
}

static void TestLayout()
{
	const FLayout L = MakeLayout(); using T = FMoveTuning;
	CHECK((int)L.Isles.size() == (int)EIsle::Count);
	std::set<int> Reached{(int)EIsle::Courtyard};
	for (const FLink& K : L.Links)
	{
		const FIsle &A = L.Isle(K.From), &B = L.Isle(K.To);
		const double Gap = (B.Top - A.Top).Len2D() - A.Radius - B.Radius, Rise = B.Top.z - A.Top.z;
		CHECK(Reached.count((int)K.From)); Reached.insert((int)K.To);
		bool bOk = false;
		if (K.How == ERoute::Jump) { bOk = Gap < T::JumpGap() * 0.6 && Rise < T::JumpHeight() - 15; }
		if (K.How == ERoute::SkySteps) { bOk = Gap < T::StepsGap() - 40 && Rise < T::StepsRise() - 20 && Rise > T::JumpHeight() + 100; }
		if (K.How == ERoute::Lash)
		{
			for (const V3& An : L.Anchors)
			{
				const V3 Dir = B.Top - A.Top; const V3 Edge = A.Top + Dir * (A.Radius * 0.9 / Dir.Len2D());
				if ((An - Edge).Len() < T::LashRange && An.z > B.Top.z + 100 && (B.Top - An).Len2D() - B.Radius < T::DashGap()) { bOk = true; }
			}
		}
		if (K.How == ERoute::Stairs)
		{
			for (const FStairs& S : L.Stairs)
			{
				const double StepRise = (S.To.z - S.From.z) / S.Steps;
				if (Near(S.From.z, A.Top.z) && Near(S.To.z, B.Top.z) && StepRise < T::CapsuleStep - 3
					&& (S.From - A.Top).Len2D() < A.Radius && (S.To - B.Top).Len2D() < B.Radius) { bOk = true; }
			}
		}
		std::printf("  %-13s -> %-13s gap %5.0f rise %4.0f  %s\n", A.Name, B.Name, Gap, Rise, bOk ? "ok" : "UNREACHABLE");
		CHECK(bOk);
	}
	CHECK(Reached.size() == L.Isles.size());
	auto OnIsle = [&](const V3& P, double Margin) { for (const FIsle& I : L.Isles) { if ((P - I.Top).Len2D() < I.Radius - Margin && std::abs(P.z - I.Top.z) < 130) { return true; } } return false; };
	for (const FTome& X : L.Tomes) { CHECK(OnIsle(L.TomePos(X), 80)); }
	for (const V3& P : L.WaveSpawns) { CHECK(OnIsle(P, 150)); }
	for (const V3& P : L.Wisps) { CHECK(OnIsle(P, 150)); }
	CHECK(OnIsle(L.PlayerStart, 150) && OnIsle(L.Mentor, 150) && OnIsle(L.BossSpawn, 300));
	auto Clear = [&](const V3& P, double R) { for (const FProp& O : L.Props) { if (O.bBlocks && (O.Pos - P).Len() < R) { return false; } } return true; };
	for (const V3& P : L.WaveSpawns) { CHECK(Clear(P, 160)); }
	for (const FTome& X : L.Tomes) { CHECK(Clear(L.TomePos(X), 150)); }
	for (const FProp& O : L.Props) { CHECK(OnIsle(O.Pos, 0)); }
	CHECK(Clear(L.PlayerStart, 200) && Clear(L.Mentor, 150));
	for (const FStairs& S : L.Stairs) { CHECK(Clear(S.From, 200) && Clear(S.To, 200)); }
}

static void TestPoses()
{
	for (int s = 0; s < FComboMachine::NumSteps; ++s) { CHECK(Near(ActDuration(EAct((int)EAct::Blade1 + s)), FComboMachine::Step(s).Duration)); }
	for (int a = 0; a < (int)EAct::Count; ++a)
	{
		FPose Prev = Layer(MovePose(EMove::Ground, 0, 0, 0), EAct(a), 0);
		for (double t = 1 / 60.0; t < 1.5; t += 1 / 60.0)
		{
			const FPose P = Layer(MovePose(EMove::Ground, t, 0, 0), EAct(a), t);
			for (int j = 0; j < NumJoints; ++j) { CHECK(std::isfinite(P.J[j].x)); CHECK((P.J[j] - Prev.J[j]).Len() < 75); } // no pops
			Prev = P;
		}
	}
}

int main()
{
	struct { const char* N; void (*F)(); } Tests[] = {{"combo, dash and ward", TestCombo}, {"rewind", TestRewind}, {"gates", TestGates}, {"spell book", TestSpells},
		{"quests", TestQuests}, {"waves and boss", TestBattle}, {"level layout", TestLayout}, {"poses", TestPoses}};
	for (auto& T : Tests) { const int Before = Failures; std::printf("%s\n", T.N); T.F(); std::printf("  %s\n", Failures == Before ? "passed" : "FAILED"); }
	std::printf("\n%d checks, %d failures\n", Checks, Failures);
	return Failures ? 1 : 0;
}
