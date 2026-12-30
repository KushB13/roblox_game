#include "SwHourwheelComponent.h"
#include "SpellProgressionComponent.h"
#include "SwAssets.h"
#include "SwCharacter.h"
#include "SwEnemy.h"
#include "SwFigureComponent.h"
#include "SwFX.h"
#include "SwGameMode.h"
#include "SwHealthComponent.h"
#include "SwSorceryComponent.h"
#include "SwWorldActors.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"

USwHourwheelComponent::USwHourwheelComponent() { PrimaryComponentTick.bCanEverTick = true; }

void USwHourwheelComponent::BeginPlay()
{
	Super::BeginPlay();
	Hero = Cast<ASwCharacter>(GetOwner());
	if (!Hero) { return; }
	DialRoot = NewObject<USceneComponent>(Hero);
	DialRoot->SetMobility(EComponentMobility::Movable);
	DialRoot->SetupAttachment(Hero->Figure->Joint(sw::Chest));
	DialRoot->SetRelativeLocation(FVector(-30, 0, 30));
	DialRoot->RegisterComponent();
	const TCHAR* Art[] = {TEXT("Hourwheel"), TEXT("HourHand"), TEXT("HourHand")};
	for (int32 i = 0; i < 3; ++i)
	{
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(Hero);
		C->SetMobility(EComponentMobility::Movable);
		C->SetupAttachment(DialRoot);
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		C->SetCastShadow(false);
		C->SetStaticMesh(SwAssets::Mesh(Art[i])); // no stand-in: without the art the dial is drawn with motes only
		if (i == 2) { C->SetRelativeScale3D(FVector(1.2, 1.2, 0.65)); }
		C->RegisterComponent();
		Dial.Add(C);
	}
	DialRoot->SetVisibility(false, true);
}

float USwHourwheelComponent::Charge() const { return Buffer.Span(Clock); }

void USwHourwheelComponent::ToggleMode()
{
	Mode = Mode == ESwTimeMode::Stillness ? ESwTimeMode::Unwind : ESwTimeMode::Stillness;
	DialShow = FMath::Max(DialShow, 0.8f);
	ASwFX::Sound2D(this, TEXT("Parry"), 0.25f);
	if (ASwGameMode* GM = ASwGameMode::Get(this))
	{
		GM->Hint(Mode == ESwTimeMode::Stillness ? TEXT("Hourwheel: Stillness Dome") : TEXT("Hourwheel: Unwind"));
	}
}

bool USwHourwheelComponent::Cast()
{
	if (!Hero || !Hero->IsAlive() || IsRewinding() || Hero->IsDriven()) { return false; }
	if (Mode == ESwTimeMode::Unwind && Charge() < 0.5f) { return false; }
	if (!Hero->Spells->Pay(sw::ESpell::Hourwheel)) { return false; }
	Hero->Sorcery->Interrupt();
	Hero->Figure->Play(sw::EAct::Time);
	if (Mode == ESwTimeMode::Stillness)
	{
		FVector At = Hero->GetActorLocation() + Hero->AimRotation().Vector().GetSafeNormal2D() * 350.f;
		if (const ASwEnemy* E = Hero->FindTarget(1500.f, 30.f)) { At = E->Centre(); }
		At.Z -= 80.f;
		DialShow = ASwStillnessDome::Lifetime;
		return GetWorld()->SpawnActor<ASwStillnessDome>(At, FRotator::ZeroRotator) != nullptr;
	}
	Playback.Begin(Clock, Charge());
	Hero->SetDriven(true);
	DialShow = 1.6f;
	ASwFX::Play(this, TEXT("Unwind"), Hero->GetActorLocation(), FRotator::ZeroRotator, SpellColor(sw::ESpell::Hourwheel));
	ASwFX::Sound2D(this, TEXT("TimeRewind"));
	return true;
}

void USwHourwheelComponent::TickComponent(float Dt, ELevelTick Type, FActorComponentTickFunction* Fn)
{
	Super::TickComponent(Dt, Type, Fn);
	if (!Hero) { return; }
	TickDial(Dt);
	const FLinearColor C = SpellColor(sw::ESpell::Hourwheel);
	if (Playback.bActive)
	{
		const double Ago = Playback.Advance(Dt);
		sw::FRewindSample S;
		if (Buffer.SampleAgo(Playback.StartNow, Ago, S))
		{
			const FVector Before = Hero->GetActorLocation();
			Hero->SetActorLocationAndRotation(ToUE(S.Pos), FRotator(0, S.Yaw, 0), false, nullptr, ETeleportType::TeleportPhysics);
			ASwFX::Line(this, Before, ToUE(S.Pos), C, 4, 0.7f, 9.f, 22.f);
			ASwFX::Line(this, Hero->Figure->Hand(true), Hero->Figure->Hand(false), C, 3, 0.4f, 6.f, 4.f);
			if (!Playback.bActive) { Hero->Health->Set(FMath::Max(float(S.Health), Hero->Health->Health)); }
		}
		if (!Playback.bActive)
		{
			Hero->SetDriven(false);
			Buffer.Clear();
			ASwFX::Ring(this, Hero->GetActorLocation(), C, 40.f, 40, 520.f, 0.5f, 8.f);
			ASwFX::Flash(this, Hero->GetActorLocation(), C, 9000.f, 700.f);
		}
		return;
	}
	Clock += Dt;
	if (Hero->IsAlive()) { Buffer.Record({Clock, ToCore(Hero->GetActorLocation()), Hero->GetActorRotation().Yaw, Hero->Health->Health}); }
}

void USwHourwheelComponent::TickDial(float Dt)
{
	DialShow = FMath::Max(0.f, DialShow - Dt);
	const float Want = DialShow > 0.f ? 1.f : 0.f;
	const float Scale = FMath::FInterpTo(float(DialRoot->GetRelativeScale3D().X), Want, Dt, 12.f);
	DialRoot->SetRelativeScale3D(FVector(FMath::Max(Scale, 0.01f)));
	DialRoot->SetVisibility(Scale > 0.03f, true);
	if (Scale <= 0.03f) { return; }
	DialAngle += Dt * (Playback.bActive ? -900.f : Mode == ESwTimeMode::Stillness ? 72.f : -120.f);
	Dial[0]->SetRelativeRotation(FRotator(0, 0, DialAngle * 0.25f));
	Dial[1]->SetRelativeRotation(FRotator(0, 0, DialAngle));
	Dial[2]->SetRelativeRotation(FRotator(0, 0, DialAngle / 12.f));
	if (!Dial[0]->GetStaticMesh())
	{
		ASwFX::Ring(this, DialRoot->GetComponentLocation(), SpellColor(sw::ESpell::Hourwheel), 55.f, 12, 0.f, 0.05f, 6.f, Hero->GetActorForwardVector());
	}
}
