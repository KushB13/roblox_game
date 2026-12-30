#include "SwProjectile.h"
#include "SwAssets.h"
#include "SwCharacter.h"
#include "SwEnemy.h"
#include "SwFX.h"
#include "SwWorldActors.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"
#include "Materials/MaterialInstanceDynamic.h"

ASwProjectile::ASwProjectile()
{
	PrimaryActorTick.bCanEverTick = true;
	Body = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Body"));
	RootComponent = Body;
	Body->SetMobility(EComponentMobility::Movable);
	Body->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Body->SetCastShadow(false);
}

ASwProjectile* ASwProjectile::Fire(const UObject* Ctx, AActor* InShooter, const FVector& From, const FVector& InVelocity, float InDamage, bool bFromHero, float SplashRadius)
{
	UWorld* W = Ctx->GetWorld();
	ASwProjectile* P = W ? W->SpawnActor<ASwProjectile>(From, InVelocity.Rotation()) : nullptr;
	if (!P) { return nullptr; }
	P->Shooter = InShooter;
	P->Velocity = InVelocity;
	P->Damage = InDamage;
	P->bHeroOwned = bFromHero;
	P->Splash = SplashRadius;
	P->Dress();
	return P;
}

void ASwProjectile::Dress()
{
	const bool bSpear = bHeroOwned && !bDeflected;
	UStaticMesh* Spear = bSpear ? SwAssets::Mesh(TEXT("Spear")) : nullptr;
	Body->SetStaticMesh(Spear ? Spear : SwAssets::Sphere());
	if (!Spear)
	{
		Body->SetWorldScale3D(bSpear ? FVector(1.6, 0.08, 0.08) : FVector(0.34));
		Body->SetMaterial(0, SwAssets::Glow(this, bDeflected ? SpellColor(sw::ESpell::Wards) : bSpear ? SwColor::Gold : SwColor::Shadow, 10.f));
	}
}

void ASwProjectile::Deflect(const FVector& FallbackDir)
{
	bHeroOwned = bDeflected = true;
	Damage *= 2.f;
	Age = 0.f;
	const float Speed = Velocity.Size() * 1.7f;
	const FVector To = Shooter.IsValid() ? Shooter->GetActorLocation() - GetActorLocation() : FallbackDir;
	Velocity = To.GetSafeNormal() * Speed;
	Dress();
}

void ASwProjectile::Tick(float Dt)
{
	Super::Tick(Dt);
	Age += Dt;
	if (Age > 6.f) { Destroy(); return; }
	const FVector From = GetActorLocation();
	FVector To = From + Velocity * Dt;

	if (ASwGate* Gate = ASwGate::FindCrossed(this, From, To))
	{
		To = Gate->MapPoint(To);
		Velocity = Gate->MapDir(Velocity);
		SetActorLocationAndRotation(To, Velocity.Rotation());
		ASwFX::Ring(this, To, SpellColor(sw::ESpell::Gates), 30.f, 16, 160.f, 0.4f, 5.f, Velocity.GetSafeNormal());
		return;
	}

	FCollisionQueryParams Q(SCENE_QUERY_STAT(SwProjectile), false, this);
	if (Shooter.IsValid() && !bDeflected) { Q.AddIgnoredActor(Shooter.Get()); }
	for (ASwEnemy* E : ASwEnemy::All(this)) { if (!bHeroOwned) { Q.AddIgnoredActor(E); } }
	ASwCharacter* Hero = ASwCharacter::Get(this);
	if (Hero && bHeroOwned) { Q.AddIgnoredActor(Hero); }
	FCollisionObjectQueryParams Objects;
	Objects.AddObjectTypesToQuery(ECC_WorldStatic);
	Objects.AddObjectTypesToQuery(ECC_WorldDynamic);
	Objects.AddObjectTypesToQuery(ECC_Pawn);

	FHitResult Hit;
	if (GetWorld()->SweepSingleByObjectType(Hit, From, To, FQuat::Identity, Objects, FCollisionShape::MakeSphere(bHeroOwned ? 24.f : 17.f), Q))
	{
		const FVector At = Hit.ImpactPoint.IsNearlyZero() ? From : FVector(Hit.ImpactPoint);
		if (Hero && Hit.GetActor() == Hero)
		{
			if (Hero->ReceiveHit(Damage, From, nullptr) == ESwHit::Parried)
			{
				Deflect(Hero->GetActorForwardVector());
				return;
			}
		}
		else if (ASwEnemy* E = Cast<ASwEnemy>(Hit.GetActor()))
		{
			if (Splash <= 0.f) { E->Hurt(Damage, Velocity.GetSafeNormal() * 300.f, bDeflected ? TEXT("Deflect") : TEXT("Spear")); }
		}
		Explode(At);
		return;
	}
	SetActorLocationAndRotation(To, Velocity.Rotation());
	ASwFX::Line(this, From, To, bDeflected ? SpellColor(sw::ESpell::Wards) : bHeroOwned ? SwColor::Gold : SwColor::Shadow, 2, 0.3f, bHeroOwned ? 6.f : 8.f, 5.f);
}

void ASwProjectile::Explode(const FVector& At)
{
	const FLinearColor C = bDeflected ? SpellColor(sw::ESpell::Wards) : bHeroOwned ? SwColor::Gold : SwColor::Shadow;
	ASwFX::Play(this, TEXT("Impact"), At, FRotator::ZeroRotator, C);
	ASwFX::Burst(this, At, C, bHeroOwned ? 26 : 16, 480.f, 0.5f, 5.f, 500.f);
	if (Splash > 0.f)
	{
		for (ASwEnemy* E : ASwEnemy::Near(this, At, Splash)) { E->Hurt(Damage, (E->Centre() - At).GetSafeNormal2D() * 260.f, TEXT("Spear")); }
		ASwFX::Ring(this, At + FVector(0, 0, 8), C, 30.f, 26, Splash * 3.f, 0.4f, 6.f);
		ASwFX::Flash(this, At, C, 7000.f, 700.f, 0.3f);
		ASwFX::Sound(this, TEXT("SpearHit"), At, 0.8f);
	}
	Destroy();
}
