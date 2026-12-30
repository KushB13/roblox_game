#include "SpellProgressionComponent.h"
#include "SwCharacter.h"
#include "SwEnemy.h"
#include "SwFigureComponent.h"
#include "SwFX.h"
#include "SwGameMode.h"
#include "SwWorldActors.h"
#include "Engine/World.h"
#include "GameFramework/CharacterMovementComponent.h"

void USpellProgressionComponent::BeginPlay()
{
	Super::BeginPlay();
	Hero = Cast<ASwCharacter>(GetOwner());
}

double USpellProgressionComponent::Now() const { return GetWorld() ? GetWorld()->GetTimeSeconds() : 0.0; }

bool USpellProgressionComponent::Unlock(sw::ESpell S)
{
	if (!Book.Unlock(S)) { return false; }
	const sw::FSpellInfo& I = sw::SpellInfo(S);
	OnSpellUnlocked.Broadcast(FName(*SwStr(I.Name)));
	if (ASwGameMode* GM = ASwGameMode::Get(this))
	{
		GM->Banner(SwStr(I.Name), FString::Printf(TEXT("New spell learned  -  press %s  -  %s"), *SwStr(I.Key), *SwStr(I.Blurb)), SpellColor(S), 5.f);
		GM->Notify(S == sw::ESpell::SkySteps ? sw::EQuestEvent::SkyStepsLearned : sw::EQuestEvent::TomeClaimed);
	}
	return true;
}

void USpellProgressionComponent::UnlockAllSpells()
{
	for (int32 i = 0; i < sw::NumSpells; ++i) { Unlock(sw::ESpell(i)); }
}

bool USpellProgressionComponent::Pay(sw::ESpell S)
{
	if (Book.TryCast(S, Now())) { return true; }
	if (!Book.IsUnlocked(S))
	{
		if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Hint(FString::Printf(TEXT("%s is still sealed in its tome"), *SwStr(sw::SpellInfo(S).Name))); }
	}
	return false;
}

bool USpellProgressionComponent::CastTomeSpell(sw::ESpell S)
{
	if (!Hero || !Hero->IsAlive() || Hero->IsDriven() || !Pay(S)) { return false; }
	bool bDone = false;
	switch (S)
	{
	case sw::ESpell::GravityWell: bDone = GravityWell(); break;
	case sw::ESpell::PrismShatter: bDone = PrismShatter(); break;
	case sw::ESpell::SpearBarrage: bDone = SpearBarrage(); break;
	case sw::ESpell::SkySteps: bDone = SkySteps(); break;
	default: break;
	}
	if (!bDone) { Refund(S); }
	return bDone;
}

bool USpellProgressionComponent::GravityWell()
{
	FVector At;
	if (const ASwEnemy* E = Hero->FindTarget(1800.f, 22.f)) { At = E->Centre() + FVector(0, 0, 30); }
	else if (Hero->AimGround(1800.f, At)) { At.Z += 130.f; }
	else { At = Hero->GetActorLocation() + Hero->AimRotation().Vector() * 900.f; }
	Hero->Figure->Play(sw::EAct::Cast);
	Hero->FaceYaw((At - Hero->GetActorLocation()).Rotation().Yaw);
	ASwFX::Line(this, Hero->Figure->Hand(true), At, SpellColor(sw::ESpell::GravityWell), 40, 0.4f, 7.f, 6.f);
	return GetWorld()->SpawnActor<ASwGravityWell>(At, FRotator::ZeroRotator) != nullptr;
}

bool USpellProgressionComponent::PrismShatter()
{
	const TArray<ASwEnemy*> Near = ASwEnemy::Near(this, Hero->GetActorLocation(), 950.f);
	if (Near.Num() == 0)
	{
		if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Hint(TEXT("No foes close enough to encase")); }
		return false;
	}
	Hero->Figure->Play(sw::EAct::CastUp);
	ASwFX::Ring(this, Hero->GetActorLocation(), SpellColor(sw::ESpell::PrismShatter), 60.f, 50, 1500.f, 0.45f, 8.f);
	for (ASwEnemy* E : Near)
	{
		if (ASwPrism* P = GetWorld()->SpawnActor<ASwPrism>(E->Centre(), FRotator::ZeroRotator)) { P->Encase(E); }
	}
	return true;
}

bool USpellProgressionComponent::SpearBarrage()
{
	ASwEnemy* E = Hero->FindTarget(2600.f, 24.f);
	FVector At;
	if (E) { At = E->Centre() - FVector(0, 0, E->GetSimpleCollisionHalfHeight()); }
	else if (!Hero->AimGround(2600.f, At))
	{
		if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Hint(TEXT("Aim at a foe or at solid ground")); }
		return false;
	}
	Hero->Figure->Play(sw::EAct::CastUp);
	Hero->FaceYaw((At - Hero->GetActorLocation()).Rotation().Yaw);
	ASwSpearBarrage* B = GetWorld()->SpawnActor<ASwSpearBarrage>(At, FRotator::ZeroRotator);
	if (B) { B->Track = E; }
	return B != nullptr;
}

bool USpellProgressionComponent::SkySteps()
{
	Hero->Figure->Play(sw::EAct::Cast);
	const float Yaw = Hero->AimRotation().Yaw;
	Hero->FaceYaw(Yaw);
	ASwSkyStep::Raise(this, Hero->Feet(), Yaw);
	return true;
}
