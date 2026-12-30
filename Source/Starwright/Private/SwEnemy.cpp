#include "SwEnemy.h"
#include "SwAssets.h"
#include "SwCharacter.h"
#include "SwFigureComponent.h"
#include "SwFX.h"
#include "SwGameMode.h"
#include "SwHealthComponent.h"
#include "SwProjectile.h"
#include "Components/CapsuleComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Materials/MaterialInstanceDynamic.h"

// ------------------------------------------------------------------ shared behaviour

ASwEnemy::ASwEnemy()
{
	PrimaryActorTick.bCanEverTick = true;
	Health = CreateDefaultSubobject<USwHealthComponent>(TEXT("Health"));
	Figure = CreateDefaultSubobject<USwFigureComponent>(TEXT("Figure"));
	Figure->SetupAttachment(RootComponent);
	Figure->SetRelativeLocation(FVector(0, 0, -92));
	GetCapsuleComponent()->InitCapsuleSize(38.f, 92.f);
	GetCapsuleComponent()->SetCollisionResponseToChannel(ECC_Camera, ECR_Ignore);
	AutoPossessAI = EAutoPossessAI::Disabled;
	bUseControllerRotationYaw = false;
	UCharacterMovementComponent* M = GetCharacterMovement();
	M->bRunPhysicsWithNoController = true; // steering lives in Think(), so no controller is needed
	M->MaxWalkSpeed = 380.f;
	M->MaxAcceleration = 1600.f;
	M->bCanWalkOffLedges = false;
	M->bOrientRotationToMovement = false;
}

TArray<ASwEnemy*> ASwEnemy::All(const UObject* Ctx)
{
	TArray<ASwEnemy*> Out;
	if (UWorld* W = Ctx ? Ctx->GetWorld() : nullptr)
	{
		for (TActorIterator<ASwEnemy> It(W); It; ++It) { if (It->IsAlive()) { Out.Add(*It); } }
	}
	return Out;
}

TArray<ASwEnemy*> ASwEnemy::Near(const UObject* Ctx, const FVector& At, float Radius)
{
	TArray<ASwEnemy*> Out = All(Ctx);
	Out.RemoveAll([&](const ASwEnemy* E) { return FVector::Dist(E->Centre(), At) > Radius + E->GetSimpleCollisionRadius(); });
	return Out;
}

bool ASwEnemy::IsAlive() const { return Health && Health->IsAlive() && !IsActorBeingDestroyed(); }

void ASwEnemy::Hurt(float Damage, const FVector& Knock, FName Source)
{
	if (!IsAlive()) { return; }
	const float Taken = Health->Take(Damage);
	if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->OnEnemyHurt(this, Taken, Source); }
	if (!Knock.IsNearlyZero() && Give() > 0.f) { LaunchCharacter(Knock * Give(), true, false); }
	HurtGlow = 1.f;
	if (!Health->IsAlive()) { Die(Source); }
}

void ASwEnemy::Die(FName Source)
{
	if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->OnEnemyKilled(this, Source); }
	Figure->Play(sw::EAct::Down);
	SetActorEnableCollision(false);
	GetCharacterMovement()->DisableMovement();
	ASwFX::Sound(this, TEXT("AcolyteDie"), GetActorLocation(), 0.8f);
	ASwFX::Burst(this, GetActorLocation(), SwColor::Shadow, 40, 420.f, 0.9f, 7.f, -160.f);
}

void ASwEnemy::Bind(float Seconds)
{
	if (!IsAlive()) { return; }
	BoundLeft = FMath::Max(BoundLeft, Seconds);
	Figure->Play(sw::EAct::Bound);
}

void ASwEnemy::PullToward(const FVector& Point, float Speed, float Dt)
{
	const FVector To = Point - GetActorLocation();
	const float Step = FMath::Min(Speed * Give() * Dt, FMath::Max(0.f, float(To.Size()) - 40.f));
	AddActorWorldOffset(To.GetSafeNormal() * Step, true);
}

void ASwEnemy::Face(const FVector& Point, float Dt, float DegPerSec)
{
	const float Yaw = (Point - GetActorLocation()).Rotation().Yaw;
	SetActorRotation(FRotator(0, FMath::FixedTurn(GetActorRotation().Yaw, Yaw, DegPerSec * Dt), 0));
}

void ASwEnemy::Approach(const FVector& Point, float Scale)
{
	FVector D = (Point - GetActorLocation()).GetSafeNormal2D();
	for (const ASwEnemy* E : Near(this, GetActorLocation(), 170.f))
	{
		if (E != this) { D += (GetActorLocation() - E->GetActorLocation()).GetSafeNormal2D() * 0.7f; }
	}
	AddMovementInput(D.GetSafeNormal2D(), Scale);
}

void ASwEnemy::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!IsAlive())
	{
		DeadFor += Dt;
		if (DeadFor > 0.7f) { AddActorWorldOffset(FVector(0, 0, -60.f * Dt)); Figure->SetRelativeScale3D(Figure->GetRelativeScale3D() * FMath::Max(0.f, 1.f - 3.f * Dt)); }
		if (DeadFor > 1.7f) { Destroy(); }
		return;
	}
	if (GetActorLocation().Z < -1700.f) { Health->Set(0.f); Die(NAME_None); return; }
	Figure->SetMotion(sw::EMove::Float, GetVelocity().Size2D() / 400.f);
	if (BoundLeft > 0.f)
	{
		BoundLeft -= Dt;
		if (BoundLeft <= 0.f) { Figure->Stop(sw::EAct::Bound); }
		return;
	}
	Think(Dt, ASwCharacter::GetLiving(this));
}

// ------------------------------------------------------------------ training wisp

ASwWisp::ASwWisp()
{
	Body = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Body"));
	Body->SetupAttachment(RootComponent);
	Body->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	GetCharacterMovement()->GravityScale = 0.f;
}

void ASwWisp::BeginPlay()
{
	Super::BeginPlay();
	Health->Init(1000.f);
	UStaticMesh* M = SwAssets::Mesh(TEXT("Wisp"));
	Body->SetStaticMesh(M ? M : SwAssets::Sphere());
	if (!M) { Body->SetRelativeScale3D(FVector(0.5)); Body->SetMaterial(0, SwAssets::Glow(this, SwColor::Gold)); }
}

void ASwWisp::Tick(float Dt)
{
	Super::Tick(Dt);
	HurtGlow = FMath::FInterpTo(HurtGlow, 0.f, Dt, 4.f);
	Spin += Dt * (40.f + 900.f * HurtGlow);
	Body->SetRelativeRotation(FRotator(12.f * HurtGlow, Spin, 0));
	Body->SetRelativeLocation(FVector(-26.f * HurtGlow, 0, 10.f * FMath::Sin(GetGameTimeSinceCreation() * 1.6f)));
}

void ASwWisp::Hurt(float Damage, const FVector& Knock, FName Source)
{
	++HitsTaken;
	Super::Hurt(Damage, FVector::ZeroVector, Source);
	Health->Set(Health->MaxHealth);
}

// ------------------------------------------------------------------ Shadow Acolyte

ASwAcolyte::ASwAcolyte() {}

void ASwAcolyte::BeginPlay()
{
	Super::BeginPlay();
	Health->Init(bCaster ? 70.f : 100.f);
	Figure->Build(TEXT("Acolyte"));
	Strafe = FMath::RandBool() ? 1.f : -1.f;
	Cool = FMath::FRandRange(0.6f, 1.8f);
	GetCharacterMovement()->MaxWalkSpeed = bCaster ? 300.f : FMath::FRandRange(380.f, 450.f);
	ASwFX::Ring(this, GetActorLocation(), SwColor::Shadow, 130.f, 30, -260.f, 0.45f, 8.f);
	ASwFX::Sound(this, TEXT("AcolyteHiss"), GetActorLocation(), 0.6f, 0.15f);
}

void ASwAcolyte::Think(float Dt, ASwCharacter* Hero)
{
	if (!Hero) { return; }
	const FVector To = Hero->GetActorLocation() - GetActorLocation();
	const float Dist = To.Size2D();

	if (ActTime >= 0.f)
	{
		// Turn slowly while committed, so a sidestep beats the attack.
		ActTime += Dt;
		Face(Hero->GetActorLocation(), Dt, 90.f);
		if (bCaster && !bStruck && ActTime >= 0.60f)
		{
			bStruck = true;
			const FVector From = (Figure->Hand(true) + Figure->Hand(false)) * 0.5f;
			const FVector Lead = Hero->GetActorLocation() + Hero->GetVelocity() * 0.25f;
			ASwProjectile::Fire(this, this, From, (Lead - From).GetSafeNormal() * 1050.f, 14.f, false);
			ASwFX::Sound(this, TEXT("OrbThrow"), From, 0.8f);
		}
		if (!bCaster && !bStruck && ActTime >= 0.46f)
		{
			bStruck = true;
			ASwFX::Line(this, Figure->Hand(true), GetActorLocation() + GetActorForwardVector() * 120.f, SwColor::Shadow, 12, 0.25f, 7.f, 10.f);
			if (Dist < 200.f && FVector::DotProduct(GetActorForwardVector(), To.GetSafeNormal2D()) > 0.35f)
			{
				if (Hero->ReceiveHit(16.f, GetActorLocation(), this) == ESwHit::Parried) { Bind(1.4f); }
			}
		}
		if (ActTime > (bCaster ? 0.9f : 0.7f)) { ActTime = -1.f; }
		return;
	}

	Face(Hero->GetActorLocation(), Dt, 300.f);
	Cool -= Dt;
	const float Want = bCaster ? 850.f : 140.f;
	const bool bInRange = bCaster ? Dist < 1500.f : Dist < 175.f;
	if (bInRange && Cool <= 0.f)
	{
		ActTime = 0.f;
		bStruck = false;
		Cool = bCaster ? FMath::FRandRange(2.4f, 3.6f) : FMath::FRandRange(1.3f, 2.2f);
		Figure->Play(bCaster ? sw::EAct::Throw : sw::EAct::Claw);
		return;
	}
	const FVector Side = FVector::CrossProduct(FVector::UpVector, To.GetSafeNormal2D()) * Strafe;
	if (Dist > Want + 60.f) { Approach(Hero->GetActorLocation(), 1.f); }
	else if (bCaster && Dist < Want - 250.f) { Approach(GetActorLocation() - To, 0.8f); }
	else { Approach(GetActorLocation() + Side * 200.f, 0.4f); }
}

// ------------------------------------------------------------------ Dread Archon

namespace
{
	constexpr float ArchonScale = 2.6f;
	constexpr float SlamRadius = 620.f;
	constexpr float BeamReach = 2600.f;
}

ASwArchon::ASwArchon()
{
	GetCapsuleComponent()->InitCapsuleSize(95.f, 230.f);
	Figure->SetRelativeLocation(FVector(0, 0, -230));
	Figure->SetRelativeScale3D(FVector(ArchonScale));
	GetCharacterMovement()->MaxWalkSpeed = 330.f;
	Beam = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Beam"));
	Beam->SetupAttachment(RootComponent);
	Beam->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Beam->SetCastShadow(false);
	Beam->SetVisibility(false);
}

void ASwArchon::BeginPlay()
{
	Super::BeginPlay();
	Health->Init(2600.f);
	Health->Floor = Health->MaxHealth * Brain.HealthFloor();
	Figure->Build(TEXT("Archon"));
	Beam->SetStaticMesh(SwAssets::Cylinder());
	Beam->SetMaterial(0, SwAssets::Glow(this, SwColor::Shadow, 14.f));
	ASwFX::Sound2D(this, TEXT("ArchonRoar"));
	for (int32 i = 0; i < 4; ++i) { ASwFX::Ring(this, GetActorLocation() + FVector(0, 0, i * 110 - 180), SwColor::Shadow, 380.f, 50, -520.f, 0.7f, 14.f); }
	ASwFX::Flash(this, GetActorLocation(), SwColor::Shadow, 40000.f, 2200.f, 1.1f);
}

void ASwArchon::Bind(float Seconds) { Super::Bind(FMath::Min(Seconds * 0.4f, 1.2f)); }

void ASwArchon::Hurt(float Damage, const FVector& Knock, FName Source)
{
	if (!IsAlive()) { return; }
	Super::Hurt(Damage * (Brain.IsStaggered() ? 1.5f : 1.f), Knock, Source);
	if (!IsAlive() || !Brain.OnHealth(Health->Fraction())) { return; }
	// A shell breaks: the fight pauses, everything nearby is thrown back and the next phase opens.
	Health->Floor = Health->MaxHealth * Brain.HealthFloor();
	Attack = sw::EBossAttack::None;
	Beam->SetVisibility(false);
	Figure->Play(sw::EAct::Hurt);
	ASwFX::Play(this, TEXT("ShellBreak"), GetActorLocation(), FRotator::ZeroRotator, SwColor::Shadow);
	ASwFX::Burst(this, GetActorLocation(), SwColor::Shadow, 160, 1500.f, 1.2f, 14.f, 300.f);
	ASwFX::Burst(this, GetActorLocation(), SwColor::Pale, 90, 1100.f, 1.0f, 10.f, 500.f);
	ASwFX::Flash(this, GetActorLocation(), SwColor::Shadow, 60000.f, 2600.f, 0.8f);
	ASwFX::Sound2D(this, TEXT("ArchonShell"));
	if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->OnBossPhase(Brain.Phase()); }
}

void ASwArchon::Die(FName Source)
{
	Beam->SetVisibility(false);
	Super::Die(Source);
	ASwFX::Burst(this, GetActorLocation(), SwColor::Pale, 260, 1900.f, 1.8f, 16.f, -100.f);
	ASwFX::Sound2D(this, TEXT("ArchonShell"));
	ASwFX::Sound2D(this, TEXT("ArchonRoar"), 0.7f);
}

void ASwArchon::Think(float Dt, ASwCharacter* Hero)
{
	if (!Hero) { Beam->SetVisibility(false); return; }
	if (Attack != sw::EBossAttack::None) { Run(Dt, Hero); return; }
	Face(Hero->GetActorLocation(), Dt, 130.f);
	if (FVector::Dist2D(Hero->GetActorLocation(), GetActorLocation()) > 620.f && !Brain.IsStaggered()) { Approach(Hero->GetActorLocation(), 1.f); }
	const sw::EBossAttack Next = Brain.Tick(Dt);
	if (Next != sw::EBossAttack::None) { Begin(Next, Hero); }
}

void ASwArchon::Begin(sw::EBossAttack A, ASwCharacter* Hero)
{
	Attack = A;
	T = BeamTick = 0.f;
	Fired = 0;
	switch (A)
	{
	case sw::EBossAttack::OrbFan: Figure->Play(sw::EAct::Throw); break;
	case sw::EBossAttack::GroundSlam:
		Figure->Play(sw::EAct::Slam);
		Mark = GetActorLocation() - FVector(0, 0, 222) + GetActorForwardVector() * 260.f;
		break;
	case sw::EBossAttack::SummonAcolytes: Figure->Play(sw::EAct::CastUp); ASwFX::Sound2D(this, TEXT("ArchonRoar"), 0.5f); break;
	case sw::EBossAttack::RiftBeam: Figure->Play(sw::EAct::Beam); break;
	case sw::EBossAttack::BlinkStrike:
	{
		ASwFX::Burst(this, GetActorLocation(), SwColor::Shadow, 80, 900.f, 0.6f, 12.f);
		const FVector Behind = Hero->GetActorLocation() - Hero->GetActorForwardVector() * 330.f;
		// Only blink onto solid floor.
		FHitResult Floor;
		FCollisionQueryParams Q(SCENE_QUERY_STAT(SwBlink), false, this);
		if (GetWorld()->LineTraceSingleByChannel(Floor, Behind + FVector(0, 0, 200), Behind - FVector(0, 0, 500), ECC_Visibility, Q))
		{
			TeleportTo(Floor.ImpactPoint + FVector(0, 0, 236), (Hero->GetActorLocation() - Behind).GetSafeNormal2D().Rotation());
		}
		ASwFX::Ring(this, GetActorLocation(), SwColor::Shadow, 260.f, 40, -420.f, 0.5f, 12.f);
		ASwFX::Sound(this, TEXT("GateTravel"), GetActorLocation());
		Figure->Play(sw::EAct::Claw);
		break;
	}
	default: break;
	}
}

void ASwArchon::Run(float Dt, ASwCharacter* Hero)
{
	const float Before = T;
	T += Dt;
	auto Passed = [&](float When) { return Before < When && T >= When; };
	const FVector HeroAt = Hero->GetActorLocation();
	float Length = 1.f;

	switch (Attack)
	{
	case sw::EBossAttack::OrbFan:
		Length = 1.1f;
		if (T < 0.6f) { Face(HeroAt, Dt, 160.f); }
		if (Passed(0.6f))
		{
			const int32 N = 5 + Brain.Phase() * 2;
			const FVector From = (Figure->Hand(true) + Figure->Hand(false)) * 0.5f;
			const FVector D = (HeroAt - From).GetSafeNormal();
			for (int32 i = 0; i < N; ++i)
			{
				ASwProjectile::Fire(this, this, From, D.RotateAngleAxis((i - (N - 1) * 0.5f) * 11.f, FVector::UpVector) * 950.f, 16.f, false);
			}
			ASwFX::Sound(this, TEXT("OrbThrow"), From, 1.3f, 0.f);
		}
		break;

	case sw::EBossAttack::GroundSlam:
		Length = 1.5f;
		if (T < 0.78f) { ASwFX::Ring(this, Mark + FVector(0, 0, 14), SwColor::Shadow, SlamRadius * FMath::Min(1.f, T / 0.6f), 44, 0.f, 0.07f, 13.f); } // telegraph
		if (Passed(0.8f))
		{
			ASwFX::Ring(this, Mark + FVector(0, 0, 20), SwColor::Shadow, 80.f, 80, 1900.f, 0.55f, 18.f);
			ASwFX::Burst(this, Mark, SwColor::Pale, 60, 1100.f, 0.9f, 12.f, 1200.f, FVector::UpVector, 60.f);
			ASwFX::Flash(this, Mark + FVector(0, 0, 120), SwColor::Shadow, 30000.f, 1600.f);
			ASwFX::Sound2D(this, TEXT("ArchonSlam"));
			Hero->AddShake(1.f);
			// Being in the air clears the shockwave.
			if (FVector::Dist2D(HeroAt, Mark) < SlamRadius && HeroAt.Z - Mark.Z < 190.f) { Hero->ReceiveHit(30.f, Mark, this); }
		}
		break;

	case sw::EBossAttack::SummonAcolytes:
		Length = 1.3f;
		if (Passed(0.5f))
		{
			if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->SpawnAcolytes(3, 1, GetActorLocation(), 520.f); }
		}
		break;

	case sw::EBossAttack::RiftBeam:
	{
		Length = 3.4f;
		Face(HeroAt, Dt, T < 0.9f ? 140.f : 34.f); // slow enough to outrun once it fires
		const FVector From = (Figure->Hand(true) + Figure->Hand(false)) * 0.5f;
		const FVector Aim = (FVector(HeroAt.X, HeroAt.Y, HeroAt.Z) - From).GetSafeNormal();
		const FVector Dir = FVector(GetActorForwardVector().X, GetActorForwardVector().Y, Aim.Z).GetSafeNormal();
		if (T < 0.9f)
		{
			ASwFX::Line(this, From, From + Dir * BeamReach, SwColor::Shadow, 30, 0.06f, 4.f);
			ASwFX::Ring(this, From, SwColor::Shadow, 120.f, 6, -260.f, 0.35f, 9.f, Dir);
			break;
		}
		if (Passed(0.9f)) { ASwFX::Sound2D(this, TEXT("RiftBeam"), 0.8f); Beam->SetVisibility(true); }
		const float Wide = 0.55f + 0.08f * FMath::Sin(T * 60.f);
		Beam->SetWorldLocationAndRotation(From + Dir * BeamReach * 0.5f, FRotationMatrix::MakeFromZ(Dir).Rotator());
		Beam->SetWorldScale3D(FVector(Wide, Wide, BeamReach / 100.f));
		BeamTick -= Dt;
		if (BeamTick <= 0.f && FMath::PointDistToSegment(HeroAt, From, From + Dir * BeamReach) < 90.f)
		{
			BeamTick = 0.22f;
			Hero->ReceiveHit(9.f, From, nullptr);
		}
		break;
	}

	case sw::EBossAttack::BlinkStrike:
		Length = 1.0f;
		if (T < 0.36f) { Face(HeroAt, Dt, 200.f); }
		if (Passed(0.46f))
		{
			ASwFX::Line(this, Figure->Hand(true), GetActorLocation() + GetActorForwardVector() * 380.f - FVector(0, 0, 120), SwColor::Shadow, 40, 0.3f, 14.f, 26.f);
			ASwFX::Sound(this, TEXT("BladeSlam"), GetActorLocation());
			const FVector To = HeroAt - GetActorLocation();
			if (To.Size2D() < 430.f && FVector::DotProduct(To.GetSafeNormal2D(), GetActorForwardVector()) > 0.3f)
			{
				if (Hero->ReceiveHit(26.f, GetActorLocation(), this) == ESwHit::Parried) { Super::Bind(1.5f); }
			}
		}
		break;
	default: break;
	}
	if (T >= Length)
	{
		if (Attack == sw::EBossAttack::RiftBeam) { Beam->SetVisibility(false); Figure->Stop(sw::EAct::Beam); }
		Attack = sw::EBossAttack::None;
	}
}
