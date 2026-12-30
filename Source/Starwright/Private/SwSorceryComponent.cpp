#include "SwSorceryComponent.h"
#include "SpellProgressionComponent.h"
#include "SwAssets.h"
#include "SwCharacter.h"
#include "SwEnemy.h"
#include "SwFigureComponent.h"
#include "SwFX.h"
#include "SwGameMode.h"
#include "SwWorldActors.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Materials/MaterialInstanceDynamic.h"

USwSorceryComponent::USwSorceryComponent() { PrimaryComponentTick.bCanEverTick = true; }

void USwSorceryComponent::BeginPlay()
{
	Super::BeginPlay();
	Hero = Cast<ASwCharacter>(GetOwner());
	if (!Hero) { return; }
	const FLinearColor Teal = SpellColor(sw::ESpell::Blades);

	auto MakeMesh = [this](USceneComponent* Parent, const TCHAR* Art, const FVector& At, const FRotator& Rot, const FVector& Stand, const FLinearColor& Tint)
	{
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(Hero);
		C->SetMobility(EComponentMobility::Movable);
		C->SetupAttachment(Parent);
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		C->SetCastShadow(false);
		C->SetRelativeLocationAndRotation(At, Rot);
		if (UStaticMesh* M = SwAssets::Mesh(Art)) { C->SetStaticMesh(M); }
		else { C->SetStaticMesh(SwAssets::Cube()); C->SetRelativeScale3D(Stand); C->SetMaterial(0, SwAssets::Glow(C, Tint)); }
		C->RegisterComponent();
		return C;
	};
	// Blades run along the forearm; the greatblade is cocked forward in a two-handed grip.
	BladeR = MakeMesh(Hero->Figure->Joint(sw::ArmLR), TEXT("WristBlade"), FVector(0, 0, -30), FRotator(-90, 0, 0), FVector(0.8, 0.02, 0.1), Teal);
	BladeL = MakeMesh(Hero->Figure->Joint(sw::ArmLL), TEXT("WristBlade"), FVector(0, 0, -30), FRotator(-90, 0, 0), FVector(0.8, 0.02, 0.1), Teal);
	Great = MakeMesh(Hero->Figure->Joint(sw::ArmLR), TEXT("Greatblade"), FVector(2, -10, -32), FRotator(-62, 0, 0), FVector(2.1, 0.03, 0.24), Teal);
	for (UStaticMeshComponent* B : {BladeR.Get(), BladeL.Get(), Great.Get()})
	{
		B->SetVisibility(false);
		USwBladeTrail* T = NewObject<USwBladeTrail>(Hero);
		T->SetupAttachment(Hero->GetRootComponent());
		T->RegisterComponent();
		T->Setup(B, B == Great ? 30.f : 12.f, B == Great ? 208.f : 84.f, Teal);
		Trails.Add(T);
	}
	for (const sw::EJoint J : {sw::ArmLR, sw::ArmLL})
	{
		USceneComponent* Hub = NewObject<USceneComponent>(Hero);
		Hub->SetMobility(EComponentMobility::Movable);
		Hub->SetupAttachment(Hero->Figure->Joint(J));
		Hub->SetRelativeLocation(FVector(0, 0, -46));
		Hub->RegisterComponent();
		WardHubs.Add(Hub);
		for (int32 i = 0; i < 6; ++i)
		{
			MakeMesh(Hub, TEXT("WardPetal"), FVector::ZeroVector, FRotator(0, 0, i * 60.f), FVector(0.02, 0.5, 0.2), SpellColor(sw::ESpell::Wards));
		}
		Hub->SetVisibility(false, true);
	}
}

// ------------------------------------------------------------------ Zenith Blades

void USwSorceryComponent::PressBlades()
{
	if (!Hero || !Hero->IsAlive() || Hero->IsDriven() || WardState.IsUp()) { return; }
	ComboState.Press();
}

void USwSorceryComponent::StartSwing(int32 Step)
{
	const sw::FComboStep& S = sw::FComboMachine::Step(Step);
	Hero->Figure->Play(sw::EAct(int32(sw::EAct::Blade1) + Step));
	BladeShow = S.Duration + 0.25f;
	BladeL->SetVisibility(!S.bGreatblade);
	BladeR->SetVisibility(!S.bGreatblade);
	Great->SetVisibility(S.bGreatblade);
	Trails[0]->SetEmitting(Step == 0);
	Trails[1]->SetEmitting(Step == 1);
	Trails[2]->SetEmitting(Step == 2);

	// Soft lock: turn to the nearest foe in reach, otherwise where the camera looks.
	float Yaw = Hero->AimRotation().Yaw, Lunge = S.Lunge;
	if (const ASwEnemy* E = Hero->FindTarget(520.f, 75.f))
	{
		const FVector To = E->Centre() - Hero->GetActorLocation();
		Yaw = To.Rotation().Yaw;
		if (To.Size2D() < 150.f + E->GetSimpleCollisionRadius()) { Lunge = 0.f; }
	}
	Hero->FaceYaw(Yaw);
	if (Hero->GetCharacterMovement()->IsMovingOnGround()) { Hero->GetCharacterMovement()->Velocity = Hero->GetActorForwardVector() * Lunge; }
	ASwFX::Sound(this, S.bGreatblade ? TEXT("BladeSlam") : Step == 0 ? TEXT("BladeSwing1") : TEXT("BladeSwing2"), Hero->GetActorLocation(), 0.9f);
	ASwFX::Burst(this, Hero->Figure->Hand(Step != 1), SpellColor(sw::ESpell::Blades), S.bGreatblade ? 24 : 8, 260.f, 0.35f, 5.f);
	ASwEcho::MimicAll(this, Step);
}

void USwSorceryComponent::Strike(int32 Step)
{
	const sw::FComboStep& S = sw::FComboMachine::Step(Step);
	const FLinearColor Teal = SpellColor(sw::ESpell::Blades);
	const FVector At = Hero->GetActorLocation(), Fwd = Hero->GetActorForwardVector();
	int32 Hits = 0;
	for (ASwEnemy* E : ASwEnemy::Near(this, At, S.Reach))
	{
		const FVector To = E->Centre() - At;
		if (FVector::DotProduct(To.GetSafeNormal2D(), Fwd) < FMath::Cos(FMath::DegreesToRadians(S.ArcDeg))) { continue; }
		++Hits;
		const FVector Spark = E->Centre() - To.GetSafeNormal() * E->GetSimpleCollisionRadius() * 0.7f + FVector(0, 0, 20);
		ASwFX::Play(this, TEXT("BladeHit"), Spark, Fwd.Rotation(), Teal);
		ASwFX::Burst(this, Spark, Teal, S.bGreatblade ? 46 : 20, 760.f, 0.4f, 6.f, 500.f, Fwd, 60.f);
		ASwFX::Flash(this, Spark, Teal, 6000.f, 480.f, 0.16f);
		ASwFX::Sound(this, TEXT("BladeHit"), Spark, S.bGreatblade ? 1.1f : 0.8f);
		E->Hurt(S.Damage, Fwd * (S.bGreatblade ? 720.f : 260.f), TEXT("Blade"));
	}
	if (S.bGreatblade)
	{
		const FVector Floor = Hero->Feet() + Fwd * 190.f + FVector(0, 0, 10);
		ASwFX::Play(this, TEXT("GreatbladeSlam"), Floor, Fwd.Rotation(), Teal);
		ASwFX::Ring(this, Floor, Teal, 40.f, 46, 820.f, 0.42f, 9.f);
		ASwFX::Burst(this, Floor, Teal, 40, 620.f, 0.7f, 7.f, 900.f, FVector::UpVector, 55.f);
		ASwFX::Flash(this, Floor + FVector(0, 0, 60), Teal, 16000.f, 900.f, 0.3f);
		Hero->AddShake(Hits > 0 ? 0.65f : 0.35f);
	}
	else if (Hits > 0) { Hero->AddShake(0.14f); }
	if (Hits > 0) { Hero->HitStop(S.HitStop); }
}

// ------------------------------------------------------------------ Halo Wards

void USwSorceryComponent::RaiseWards()
{
	if (!Hero || !Hero->IsAlive() || Hero->IsDriven()) { return; }
	ComboState.Cancel();
	WardState.Raise(GetWorld()->GetTimeSeconds());
	Hero->Figure->Play(sw::EAct::Ward);
	Hero->FaceYaw(Hero->AimRotation().Yaw);
	ASwFX::Sound(this, TEXT("WardUp"), Hero->GetActorLocation(), 0.6f);
	for (const USceneComponent* H : WardHubs) { ASwFX::Ring(this, H->GetComponentLocation(), SpellColor(sw::ESpell::Wards), 14.f, 18, 230.f, 0.3f, 5.f, Hero->GetActorForwardVector()); }
}

void USwSorceryComponent::LowerWards() { WardState.Lower(GetWorld()->GetTimeSeconds()); }

void USwSorceryComponent::OnWardStruck(bool bParried, const FVector& From)
{
	const FVector At = Hero->GetActorLocation() + (From - Hero->GetActorLocation()).GetSafeNormal() * 70.f;
	const FLinearColor C = SpellColor(sw::ESpell::Wards);
	WardSpin += 90.f;
	ASwFX::Play(this, bParried ? TEXT("Parry") : TEXT("Block"), At, Hero->GetActorRotation(), C);
	ASwFX::Burst(this, At, C, bParried ? 50 : 16, bParried ? 900.f : 420.f, 0.45f, 6.f);
	ASwFX::Sound(this, bParried ? TEXT("Parry") : TEXT("WardBlock"), At, bParried ? 1.1f : 0.8f);
	if (bParried)
	{
		ASwFX::Ring(this, At, C, 30.f, 40, 700.f, 0.4f, 8.f, Hero->GetActorForwardVector());
		ASwFX::Flash(this, At, C, 15000.f, 900.f, 0.25f);
		Hero->HitStop(0.09f);
		Hero->AddShake(0.3f);
	}
}

void USwSorceryComponent::TickWards(float Dt)
{
	const bool bUp = WardState.IsBlocking(GetWorld()->GetTimeSeconds());
	if (bUp) { Hero->FaceYaw(Hero->AimRotation().Yaw); } else { Hero->Figure->Stop(sw::EAct::Ward); }
	WardOpen = FMath::FInterpTo(WardOpen, bUp ? 1.f : 0.f, Dt, 22.f);
	WardSpin += Dt * 150.f;
	for (int32 i = 0; i < WardHubs.Num(); ++i)
	{
		WardHubs[i]->SetVisibility(WardOpen > 0.04f, true);
		WardHubs[i]->SetRelativeScale3D(FVector(FMath::Max(WardOpen, 0.01f) * 0.85f));
		// The petals lie across the forearm, so the hub's X points down it and roll spins the fan.
		const float Roll = i == 0 ? WardSpin : -WardSpin;
		WardHubs[i]->SetRelativeRotation((FRotator(-90, 0, 0).Quaternion() * FRotator(0, 0, Roll).Quaternion()).Rotator());
	}
}

// ------------------------------------------------------------------ Comet Lash

bool USwSorceryComponent::CastLash()
{
	if (!Hero || !Hero->IsAlive() || Hero->IsDriven()) { return false; }
	const FVector Eye = Hero->Camera ? Hero->GetActorLocation() + FVector(0, 0, 60) : Hero->GetActorLocation();
	const FVector Look = Hero->AimRotation().Vector();

	ASwAnchor* Best = nullptr;
	float BestDot = FMath::Cos(FMath::DegreesToRadians(16.f));
	for (TActorIterator<ASwAnchor> It(GetWorld()); It; ++It)
	{
		const FVector To = It->GetActorLocation() - Eye;
		const float Dot = FVector::DotProduct(To.GetSafeNormal(), Look);
		if (To.Size() < sw::FMoveTuning::LashRange && Dot > BestDot) { Best = *It; BestDot = Dot; }
	}
	ASwEnemy* Foe = Best ? nullptr : Hero->FindTarget(1500.f, 26.f);
	if (!Best && !Foe)
	{
		if (Hero->Spells->IsReady(sw::ESpell::Lash))
		{
			if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Hint(TEXT("Aim at a gold anchor or a foe")); }
		}
		return false;
	}
	if (!Hero->Spells->Pay(sw::ESpell::Lash)) { return false; }
	ComboState.Cancel();
	LashTime = 0.f;
	Hero->Figure->Play(sw::EAct::Lash);
	const FVector At = Best ? Best->GetActorLocation() : Foe->Centre();
	Hero->FaceYaw((At - Hero->GetActorLocation()).Rotation().Yaw);
	ASwFX::Sound(this, TEXT("Lash"), Hero->GetActorLocation());
	ASwFX::Play(this, TEXT("Lash"), At, FRotator::ZeroRotator, SpellColor(sw::ESpell::Lash));
	if (Best)
	{
		Grapple = Best;
		GrappleTime = 0.f;
		Hero->SetDriven(true);
	}
	else
	{
		Leashed = Foe;
		Foe->Bind(2.6f);
		Foe->Hurt(12.f, FVector::ZeroVector, TEXT("Lash"));
	}
	return true;
}

void USwSorceryComponent::TickLash(float Dt)
{
	const FLinearColor C = SpellColor(sw::ESpell::Lash);
	const FVector Hand = Hero->Figure->Hand(true);
	if (ASwAnchor* A = Grapple.Get())
	{
		GrappleTime += Dt;
		const FVector To = A->GetActorLocation() - Hero->GetActorLocation();
		ASwFX::Rope(this, Hand, A->GetActorLocation(), C, 26.f * FMath::Max(0.f, 1.f - GrappleTime * 4.f), GrappleTime);
		if (GrappleTime < 0.14f) { return; } // the lash has to arrive first
		UCharacterMovementComponent* M = Hero->GetCharacterMovement();
		M->Velocity = To.GetSafeNormal() * FMath::Min(2300.f, 900.f + GrappleTime * 4200.f);
		const float Travelled = M->Velocity.Size() * Dt;
		FHitResult Block;
		Hero->SetActorLocation(Hero->GetActorLocation() + To.GetSafeNormal() * FMath::Min(Travelled, float(To.Size())), true, &Block);
		if (To.Size() < 170.f || GrappleTime > 1.6f || Block.bBlockingHit)
		{
			// Let go with a boost along the look direction, enough to carry over to the next island.
			const FVector Fling = Hero->AimRotation().Vector().GetSafeNormal2D() * 980.f + FVector(0, 0, 560);
			Grapple.Reset();
			Hero->SetDriven(false);
			Hero->LaunchCharacter(Fling, true, true);
			ASwFX::Burst(this, Hero->GetActorLocation(), C, 26, 460.f, 0.5f, 7.f);
			ASwFX::Sound(this, TEXT("Dash"), Hero->GetActorLocation());
		}
		return;
	}
	if (LashTime >= 0.f)
	{
		LashTime += Dt;
		ASwEnemy* E = Leashed.Get();
		if (!E || !E->IsAlive() || LashTime > 1.1f) { LashTime = -1.f; Leashed.Reset(); return; }
		ASwFX::Rope(this, Hand, E->Centre(), C, 30.f * FMath::Max(0.f, 1.f - LashTime * 4.f), LashTime);
		// Coils around the captive.
		const float A = LashTime * 16.f;
		const float R = E->GetSimpleCollisionRadius() + 16.f;
		for (int32 i = 0; i < 3; ++i)
		{
			const float B = A + i * 2.1f;
			ASwFX::Burst(this, E->Centre() + FVector(FMath::Cos(B) * R, FMath::Sin(B) * R, (i - 1) * 42.f), C, 1, 20.f, 0.35f, 8.f);
		}
		if (LashTime > 0.18f && LashTime < 0.62f && FVector::Dist2D(E->Centre(), Hero->GetActorLocation()) > 190.f + E->GetSimpleCollisionRadius())
		{
			E->PullToward(Hero->GetActorLocation(), 2500.f, Dt);
		}
	}
}

// ------------------------------------------------------------------ Eclipse Gates and Parallax Echoes

bool USwSorceryComponent::CastGates()
{
	if (!Hero || !Hero->IsAlive() || Hero->IsDriven()) { return false; }
	const float Yaw = Hero->AimRotation().Yaw;
	const FVector Fwd = FRotator(0, Yaw, 0).Vector();
	FVector Far;
	if (!Hero->AimGround(4200.f, Far) || FVector::Dist2D(Far, Hero->GetActorLocation()) < 420.f)
	{
		if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Hint(TEXT("Aim the far gate at solid ground")); }
		return false;
	}
	if (!Hero->Spells->Pay(sw::ESpell::Gates)) { return false; }
	Hero->Figure->Play(sw::EAct::Cast);
	Hero->FaceYaw(Yaw);
	const FVector Near = Hero->Feet() + Fwd * 230.f + FVector(0, 0, 152);
	ASwGate::OpenPair(this, Near, Yaw + 180.f, Far + FVector(0, 0, 152), Yaw);
	return true;
}

bool USwSorceryComponent::CastEchoes()
{
	if (!Hero || !Hero->IsAlive() || Hero->IsDriven()) { return false; }
	ASwEnemy* E = Hero->FindTarget(1600.f, 50.f);
	if (!E)
	{
		if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Hint(TEXT("Echoes need a foe to surround")); }
		return false;
	}
	if (!Hero->Spells->Pay(sw::ESpell::Echoes)) { return false; }
	Hero->Figure->Play(sw::EAct::CastUp);
	const float Back = (Hero->GetActorLocation() - E->Centre()).Rotation().Yaw;
	for (int32 i = 0; i < 3; ++i)
	{
		const float A = Back + 180.f + (i - 1) * 90.f; // leave the hero's own side of the target open
		const FVector At = E->Centre() + FRotator(0, A, 0).Vector() * (E->GetSimpleCollisionRadius() + 150.f);
		if (ASwEcho* X = GetWorld()->SpawnActor<ASwEcho>(At, (E->Centre() - At).Rotation())) { X->Start(E, A); }
	}
	ASwFX::Sound(this, TEXT("Echoes"), E->Centre());
	if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Notify(sw::EQuestEvent::EchoesCast); }
	return true;
}

void USwSorceryComponent::Interrupt()
{
	ComboState.Cancel();
	WardState.Lower(GetWorld()->GetTimeSeconds());
	if (Grapple.IsValid()) { Grapple.Reset(); Hero->SetDriven(false); }
	Leashed.Reset();
	LashTime = -1.f;
	for (USwBladeTrail* T : Trails) { T->SetEmitting(false); }
}

void USwSorceryComponent::TickComponent(float Dt, ELevelTick Type, FActorComponentTickFunction* Fn)
{
	Super::TickComponent(Dt, Type, Fn);
	if (!Hero) { return; }
	float Step = Dt;
	for (sw::EComboEvent E; (E = ComboState.Tick(Step)) != sw::EComboEvent::None; Step = 0.f)
	{
		if (E == sw::EComboEvent::SwingStarted) { StartSwing(ComboState.CurrentStep()); }
		else if (E == sw::EComboEvent::HitFrame) { Strike(ComboState.CurrentStep()); }
		else { for (USwBladeTrail* T : Trails) { T->SetEmitting(false); } }
	}
	BladeShow -= Dt;
	if (BladeShow <= 0.f) { for (UStaticMeshComponent* B : {BladeR.Get(), BladeL.Get(), Great.Get()}) { B->SetVisibility(false); } }
	TickWards(Dt);
	TickLash(Dt);
}
