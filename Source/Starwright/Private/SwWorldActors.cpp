#include "SwWorldActors.h"
#include "SwAssets.h"
#include "SwCharacter.h"
#include "SwEnemy.h"
#include "SwFigureComponent.h"
#include "SwFX.h"
#include "SwGameMode.h"
#include "SwProjectile.h"
#include "Core/ComboMachine.h"
#include "Components/BoxComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/SphereComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/OverlapResult.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "Materials/MaterialInstanceDynamic.h"

namespace
{
	/** A movable, collision-free mesh component made in a constructor. */
	UStaticMeshComponent* SwVisual(AActor* Owner, const TCHAR* Name, USceneComponent* Parent)
	{
		UStaticMeshComponent* C = Owner->CreateDefaultSubobject<UStaticMeshComponent>(Name);
		C->SetMobility(EComponentMobility::Movable);
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		if (Parent) { C->SetupAttachment(Parent); }
		return C;
	}
	/** Uses the named art, or a tinted engine shape at FallbackScale. */
	void SwDress(UStaticMeshComponent* C, const TCHAR* Art, UStaticMesh* Fallback, const FVector& FallbackScale, const FLinearColor& Tint)
	{
		if (UStaticMesh* M = SwAssets::Mesh(Art)) { C->SetStaticMesh(M); return; }
		C->SetStaticMesh(Fallback);
		C->SetRelativeScale3D(C->GetRelativeScale3D() * FallbackScale);
		C->SetMaterial(0, SwAssets::Glow(C, Tint, 2.f));
	}
}

// ------------------------------------------------------------------ Eclipse Gates

ASwGate::ASwGate()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	Body = SwVisual(this, TEXT("Body"), RootComponent);
	Light = CreateDefaultSubobject<UPointLightComponent>(TEXT("Light"));
	Light->SetupAttachment(RootComponent);
	Light->SetRelativeLocation(FVector(70, 0, 0));
	Light->SetLightColor(SpellColor(sw::ESpell::Gates));
	Light->SetIntensity(9000.f);
	Light->SetAttenuationRadius(800.f);
	Light->SetCastShadows(false);
}

void ASwGate::BeginPlay()
{
	Super::BeginPlay();
	SwDress(Body, TEXT("GateFrame"), SwAssets::Sphere(), FVector(0.05, 1.8, 3.0), SwColor::Pale);
	Body->SetRelativeScale3D(Body->GetRelativeScale3D() * 0.05f);
}

TArray<ASwGate*> ASwGate::All(const UObject* Ctx)
{
	TArray<ASwGate*> Out;
	if (UWorld* W = Ctx ? Ctx->GetWorld() : nullptr) { for (TActorIterator<ASwGate> It(W); It; ++It) { Out.Add(*It); } }
	return Out;
}

void ASwGate::OpenPair(const UObject* Ctx, const FVector& AtA, float YawA, const FVector& AtB, float YawB)
{
	for (ASwGate* G : All(Ctx)) { G->Close(); }
	UWorld* W = Ctx->GetWorld();
	ASwGate* A = W->SpawnActor<ASwGate>(AtA, FRotator(0, YawA, 0));
	ASwGate* B = W->SpawnActor<ASwGate>(AtB, FRotator(0, YawB, 0));
	if (!A || !B) { return; }
	A->Partner = B;
	B->Partner = A;
	for (const ASwGate* G : {A, B})
	{
		const FVector N = G->GetActorForwardVector();
		ASwFX::Play(Ctx, TEXT("GateOpen"), G->GetActorLocation(), G->GetActorRotation(), SpellColor(sw::ESpell::Gates));
		ASwFX::Ring(Ctx, G->GetActorLocation(), SpellColor(sw::ESpell::Gates), 40.f, 40, 330.f, 0.5f, 7.f, N);
		ASwFX::Sound(Ctx, TEXT("GateOpen"), G->GetActorLocation(), 0.8f);
	}
}

sw::FGateFrame ASwGate::Frame() const { return {ToCore(GetActorLocation()), GetActorRotation().Yaw, 88.0, 148.0}; }
FVector ASwGate::MapPoint(const FVector& P) const { return Partner.IsValid() ? ToUE(sw::MapPointThroughGate(ToCore(P), Frame(), Partner->Frame())) : P; }
FVector ASwGate::MapDir(const FVector& D) const { return Partner.IsValid() ? ToUE(sw::MapDirThroughGate(ToCore(D), Frame(), Partner->Frame())) : D; }
float ASwGate::YawChange() const { return Partner.IsValid() ? sw::GateYawDelta(Frame(), Partner->Frame()) : 0.f; }

ASwGate* ASwGate::FindCrossed(const UObject* Ctx, const FVector& From, const FVector& To)
{
	for (ASwGate* G : All(Ctx))
	{
		if (G->IsLinked() && G->Age > 0.25f && sw::CrossesGate(ToCore(From), ToCore(To), G->Frame())) { return G; }
	}
	return nullptr;
}

void ASwGate::Close()
{
	ASwFX::Ring(this, GetActorLocation(), SpellColor(sw::ESpell::Gates), 110.f, 28, -260.f, 0.35f, 6.f, GetActorForwardVector());
	Destroy();
}

void ASwGate::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	if (Age > Lifetime) { Close(); return; }
	const float Open = FMath::InterpEaseOut(0.05f, 1.f, FMath::Clamp(Age / 0.3f, 0.f, 1.f), 3.f);
	const FVector Full = SwAssets::Mesh(TEXT("GateFrame")) ? FVector(1) : FVector(0.05, 1.8, 3.0);
	Body->SetRelativeScale3D(Full * FVector(1.f, Open, Open));
	// A few stray glints circle the rim.
	const float A = Age * 5.f;
	const FVector Rim = GetActorTransform().TransformPosition(FVector(4, 96 * FMath::Sin(A), 156 * FMath::Cos(A)));
	ASwFX::Burst(this, Rim, SpellColor(sw::ESpell::Gates), 1, 60.f, 0.5f, 5.f);
}

// ------------------------------------------------------------------ Stillness Dome

ASwStillnessDome::ASwStillnessDome()
{
	PrimaryActorTick.bCanEverTick = true;
	Shell = SwVisual(this, TEXT("Shell"), nullptr);
	RootComponent = Shell;
	Shell->SetCastShadow(false);
}

void ASwStillnessDome::BeginPlay()
{
	Super::BeginPlay();
	const FLinearColor C = SpellColor(sw::ESpell::Hourwheel);
	if (UMaterialInstanceDynamic* M = SwAssets::Veil(this, C * 1.6f, 0.45f)) // opaque would hide the fight, so no shell without it
	{
		Shell->SetStaticMesh(SwAssets::Sphere());
		Shell->SetMaterial(0, M);
	}
	ASwFX::Play(this, TEXT("StillnessDome"), GetActorLocation(), FRotator::ZeroRotator, C);
	ASwFX::Flash(this, GetActorLocation(), C, 20000.f, Radius * 1.6f, 0.6f);
	ASwFX::Sound(this, TEXT("TimeFreeze"), GetActorLocation());
	ASwFX::Sound(this, TEXT("ClockTick"), GetActorLocation(), 0.9f, 0.f);
}

void ASwStillnessDome::Release(AActor* A) { if (A) { A->CustomTimeDilation = 1.f; } }

void ASwStillnessDome::EndPlay(const EEndPlayReason::Type Reason)
{
	for (const TWeakObjectPtr<AActor>& A : Held) { Release(A.Get()); }
	Held.Empty();
	Super::EndPlay(Reason);
}

void ASwStillnessDome::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	const FLinearColor C = SpellColor(sw::ESpell::Hourwheel);
	if (Age > Lifetime)
	{
		ASwFX::Ring(this, GetActorLocation(), C, Radius, 60, -500.f, 0.5f, 8.f);
		Destroy();
		return;
	}
	const float Grow = FMath::InterpEaseOut(0.f, 1.f, FMath::Clamp(Age / 0.25f, 0.f, 1.f), 3.f);
	Shell->SetWorldScale3D(FVector(Radius * 2.f / 100.f * FMath::Max(Grow, 0.01f)));

	TSet<TWeakObjectPtr<AActor>> Inside;
	for (ASwEnemy* E : ASwEnemy::Near(this, GetActorLocation(), Radius * Grow)) { Inside.Add(E); }
	for (TActorIterator<ASwProjectile> It(GetWorld()); It; ++It)
	{
		if (FVector::Dist(It->GetActorLocation(), GetActorLocation()) < Radius * Grow) { Inside.Add(*It); }
	}
	for (const TWeakObjectPtr<AActor>& A : Inside)
	{
		if (AActor* Act = A.Get()) { Act->CustomTimeDilation = SlowTo; }
		if (!bReported && Cast<ASwEnemy>(A.Get()))
		{
			bReported = true;
			if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Notify(sw::EQuestEvent::TimeFreeze); }
		}
	}
	for (const TWeakObjectPtr<AActor>& A : Held) { if (!Inside.Contains(A)) { Release(A.Get()); } }
	Held = MoveTemp(Inside);

	// Floor dial: twelve marks and a sweeping hand, one turn over the dome's life.
	const FVector Floor = GetActorLocation() + FVector(0, 0, 6);
	ASwFX::Ring(this, Floor, C, Radius * Grow * 0.94f, 12, 0.f, 0.06f, 16.f);
	const float A = UE_TWO_PI * Age / Lifetime;
	ASwFX::Line(this, Floor, Floor + FVector(FMath::Cos(A), FMath::Sin(A), 0) * Radius * 0.85f * Grow, C, 18, 0.06f, 8.f);
}

// ------------------------------------------------------------------ Astral Gravity Well

ASwGravityWell::ASwGravityWell()
{
	PrimaryActorTick.bCanEverTick = true;
	Core = SwVisual(this, TEXT("Core"), nullptr);
	RootComponent = Core;
}

void ASwGravityWell::BeginPlay()
{
	Super::BeginPlay();
	Core->SetStaticMesh(SwAssets::Sphere());
	Core->SetMaterial(0, SwAssets::Glow(this, SpellColor(sw::ESpell::GravityWell), 9.f));
	ASwFX::Play(this, TEXT("GravityWell"), GetActorLocation(), FRotator::ZeroRotator, SpellColor(sw::ESpell::GravityWell));
	ASwFX::Sound(this, TEXT("GravityWell"), GetActorLocation(), 1.f, 0.f);
}

void ASwGravityWell::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	const FVector At = GetActorLocation();
	const FLinearColor Violet = SpellColor(sw::ESpell::GravityWell);
	const float K = FMath::Clamp(Age / PullTime, 0.f, 1.f);
	Core->SetWorldScale3D(FVector(0.35f + 0.75f * K + 0.06f * FMath::Sin(Age * 40.f)));

	// Two counter-rotating spiral arms, violet and gold, drawn inward.
	for (int32 i = 0; i < 4; ++i)
	{
		const float R = Radius * 0.62f * FMath::FRandRange(0.35f, 1.f);
		const float A = Age * 6.f + i * UE_HALF_PI - R * 0.006f;
		const FVector P = At + FVector(FMath::Cos(A) * R, FMath::Sin(A) * R, FMath::FRandRange(-40.f, 40.f) + 60.f * FMath::Sin(A));
		ASwFX::Burst(this, P, i % 2 ? SwColor::Gold : Violet, 1, R * 2.6f, 0.38f, 9.f, 0.f, At - P, 4.f);
	}
	for (ASwEnemy* E : ASwEnemy::Near(this, At, Radius)) { E->PullToward(At, 300.f + 620.f * K, Dt); }

	TArray<FOverlapResult> Props;
	GetWorld()->OverlapMultiByObjectType(Props, At, FQuat::Identity, FCollisionObjectQueryParams(ECC_PhysicsBody), FCollisionShape::MakeSphere(Radius));
	const bool bBurst = Age >= PullTime;
	for (const FOverlapResult& O : Props)
	{
		UPrimitiveComponent* P = O.GetComponent();
		if (!P || !P->IsSimulatingPhysics()) { continue; }
		if (bBurst) { P->AddRadialImpulse(At, Radius, 1500.f, RIF_Linear, true); }
		else { P->AddForce((At - P->GetComponentLocation()).GetSafeNormal() * 2600.f, NAME_None, true); }
	}
	if (!bBurst) { return; }

	for (ASwEnemy* E : ASwEnemy::Near(this, At, BurstRadius)) { E->Hurt(Damage, (E->Centre() - At).GetSafeNormal2D() * 900.f + FVector(0, 0, 260), TEXT("Well")); }
	ASwFX::Burst(this, At, Violet, 130, 1500.f, 0.9f, 12.f);
	ASwFX::Burst(this, At, SwColor::Gold, 70, 1100.f, 0.8f, 9.f, 400.f);
	ASwFX::Ring(this, At, SwColor::Gold, 60.f, 60, 1500.f, 0.5f, 12.f);
	ASwFX::Flash(this, At, Violet, 45000.f, 1500.f, 0.5f);
	ASwFX::Sound(this, TEXT("GravityBurst"), At, 1.2f);
	if (ASwCharacter* H = ASwCharacter::Get(this)) { H->AddShake(0.7f); }
	Destroy();
}

// ------------------------------------------------------------------ Mirror-Prism Shatter

ASwPrism::ASwPrism()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	for (int32 i = 0; i < 9; ++i) { Shards.Add(SwVisual(this, *FString::Printf(TEXT("Shard%d"), i), RootComponent)); }
}

void ASwPrism::Encase(ASwEnemy* E)
{
	Target = E;
	E->Bind(HoldTime + 0.1f);
	UMaterialInstanceDynamic* Glass = SwAssets::Veil(this, SpellColor(sw::ESpell::PrismShatter) * 2.f, 0.8f);
	for (UStaticMeshComponent* S : Shards)
	{
		SwDress(S, TEXT("Shard"), SwAssets::Cube(), FVector(0.03, 0.2, 0.6), SpellColor(sw::ESpell::PrismShatter));
		if (Glass) { S->SetMaterial(0, Glass); }
	}
	ASwFX::Sound(this, TEXT("PrismForm"), E->GetActorLocation(), 0.8f);
}

void ASwPrism::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	ASwEnemy* E = Target.Get();
	if (E) { SetActorLocation(E->Centre()); }
	const float Size = E ? FMath::Max(1.f, E->GetSimpleCollisionRadius() / 38.f) : 1.f;
	const float K = FMath::Clamp(Age / HoldTime, 0.f, 1.f);
	for (int32 i = 0; i < Shards.Num(); ++i)
	{
		const float A = i * 40.f + 260.f * Age * (1.f - K * 0.7f);
		const FVector D = FRotator(0, A, 0).Vector();
		const float R = FMath::InterpEaseOut(260.f, 62.f, FMath::Min(1.f, K * 1.6f), 3.f) * Size;
		Shards[i]->SetRelativeLocationAndRotation(D * R + FVector(0, 0, ((i % 3) - 1) * 62.f * Size), FRotator(8.f * ((i % 3) - 1), A, 0));
	}
	if (Age < HoldTime) { return; }

	const FVector At = GetActorLocation();
	const FLinearColor C = SpellColor(sw::ESpell::PrismShatter);
	ASwFX::Play(this, TEXT("PrismShatter"), At, FRotator::ZeroRotator, C);
	ASwFX::Burst(this, At, C, 60, 1100.f, 0.8f, 9.f, 900.f);
	ASwFX::Flash(this, At, C, 14000.f, 800.f, 0.3f);
	ASwFX::Sound(this, TEXT("PrismShatter"), At);
	for (ASwEnemy* N : ASwEnemy::Near(this, At, SplashRadius))
	{
		N->Hurt(N == E ? Damage : Splash, (N->Centre() - At).GetSafeNormal2D() * 220.f, TEXT("Prism"));
	}
	Destroy();
}

// ------------------------------------------------------------------ Celestial Spear Barrage

ASwSpearBarrage::ASwSpearBarrage()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	for (int32 i = 0; i < Count; ++i) { Mouths.Add(SwVisual(this, *FString::Printf(TEXT("Mouth%d"), i), RootComponent)); }
}

FVector ASwSpearBarrage::Mouth(int32 i) const
{
	return FRotator(0, i * 360.f / Count, 0).RotateVector(FVector(360, 0, 0)) + FVector(0, 0, Height + (i % 2) * 90.f);
}

void ASwSpearBarrage::BeginPlay()
{
	Super::BeginPlay();
	for (int32 i = 0; i < Count; ++i)
	{
		Mouths[i]->SetRelativeLocation(Mouth(i));
		Mouths[i]->SetRelativeRotation((-Mouth(i)).Rotation());
		SwDress(Mouths[i], TEXT("GateFrame"), SwAssets::Sphere(), FVector(0.05, 1.8, 3.0), SwColor::Gold);
	}
	ASwFX::Play(this, TEXT("SpearBarrage"), GetActorLocation(), FRotator::ZeroRotator, SwColor::Gold);
	ASwFX::Sound(this, TEXT("GateOpen"), GetActorLocation(), 0.6f);
}

void ASwSpearBarrage::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	if (Track.IsValid() && Track->IsAlive())
	{
		// Drift after the target, slowly enough that a mobile foe can step out of the last spears.
		const FVector Foot = Track->Centre() - FVector(0, 0, Track->GetSimpleCollisionHalfHeight());
		SetActorLocation(FMath::VInterpConstantTo(GetActorLocation(), Foot, Dt, 420.f));
	}
	const float Open = FMath::Clamp(Age / 0.3f, 0.01f, 1.f) * FMath::Clamp((2.2f - Age) / 0.3f, 0.01f, 1.f);
	for (UStaticMeshComponent* M : Mouths) { M->SetRelativeScale3D(FVector(0.5f * Open)); }
	ASwFX::Ring(this, GetActorLocation() + FVector(0, 0, 8), SwColor::Gold, Spread, 24, 0.f, 0.06f, 8.f);
	while (Fired < Count && Age > 0.45f + Fired * 0.16f)
	{
		const FVector From = GetActorLocation() + Mouth(Fired);
		const FVector Aim = GetActorLocation() + FRotator(0, Fired * 141.f, 0).RotateVector(FVector(Fired == 0 ? 0.f : Spread * 0.6f, 0, 0));
		ASwProjectile::Fire(this, ASwCharacter::Get(this), From, (Aim - From).GetSafeNormal() * 3400.f, Damage, true, Splash);
		ASwFX::Sound(this, TEXT("SpearFall"), From, 0.8f);
		ASwFX::Ring(this, From, SwColor::Gold, 30.f, 14, 200.f, 0.3f, 6.f, Aim - From);
		++Fired;
	}
	if (Age > 2.2f) { Destroy(); }
}

// ------------------------------------------------------------------ Runic Sky-Steps

ASwSkyStep::ASwSkyStep()
{
	PrimaryActorTick.bCanEverTick = true;
	Slab = CreateDefaultSubobject<UBoxComponent>(TEXT("Slab"));
	RootComponent = Slab;
	Slab->SetMobility(EComponentMobility::Movable);
	Slab->InitBoxExtent(FVector(sw::FMoveTuning::StepHalf - 8, sw::FMoveTuning::StepHalf - 8, 10));
	Slab->SetCollisionProfileName(TEXT("BlockAll"));
	Slab->SetCollisionResponseToChannel(ECC_Camera, ECR_Ignore);
	Slab->SetCollisionEnabled(ECollisionEnabled::NoCollision); // solid once it has faded in
	Body = SwVisual(this, TEXT("Body"), Slab);
	Body->SetRelativeLocation(FVector(0, 0, 10));
	Body->SetVisibility(false);
}

void ASwSkyStep::BeginPlay()
{
	Super::BeginPlay();
	SwDress(Body, TEXT("SkyStep"), SwAssets::Cylinder(), FVector(1.6, 1.6, 0.12), SwColor::Gold);
}

void ASwSkyStep::Raise(const UObject* Ctx, const FVector& Feet, float Yaw)
{
	using M = sw::FMoveTuning;
	for (TActorIterator<ASwSkyStep> It(Ctx->GetWorld()); It; ++It) { It->Age = FMath::Max(It->Age, float(M::StepLife) - 2.5f); } // older flights fade out soon
	const FVector Fwd = FRotator(0, Yaw, 0).Vector();
	for (int32 i = 0; i < M::StepCount; ++i)
	{
		const FVector Top = Feet + Fwd * (M::StepFirst + M::StepSpacing * i) + FVector(0, 0, M::StepRise * (i + 1));
		if (ASwSkyStep* S = Ctx->GetWorld()->SpawnActor<ASwSkyStep>(Top - FVector(0, 0, 10), FRotator(0, Yaw, 0))) { S->Delay = i * 0.07f; }
	}
	ASwFX::Sound(Ctx, TEXT("SkyStep"), Feet, 0.9f, 0.f);
}

void ASwSkyStep::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	const float T = Age - Delay;
	if (T < 0.f) { return; }
	if (!bAnnounced)
	{
		bAnnounced = true;
		Body->SetVisibility(true);
		Slab->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
		ASwFX::Play(this, TEXT("SkyStep"), GetActorLocation(), FRotator::ZeroRotator, SwColor::Gold);
		ASwFX::Ring(this, GetActorLocation(), SwColor::Gold, 70.f, 22, 140.f, 0.4f, 6.f);
	}
	const float Left = sw::FMoveTuning::StepLife - Age;
	const float In = FMath::InterpEaseOut(0.2f, 1.f, FMath::Clamp(T / 0.18f, 0.f, 1.f), 3.f);
	const bool bBlink = Left < 2.f && FMath::Fmod(Left, 0.3f) < 0.1f; // warns before it goes
	Body->SetVisibility(!bBlink);
	Body->SetRelativeLocation(FVector(0, 0, 10 - 40.f * (1.f - In)));
	if (Left <= 0.f)
	{
		ASwFX::Burst(this, GetActorLocation(), SwColor::Gold, 18, 220.f, 0.6f, 6.f, 300.f);
		Destroy();
	}
}

// ------------------------------------------------------------------ Parallax Echoes

ASwEcho::ASwEcho()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	Figure = CreateDefaultSubobject<USwFigureComponent>(TEXT("Figure"));
	Figure->SetupAttachment(RootComponent);
	Figure->SetRelativeLocation(FVector(0, 0, -92));
	Blade = SwVisual(this, TEXT("Blade"), RootComponent);
	Trail = CreateDefaultSubobject<USwBladeTrail>(TEXT("Trail"));
	Trail->SetupAttachment(RootComponent);
}

void ASwEcho::Start(ASwEnemy* InTarget, float InAngle)
{
	Target = InTarget;
	Angle = InAngle;
	const FLinearColor C = SpellColor(sw::ESpell::Echoes);
	UMaterialInterface* Ghost = SwAssets::Veil(this, C * 3.f, 0.7f);
	Figure->Build(TEXT("Hero"), Ghost ? Ghost : static_cast<UMaterialInterface*>(SwAssets::Glow(this, C, 1.2f)));
	Blade->AttachToComponent(Figure->Joint(sw::ArmLR), FAttachmentTransformRules::KeepRelativeTransform);
	Blade->SetRelativeLocationAndRotation(FVector(0, 0, -30), FRotator(-90, 0, 0));
	SwDress(Blade, TEXT("WristBlade"), SwAssets::Cube(), FVector(0.8, 0.02, 0.1), C);
	Blade->SetMaterial(0, SwAssets::Glow(this, C, 8.f));
	Trail->Setup(Blade, 10.f, 84.f, C);
	ASwFX::Play(this, TEXT("Echo"), GetActorLocation(), FRotator::ZeroRotator, C);
	ASwFX::Burst(this, GetActorLocation(), C, 26, 380.f, 0.5f, 7.f);
}

void ASwEcho::Mimic(int32 Step)
{
	Swing = Step;
	SwingTime = 0.f;
	SinceSwing = 0.f;
	bHit = false;
	Figure->Play(sw::EAct(int32(sw::EAct::Blade1) + Step));
}

void ASwEcho::MimicAll(const UObject* Ctx, int32 Step)
{
	for (TActorIterator<ASwEcho> It(Ctx->GetWorld()); It; ++It) { It->Mimic(Step); }
}

void ASwEcho::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	SinceSwing += Dt;
	const FLinearColor C = SpellColor(sw::ESpell::Echoes);
	if (Age > Lifetime)
	{
		ASwFX::Burst(this, GetActorLocation(), C, 34, 300.f, 0.7f, 7.f, -120.f);
		Destroy();
		return;
	}
	if (!Target.IsValid() || !Target->IsAlive())
	{
		ASwEnemy* Best = nullptr;
		for (ASwEnemy* E : ASwEnemy::Near(this, GetActorLocation(), 1600.f))
		{
			if (!Best || FVector::Dist(E->Centre(), GetActorLocation()) < FVector::Dist(Best->Centre(), GetActorLocation())) { Best = E; }
		}
		Target = Best;
	}
	if (ASwEnemy* E = Target.Get())
	{
		const float R = E->GetSimpleCollisionRadius() + 115.f;
		FVector Spot = E->Centre() + FRotator(0, Angle, 0).Vector() * R;
		Spot.Z = E->Centre().Z - E->GetSimpleCollisionHalfHeight() + 92.f;
		SetActorLocation(FMath::VInterpTo(GetActorLocation(), Spot, Dt, 9.f));
		SetActorRotation(FRotator(0, (E->Centre() - GetActorLocation()).Rotation().Yaw, 0));
		if (SinceSwing > 0.75f) { Mimic((Swing + 1) % sw::FComboMachine::NumSteps); } // keeps fighting if the hero pauses
	}
	const sw::FComboStep& S = sw::FComboMachine::Step(Swing);
	if (SwingTime >= 0.f)
	{
		SwingTime += Dt;
		if (!bHit && SwingTime >= S.HitTime)
		{
			bHit = true;
			if (ASwEnemy* E = Target.Get())
			{
				E->Hurt(S.Damage * DamageScale, FVector::ZeroVector, TEXT("Echo"));
				ASwFX::Burst(this, E->Centre(), C, 10, 420.f, 0.35f, 6.f);
				ASwFX::Sound(this, TEXT("BladeHit"), E->Centre(), 0.4f, 0.15f);
			}
		}
		if (SwingTime > S.Duration) { SwingTime = -1.f; }
	}
	Trail->SetEmitting(SwingTime >= 0.f && SwingTime < S.HitTime + 0.12f);
}

// ------------------------------------------------------------------ Ancient Spell Tomes

ASwTome::ASwTome()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	Pedestal = SwVisual(this, TEXT("Pedestal"), RootComponent);
	Pedestal->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Book = SwVisual(this, TEXT("Book"), RootComponent);
	Book->SetRelativeLocation(FVector(0, 0, 140));
	Light = CreateDefaultSubobject<UPointLightComponent>(TEXT("Light"));
	Light->SetupAttachment(RootComponent);
	Light->SetRelativeLocation(FVector(0, 0, 180));
	Light->SetIntensity(6000.f);
	Light->SetAttenuationRadius(620.f);
	Light->SetCastShadows(false);
	UBoxComponent* Block = CreateDefaultSubobject<UBoxComponent>(TEXT("Block"));
	Block->SetupAttachment(RootComponent);
	Block->InitBoxExtent(FVector(34, 34, 48));
	Block->SetRelativeLocation(FVector(0, 0, 48));
	Block->SetCollisionProfileName(TEXT("BlockAll"));
}

void ASwTome::Setup(sw::ESpell InSpell)
{
	Kind = InSpell;
	SwDress(Pedestal, TEXT("Pedestal"), SwAssets::Cylinder(), FVector(0.6, 0.6, 0.95), SwColor::Pale * 0.1f);
	SwDress(Book, TEXT("Tome"), SwAssets::Cube(), FVector(0.36, 0.5, 0.08), SpellColor(Kind));
	Light->SetLightColor(SpellColor(Kind));
}

void ASwTome::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	if (bClaimed) { return; }
	Book->SetRelativeLocationAndRotation(FVector(0, 0, 140 + 9 * FMath::Sin(Age * 1.8f)), FRotator(12, Age * 34.f, 0));
	if (FMath::FRand() < Dt * 26.f) // rising motes make a tome visible from other islands
	{
		const FVector P = GetActorLocation() + FVector(FMath::FRandRange(-26.f, 26.f), FMath::FRandRange(-26.f, 26.f), 120);
		ASwFX::Burst(this, P, SpellColor(Kind), 1, 420.f, 2.4f, 7.f, -60.f, FVector::UpVector, 3.f);
	}
}

ASwTome* ASwTome::InReach(const UObject* Ctx, const FVector& At)
{
	for (TActorIterator<ASwTome> It(Ctx->GetWorld()); It; ++It)
	{
		if (!It->bClaimed && FVector::Dist2D(It->GetActorLocation(), At) < 210.f && FMath::Abs(It->GetActorLocation().Z - At.Z) < 220.f) { return *It; }
	}
	return nullptr;
}

void ASwTome::Claim()
{
	if (bClaimed) { return; }
	bClaimed = true;
	const FLinearColor C = SpellColor(Kind);
	const FVector At = Book->GetComponentLocation();
	ASwFX::Play(this, TEXT("SpellUnlock"), At, FRotator::ZeroRotator, C);
	for (int32 i = 0; i < 3; ++i) { ASwFX::Ring(this, At + FVector(0, 0, i * 26.f - 26.f), C, 30.f + 22.f * i, 40, 460.f, 0.9f, 8.f); }
	ASwFX::Burst(this, At, C, 90, 760.f, 1.3f, 8.f, -120.f);
	ASwFX::Flash(this, At, C, 26000.f, 1200.f, 0.9f);
	ASwFX::Sound2D(this, TEXT("SpellUnlock"));
	Book->SetVisibility(false);
	Light->SetIntensity(800.f);
}

// ------------------------------------------------------------------ small residents

ASwAnchor::ASwAnchor()
{
	PrimaryActorTick.bCanEverTick = true;
	Body = SwVisual(this, TEXT("Body"), nullptr);
	RootComponent = Body;
}
void ASwAnchor::BeginPlay() { Super::BeginPlay(); SwDress(Body, TEXT("Anchor"), SwAssets::Sphere(), FVector(0.6), SwColor::Gold); }
void ASwAnchor::Tick(float Dt) { Super::Tick(Dt); AddActorLocalRotation(FRotator(0, 24.f * Dt, 0)); }

ASwUrn::ASwUrn()
{
	Ball = CreateDefaultSubobject<USphereComponent>(TEXT("Ball"));
	RootComponent = Ball;
	Ball->SetMobility(EComponentMobility::Movable);
	Ball->InitSphereRadius(24.f);
	Ball->SetCollisionProfileName(TEXT("PhysicsActor"));
	Ball->SetLinearDamping(0.4f);
	Ball->SetAngularDamping(1.6f);
	Body = SwVisual(this, TEXT("Body"), Ball);
}
void ASwUrn::BeginPlay()
{
	Super::BeginPlay();
	SwDress(Body, TEXT("Urn"), SwAssets::Sphere(), FVector(0.48), SwColor::Gold * 0.2f);
	Ball->SetSimulatePhysics(true);
	Ball->SetMassOverrideInKg(NAME_None, 14.f);
}

ASwArchivist::ASwArchivist()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	Figure = CreateDefaultSubobject<USwFigureComponent>(TEXT("Figure"));
	Figure->SetupAttachment(RootComponent);
}
void ASwArchivist::BeginPlay() { Super::BeginPlay(); Figure->Build(TEXT("Sage")); }
void ASwArchivist::Tick(float Dt)
{
	Super::Tick(Dt);
	const ASwCharacter* H = ASwCharacter::Get(this);
	if (!H || FVector::Dist(H->GetActorLocation(), GetActorLocation()) > 900.f) { return; }
	const float Want = (H->GetActorLocation() - GetActorLocation()).Rotation().Yaw;
	SetActorRotation(FRotator(0, FMath::FixedTurn(GetActorRotation().Yaw, Want, 120.f * Dt), 0));
	if (!bGreeted)
	{
		bGreeted = true;
		Figure->Play(sw::EAct::CastUp);
		if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Say(TEXT("Tobren Hale: Maren! The rift is waking. Warm up on those wisps, then fetch the tome from the shrine to the south."), 8.f); }
	}
}
