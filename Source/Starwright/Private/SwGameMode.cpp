#include "SwGameMode.h"
#include "SpellProgressionComponent.h"
#include "SwAssets.h"
#include "SwCharacter.h"
#include "SwEnemy.h"
#include "SwFX.h"
#include "SwHealthComponent.h"
#include "SwHUD.h"
#include "SwSelfTest.h"
#include "SwWorldActors.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"

ASwGameMode::ASwGameMode()
{
	PrimaryActorTick.bCanEverTick = true;
	DefaultPawnClass = ASwCharacter::StaticClass();
	HUDClass = ASwHUD::StaticClass();
}

ASwGameMode* ASwGameMode::Get(const UObject* Ctx)
{
	UWorld* W = Ctx ? Ctx->GetWorld() : nullptr;
	return W ? W->GetAuthGameMode<ASwGameMode>() : nullptr;
}

ASwHUD* ASwGameMode::Hud() const
{
	const APlayerController* PC = UGameplayStatics::GetPlayerController(this, 0);
	return PC ? Cast<ASwHUD>(PC->GetHUD()) : nullptr;
}

// ------------------------------------------------------------------ setting up

void ASwGameMode::InitGame(const FString& MapName, const FString& Options, FString& ErrorMessage)
{
	Super::InitGame(MapName, Options, ErrorMessage);
	SwAssets::Reset();
}

void ASwGameMode::RaiseSanctum()
{
	if (Place) { return; }
	for (TActorIterator<ASwSanctum> It(GetWorld()); It; ++It) { Place = *It; break; }
	if (!Place) { Place = GetWorld()->SpawnActor<ASwSanctum>(); }
	Place->BuildSanctum();
	SafeSpot = ToUE(Place->Layout().PlayerStart);
}

void ASwGameMode::RestartPlayer(AController* NewPlayer)
{
	RaiseSanctum(); // the floor has to exist before anyone stands on it
	RestartPlayerAtTransform(NewPlayer, FTransform(FRotator(0, Place->Layout().PlayerYaw, 0), SafeSpot));
}

void ASwGameMode::BeginPlay()
{
	Super::BeginPlay();
	RaiseSanctum();
	Populate();
	ASwFX::Sound2D(this, TEXT("Ambience"), 0.6f);
	Banner(TEXT("The Astral Sanctum"), TEXT("Quest: The Sorcerer's Arsenal"), SwColor::Pale, 5.f);
	if (FParse::Param(FCommandLine::Get(), TEXT("SwSelfTest"))) { SwSelfTest(); }
}

void ASwGameMode::Populate()
{
	UWorld* W = GetWorld();
	const sw::FLayout& L = Place->Layout();
	for (const sw::FTome& T : L.Tomes)
	{
		if (ASwTome* A = W->SpawnActor<ASwTome>(ToUE(L.TomePos(T)), FRotator::ZeroRotator)) { A->Setup(T.Spell); }
	}
	for (const sw::V3& P : L.Anchors) { W->SpawnActor<ASwAnchor>(ToUE(P), FRotator::ZeroRotator); }
	for (const sw::V3& P : L.Wisps) { W->SpawnActor<ASwWisp>(ToUE(P), FRotator(0, 180, 0)); }
	W->SpawnActor<ASwArchivist>(ToUE(L.Mentor), FRotator(0, L.MentorYaw, 0));
	const FVector Arena = ToUE(L.Isle(sw::EIsle::Arena).Top);
	for (int32 i = 0; i < 14; ++i)
	{
		const FVector D = FRotator(0, i * 360.f / 14 + 9.f, 0).Vector();
		W->SpawnActor<ASwUrn>(Arena + D * (1180.f + 160.f * (i % 3)) + FVector(0, 0, 30), FRotator::ZeroRotator);
	}
}

// ------------------------------------------------------------------ messages

void ASwGameMode::Banner(const FString& Title, const FString& Sub, const FLinearColor& C, float Seconds) { if (ASwHUD* H = Hud()) { H->ShowBanner(Title, Sub, C, Seconds); } }
void ASwGameMode::Hint(const FString& Text) { if (ASwHUD* H = Hud()) { H->ShowHint(Text); } }
void ASwGameMode::Say(const FString& Text, float Seconds) { if (ASwHUD* H = Hud()) { H->ShowSubtitle(Text, Seconds); } }

void ASwGameMode::Notify(sw::EQuestEvent E)
{
	const int32 Was = Log.ActiveIndex();
	if (!Log.Notify(E)) { return; }
	UE_LOG(LogStarwright, Display, TEXT("Quest complete: %s"), *SwStr(Log.Quest(Was).Title));
	ASwFX::Sound2D(this, TEXT("QuestDone"));
	if (Log.AllDone())
	{
		Banner(TEXT("The Rift is Sealed"), TEXT("The Sanctum is safe. Stay as long as you like."), SwColor::Gold, 12.f);
		Say(TEXT("Tobren Hale: It's shut, Maren. Listen. Even the wind has settled down."), 10.f);
		return;
	}
	Banner(SwStr(Log.ActiveQuest()->Title), FString::Printf(TEXT("%s complete"), *SwStr(Log.Quest(Was).Title)), SwColor::Gold, 5.f);
	if (Log.ActiveIndex() == 1) { Say(TEXT("Tobren Hale: Two more tomes are out there. Then meet the Acolytes in the arena, and show them what you've learned."), 9.f); }
	if (Log.ActiveIndex() == 2) { Say(TEXT("Tobren Hale: That noise is the Dread Archon. Break its shells and the rift closes with it."), 9.f); }
}

// ------------------------------------------------------------------ fighting

void ASwGameMode::OnEnemyHurt(ASwEnemy* E, float Damage, FName Source)
{
	if (Damage > 0.f) { if (ASwHUD* H = Hud()) { H->AddNumber(E->Centre() + FVector(0, 0, E->GetSimpleCollisionHalfHeight()), Damage); } }
	if (Source == TEXT("Blade") && E->IsA<ASwWisp>()) { Notify(sw::EQuestEvent::BladeHit); }
}

void ASwGameMode::OnEnemyKilled(ASwEnemy* E, FName Source)
{
	if (E->IsA<ASwArchon>())
	{
		for (ASwEnemy* Left : ASwEnemy::All(this)) { if (Left != E && Left->CountsForWaves()) { Left->Hurt(100000.f, FVector::ZeroVector, NAME_None); } }
		Notify(sw::EQuestEvent::BossDefeated);
	}
	else if (Source == TEXT("Well") || Source == TEXT("Prism") || Source == TEXT("Spear")) { Notify(sw::EQuestEvent::SpellKill); }
}

void ASwGameMode::OnBossPhase(int32 Phase)
{
	Notify(sw::EQuestEvent::BossPhase);
	Banner(Phase == 1 ? TEXT("First Shell Broken") : TEXT("Second Shell Broken"), Phase == 1 ? TEXT("It is calling for help") : TEXT("Stay out of the beam"), SwColor::Shadow, 3.f);
}

void ASwGameMode::SpawnAcolytes(int32 Count, int32 Casters, const FVector& Centre, float Radius)
{
	const sw::FIsle& Arena = Place->Layout().Isle(sw::EIsle::Arena);
	const FVector Mid = ToUE(Arena.Top);
	const float Turn = FMath::FRandRange(0.f, 360.f);
	for (int32 i = 0; i < Count; ++i)
	{
		FVector At = Centre + FRotator(0, Turn + i * 360.f / Count, 0).Vector() * Radius;
		const FVector Out = (At - Mid) * FVector(1, 1, 0);
		At = Mid + Out.GetClampedToMaxSize(Arena.Radius - 420.0) + FVector(0, 0, 100);
		const FTransform T((Mid - At).GetSafeNormal2D().Rotation(), At);
		if (ASwAcolyte* A = GetWorld()->SpawnActorDeferred<ASwAcolyte>(ASwAcolyte::StaticClass(), T, nullptr, nullptr, ESpawnActorCollisionHandlingMethod::AdjustIfPossibleButAlwaysSpawn))
		{
			A->bCaster = i < Casters;
			A->FinishSpawning(T);
		}
	}
}

void ASwGameMode::TickBattle(float Dt)
{
	const ASwCharacter* H = ASwCharacter::GetLiving(this);
	const FVector Arena = ToUE(Place->Layout().Isle(sw::EIsle::Arena).Top);
	const bool bInArena = H && Place->IsleAt(H->GetActorLocation()) == int32(sw::EIsle::Arena);
	int32 Alive = 0;
	for (const ASwEnemy* E : ASwEnemy::All(this)) { Alive += E->CountsForWaves() ? 1 : 0; }

	if (Log.ActiveIndex() == 1)
	{
		if (bInArena) { Waves.Start(); }
		bool bCleared = false;
		const int32 Wave = Waves.Tick(Dt, Alive, bCleared);
		if (Wave >= 0)
		{
			SpawnAcolytes(sw::FWaveDirector::WaveSize(Wave), sw::FWaveDirector::WaveCasters(Wave), Arena, 1050.f);
			Banner(FString::Printf(TEXT("Wave %d of %d"), Wave + 1, sw::FWaveDirector::NumWaves), TEXT("Shadow Acolytes"), SwColor::Shadow, 2.6f);
		}
		if (bCleared) { Notify(sw::EQuestEvent::WaveCleared); return; }
		// The waves are done but the quest still wants something: keep a few foes coming to practise spells on.
		if (Waves.AllCleared() && Alive == 0 && bInArena)
		{
			StragglerWait -= Dt;
			if (StragglerWait <= 0.f)
			{
				StragglerWait = 4.f;
				SpawnAcolytes(3, 1, Arena, 900.f);
				Hint(TEXT("Stragglers. Finish them with your tome spells"));
			}
		}
	}
	else if (Log.ActiveIndex() == 2 && !bBossSpawned && bInArena)
	{
		BossWait -= Dt;
		if (BossWait <= 0.f) { SwBoss(); }
	}
}

void ASwGameMode::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!Place) { return; }
	TickBattle(Dt);
	const ASwCharacter* H = ASwCharacter::GetLiving(this);
	if (!H || !H->GetCharacterMovement()->IsMovingOnGround()) { return; }
	const int32 Isle = Place->IsleAt(H->GetActorLocation());
	if (Isle < 0) { return; }
	const sw::FIsle& I = Place->Layout().Isles[Isle];
	const FVector Off = (H->GetActorLocation() - ToUE(I.Top)) * FVector(1, 1, 0);
	SafeSpot = ToUE(I.Top) + Off.GetClampedToMaxSize(I.Radius - 180.0) + FVector(0, 0, 100);
	if (Isle == int32(sw::EIsle::Lantern) || Isle == int32(sw::EIsle::MirrorHollow) || Isle == int32(sw::EIsle::SpearPerch)) { Notify(sw::EQuestEvent::IslandReached); }
}

// ------------------------------------------------------------------ bringing the hero back

void ASwGameMode::ReturnHero()
{
	if (ASwCharacter* H = ASwCharacter::Get(this))
	{
		H->Revive(SafeSpot, H->AimRotation().Yaw);
		ASwFX::Ring(this, SafeSpot, SwColor::Pale, 160.f, 40, -300.f, 0.5f, 8.f);
		ASwFX::Sound2D(this, TEXT("GateTravel"), 0.7f);
	}
}

void ASwGameMode::ReviveHero()
{
	const bool bFight = Waves.IsRunning() || (Archon.IsValid() && Archon->IsAlive());
	const FVector Arena = ToUE(Place->Layout().Isle(sw::EIsle::Arena).Top);
	SafeSpot = bFight ? Arena + FVector(-1650, 0, 100) : ToUE(Place->Layout().PlayerStart);
	ASwCharacter* H = ASwCharacter::Get(this);
	if (!H) { return; }
	H->Revive(SafeSpot, 0.f);
	ASwFX::Ring(this, SafeSpot, SwColor::Pale, 220.f, 60, -380.f, 0.6f, 9.f);
}

// ------------------------------------------------------------------ console shortcuts

void ASwGameMode::SwUnlock() { if (ASwCharacter* H = ASwCharacter::Get(this)) { H->Spells->UnlockAllSpells(); } }
void ASwGameMode::SwWave() { SpawnAcolytes(4, 2, ToUE(Place->Layout().Isle(sw::EIsle::Arena).Top), 1000.f); }
void ASwGameMode::SwBoss()
{
	if (Archon.IsValid()) { return; }
	bBossSpawned = true;
	Archon = GetWorld()->SpawnActor<ASwArchon>(ToUE(Place->Layout().BossSpawn) + FVector(0, 0, 240), FRotator(0, 180, 0));
	Banner(TEXT("The Dread Archon"), TEXT("Keeper of the Rift"), SwColor::Shadow, 4.f);
}
void ASwGameMode::SwSelfTest() { GetWorld()->SpawnActor<ASwSelfTest>(); }
