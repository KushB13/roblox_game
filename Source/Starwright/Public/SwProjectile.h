#pragma once
#include "SwCommon.h"
#include "GameFramework/Actor.h"
#include "SwProjectile.generated.h"

class UStaticMeshComponent;

/** Shadow orbs and celestial spears. Moves by swept steps, passes through Eclipse Gates and can be parried. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwProjectile : public AActor
{
	GENERATED_BODY()
public:
	ASwProjectile();
	static ASwProjectile* Fire(const UObject* Ctx, AActor* Shooter, const FVector& From, const FVector& Velocity, float Damage, bool bFromHero, float SplashRadius = 0.f);
	virtual void Tick(float Dt) override;
	/** Turns the shot on whoever fired it. */
	void Deflect(const FVector& FallbackDir);

	bool bHeroOwned = false;
	bool bDeflected = false;
	FVector Velocity = FVector::ZeroVector;
private:
	void Dress();
	void Explode(const FVector& At);
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Body;
	TWeakObjectPtr<AActor> Shooter;
	float Damage = 10.f, Splash = 0.f, Age = 0.f;
};
