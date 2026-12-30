#include "SwSelfTest.h"
#include "SpellProgressionComponent.h"
#include "SwCharacter.h"
#include "SwEnemy.h"
#include "SwGameMode.h"
#include "SwHealthComponent.h"
#include "SwHourwheelComponent.h"
#include "SwProjectile.h"
#include "SwSorceryComponent.h"
#include "SwWorldActors.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/Controller.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "HAL/PlatformMisc.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"

namespace
{
	template <typename T>
	int32 CountOf(const UObject* Ctx) { int32 N = 0; for (TActorIterator<T> It(Ctx->GetWorld()); It; ++It) { ++N; } return N; }
}

ASwSelfTest::ASwSelfTest() { PrimaryActorTick.bCanEverTick = true; }

void ASwSelfTest::BeginPlay()
{
	Super::BeginPlay();
	UE_LOG(LogStarwright, Display, TEXT("SELFTEST begin"));
}

void ASwSelfTest::Step(const TCHAR* Name, float Timeout, TFunction<void()> Start, TFunction<bool()> Check)
{
	Steps.Add({Name, MoveTemp(Start), MoveTemp(Check), Timeout});
}

void ASwSelfTest::Clear()
{
	for (ASwAcolyte* A : Foes) { if (IsValid(A)) { A->Destroy(); } }
	Foes.Empty();
	for (TActorIterator<ASwEcho> It(GetWorld()); It; ++It) { It->Destroy(); } // these outlive their own check and would join the next one
	for (TActorIterator<ASwGate> It(GetWorld()); It; ++It) { It->Destroy(); }
}

void ASwSelfTest::Stand(const FVector& At, float Yaw, float Pitch)
{
	Hero->Health->Init(Hero->Health->MaxHealth);
	Hero->Revive(At, Yaw);
	if (Hero->Controller) { Hero->Controller->SetControlRotation(FRotator(Pitch, Yaw, 0)); }
	for (int32 i = 0; i < sw::NumSpells; ++i) { Hero->Spells->Refund(sw::ESpell(i)); }
	Mark = At;
	bFlag = false;
}

ASwAcolyte* ASwSelfTest::Dummy(const FVector& At)
{
	ASwAcolyte* A = GetWorld()->SpawnActor<ASwAcolyte>(At, FRotator(0, 180, 0));
	if (A) { A->Bind(60.f); Foes.Add(A); } // held still, so each check measures one thing
	return A;
}

void ASwSelfTest::Tick(float Dt)
{
	Super::Tick(Dt);
	Hero = ASwCharacter::Get(this);
	GM = ASwGameMode::Get(this);
	if (!Hero || !GM || !GM->Sanctum()) { return; }
	if (Steps.Num() == 0) { Script(); }
	Rest -= Dt;
	if (Rest > 0.f) { return; }
	if (Index < 0)
	{
		Index = 0;
		Clock = 0.f;
		Steps[0].Start();
		return;
	}
	Clock += Dt;
	FStep& S = Steps[Index];
	const bool bPass = S.Check();
	if (!bPass && Clock < S.Timeout) { return; }
	Failures += bPass ? 0 : 1;
	if (bPass) { UE_LOG(LogStarwright, Display, TEXT("SELFTEST PASS  %s  (%.2f s)"), *S.Name, Clock); }
	else { UE_LOG(LogStarwright, Error, TEXT("SELFTEST FAIL  %s"), *S.Name); }
	Clear();
	if (++Index < Steps.Num())
	{
		Clock = 0.f;
		Steps[Index].Start();
		return;
	}
	UE_LOG(LogStarwright, Display, TEXT("SELFTEST done: %d of %d passed"), Steps.Num() - Failures, Steps.Num());
	GM->Banner(FString::Printf(TEXT("%d of %d checks passed"), Steps.Num() - Failures, Steps.Num()), TEXT("Details are in the Output Log"), Failures ? SwColor::Shadow : SwColor::Gold, 8.f);
	if (FParse::Param(FCommandLine::Get(), TEXT("SwSelfTest"))) { FPlatformMisc::RequestExitWithStatus(false, uint8(FMath::Min(Failures, 255))); }
	Destroy();
}

void ASwSelfTest::Script()
{
	using ES = sw::ESpell;
	const sw::FLayout& L = GM->Sanctum()->Layout();
	const FVector Arena = ToUE(L.Isle(sw::EIsle::Arena).Top) + FVector(0, 0, 96);
	const FVector Yard = ToUE(L.Isle(sw::EIsle::Courtyard).Top) + FVector(0, 0, 96);

	Step(TEXT("The hero lands on the courtyard floor"), 4.f, [this, &L] { Stand(ToUE(L.PlayerStart), 0.f); },
		[this] { return Hero->GetCharacterMovement()->IsMovingOnGround() && FMath::Abs(Hero->Feet().Z) < 6.f; });

	Step(TEXT("Hover-dash covers ground and ends in a normal fall or walk"), 3.f, [this, Yard] { Stand(Yard, 0.f); Hero->TryDash(); },
		[this] { return !Hero->IsDashing() && Clock > 1.2f && FVector::Dist2D(Hero->GetActorLocation(), Mark) > 500.f && Hero->GetCharacterMovement()->MovementMode != MOVE_Flying; });

	Step(TEXT("Three blade hits land on a wisp and hit-stop releases"), 5.f,
		[this]
		{
			for (TActorIterator<ASwWisp> It(GetWorld()); It; ++It) { It->HitsTaken = 0; Stand(It->GetActorLocation() - FVector(150, 0, 0), 0.f); break; }
		},
		[this]
		{
			Hero->Sorcery->PressBlades();
			int32 Hits = 0;
			for (TActorIterator<ASwWisp> It(GetWorld()); It; ++It) { Hits += It->HitsTaken; }
			bFlag |= UGameplayStatics::GetGlobalTimeDilation(this) < 0.5f;
			return Hits >= 3 && bFlag && UGameplayStatics::GetGlobalTimeDilation(this) > 0.99f;
		});

	Step(TEXT("A timed ward sends a projectile back at its thrower"), 5.f,
		[this, Arena]
		{
			Stand(Arena + FVector(-600, 0, 0), 0.f);
			ASwAcolyte* A = Dummy(Arena + FVector(500, 0, 0));
			ASwProjectile::Fire(this, A, Arena + FVector(400, 0, 20), FVector(-1050, 0, 0), 14.f, false);
			Value = A->Health->Health;
		},
		[this]
		{
			for (TActorIterator<ASwProjectile> It(GetWorld()); It; ++It)
			{
				if (!It->bDeflected && FVector::Dist(It->GetActorLocation(), Hero->GetActorLocation()) < 230.f && !Hero->Sorcery->Ward().IsUp()) { Hero->Sorcery->RaiseWards(); }
				bFlag |= It->bDeflected;
			}
			if (bFlag) { Hero->Sorcery->LowerWards(); }
			return bFlag && Foes[0]->Health->Health < Value && Hero->Health->Fraction() > 0.99f;
		});

	Step(TEXT("Comet Lash binds a foe and yanks it closer"), 3.f,
		[this, Arena] { Stand(Arena + FVector(-500, 0, 0), 0.f); Value = FVector::Dist2D(Dummy(Arena + FVector(400, 0, 0))->GetActorLocation(), Hero->GetActorLocation()); Hero->Sorcery->CastLash(); },
		[this] { return Foes[0]->IsBound() && FVector::Dist2D(Foes[0]->GetActorLocation(), Hero->GetActorLocation()) < Value - 350.f; });

	Step(TEXT("Comet Lash grapples from Lantern Isle to the Spear Perch"), 6.f,
		[this, &L]
		{
			const FVector From = ToUE(L.Isle(sw::EIsle::Lantern).Top) + FVector(480, 180, 96), Hook = ToUE(L.Anchors[0]);
			const FRotator Look = (Hook - From).Rotation();
			Stand(From, Look.Yaw, Look.Pitch);
			Hero->Sorcery->CastLash();
		},
		[this] { return GM->Sanctum()->IsleAt(Hero->GetActorLocation()) == int32(sw::EIsle::SpearPerch) && Hero->GetCharacterMovement()->IsMovingOnGround(); });

	Step(TEXT("Eclipse Gates carry the hero across the arena"), 5.f,
		[this, Arena] { Stand(Arena + FVector(-1300, 0, 0), 0.f, -9.f); Value = 0.f; },
		[this]
		{
			if (Clock > 0.9f && Value == 0.f) { Value = Hero->Sorcery->CastGates() ? 1.f : -1.f; } // aims through the camera, which needs a moment to catch up
			if (Value > 0.f) { Hero->AddMovementInput(FVector::ForwardVector); }
			return Value > 0.f && Clock < 2.2f && Hero->GetActorLocation().X > Mark.X + 700.f; // walking there would take longer
		});

	Step(TEXT("Three Parallax Echoes surround a foe and cut it down"), 7.f,
		[this, Arena] { Stand(Arena + FVector(-300, 0, 0), 0.f); Dummy(Arena + FVector(200, 0, 0)); Hero->Sorcery->CastEchoes(); Value = CountOf<ASwEcho>(this); },
		[this] { return Value == 3.f && Foes[0]->Health->Fraction() < 0.6f; });

	Step(TEXT("Stillness Dome slows a foe to 5%"), 3.f,
		[this, Arena] { Stand(Arena + FVector(-400, 0, 0), 0.f); Dummy(Arena + FVector(300, 0, 0)); Hero->Hourwheel->Mode = ESwTimeMode::Stillness; Hero->Hourwheel->Cast(); },
		[this] { return FMath::IsNearlyEqual(Foes[0]->CustomTimeDilation, 0.05f); });

	Step(TEXT("Foes speed up again when the dome ends"), 8.f,
		[this, Arena] { Dummy(Arena + FVector(300, 0, 0)); },
		[this] { bFlag |= Foes[0]->CustomTimeDilation < 0.1f; return bFlag && CountOf<ASwStillnessDome>(this) == 0 && Foes[0]->CustomTimeDilation == 1.f; });

	Step(TEXT("Unwind returns the hero to an earlier place and health"), 8.f,
		[this, Arena] { Stand(Arena + FVector(-900, 0, 0), 0.f); Hero->Hourwheel->Mode = ESwTimeMode::Unwind; Value = 0.f; },
		[this]
		{
			if (Clock < 2.4f) { Hero->AddMovementInput(FVector::RightVector); }
			if (Clock > 1.2f && Value == 0.f) { Value = 1.f; Hero->ReceiveHit(60.f, Hero->GetActorLocation() + FVector(100, 0, 0), nullptr); }
			if (Clock > 2.6f && !bFlag) { bFlag = Hero->Hourwheel->Cast(); }
			return bFlag && !Hero->Hourwheel->IsRewinding() && FVector::Dist2D(Hero->GetActorLocation(), Mark) < 260.f && Hero->Health->Fraction() > 0.95f;
		});

	for (const sw::FTome& T : L.Tomes)
	{
		const FVector At = ToUE(L.TomePos(T));
		const ES Sp = T.Spell;
		Step(*FString::Printf(TEXT("Reading a tome unlocks %s"), *SwStr(sw::SpellInfo(Sp).Name)), 2.f,
			[this, At, Sp] { bFlag = false; Stand(At + FVector(-110, 0, 96), 0.f); Value = Hero->Spells->IsUnlocked(Sp) ? 0.f : 1.f; Hero->Interact(); },
			[this, Sp] { return Value > 0.f && Hero->Spells->IsUnlocked(Sp); });
	}

	Step(TEXT("Runic Sky-Steps raise five solid steps"), 4.f,
		[this, Yard] { Stand(Yard + FVector(-500, 0, 0), 0.f); Hero->Spells->CastTomeSpell(ES::SkySteps); Value = CountOf<ASwSkyStep>(this); },
		[this]
		{
			if (Clock > 0.6f && !bFlag)
			{
				bFlag = true;
				using M = sw::FMoveTuning;
				Hero->TeleportTo(Mark + FVector(M::StepFirst + M::StepSpacing * 4, 0, M::StepRise * 5 + 30), FRotator::ZeroRotator, false, true);
			}
			return Clock > 1.4f && Value == 5.f && Hero->GetCharacterMovement()->IsMovingOnGround() && Hero->Feet().Z > 500.f;
		});

	Step(TEXT("Astral Gravity Well pulls foes and urns in, then bursts"), 6.f,
		[this, Arena]
		{
			Stand(Arena + FVector(-900, 0, 0), 0.f);
			for (int32 i = 0; i < 3; ++i) { Dummy(Arena + FRotator(0, i * 120.f, 0).Vector() * 330.f); }
			GetWorld()->SpawnActor<ASwUrn>(Arena + FVector(0, 600, 0), FRotator::ZeroRotator);
			Hero->Spells->CastTomeSpell(ES::GravityWell);
			Value = 10000.f;
		},
		[this]
		{
			for (const ASwAcolyte* A : Foes) { for (const ASwAcolyte* B : Foes) { if (A != B) { Value = FMath::Min(Value, float(FVector::Dist2D(A->GetActorLocation(), B->GetActorLocation()))); } } }
			int32 Hurt = 0;
			for (const ASwAcolyte* A : Foes) { Hurt += A->Health->Fraction() < 0.3f ? 1 : 0; }
			return Hurt == 3 && Value < 250.f;
		});

	Step(TEXT("Mirror-Prism Shatter hurts every foe nearby"), 4.f,
		[this, Arena] { Stand(Arena, 0.f); Dummy(Arena + FVector(500, 0, 0)); Dummy(Arena + FVector(-300, 500, 0)); Hero->Spells->CastTomeSpell(ES::PrismShatter); },
		[this] { return Foes[0]->Health->Fraction() < 0.4f && Foes[1]->Health->Fraction() < 0.4f; });

	Step(TEXT("Celestial Spear Barrage strikes its target"), 5.f,
		[this, Arena] { Stand(Arena + FVector(-500, 0, 0), 0.f); Dummy(Arena + FVector(400, 0, 0)); Hero->Spells->CastTomeSpell(ES::SpearBarrage); },
		[this] { return Foes[0]->Health->Fraction() < 0.5f; });

	Step(TEXT("A fall returns the hero to solid ground"), 4.f,
		[this, Arena] { Stand(Arena, 0.f); Value = 0.f; },
		[this]
		{
			if (Clock > 0.5f && Value == 0.f) { Value = 1.f; Hero->TeleportTo(FVector(0, 0, -2200), FRotator::ZeroRotator, false, true); }
			return Value > 0.f && Clock > 0.8f && GM->Sanctum()->IsleAt(Hero->GetActorLocation()) >= 0;
		});

	Step(TEXT("The Dread Archon loses both shells and falls"), 25.f,
		[this, Arena] { Stand(Arena + FVector(-1500, 0, 0), 0.f); GM->SwBoss(); Value = 0.f; },
		[this]
		{
			Hero->Health->Init(Hero->Health->MaxHealth);
			ASwArchon* B = GM->Boss();
			if (B && B->IsAlive() && Clock > 1.f) { Value = FMath::Max(Value, float(B->Phase())); B->Hurt(40.f, FVector::ZeroVector, TEXT("Blade")); bFlag = true; }
			return bFlag && Value == 2.f && (!B || !B->IsAlive());
		});
}
