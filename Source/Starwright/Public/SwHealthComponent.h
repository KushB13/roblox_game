#pragma once
#include "SwCommon.h"
#include "Components/ActorComponent.h"
#include "SwHealthComponent.generated.h"

UCLASS(ClassGroup = (Starwright), meta = (BlueprintSpawnableComponent))
class STARWRIGHT_API USwHealthComponent : public UActorComponent
{
	GENERATED_BODY()
public:
	void Init(float InMax) { MaxHealth = Health = InMax; }
	/** Returns the damage actually taken. Health never drops below Floor, which the boss uses between phases. */
	float Take(float Amount)
	{
		if (Health <= 0.f || Amount <= 0.f) { return 0.f; }
		const float Before = Health;
		Health = FMath::Max(FMath::Min(Floor, Before), Before - Amount);
		return Before - Health;
	}
	void Set(float Value) { Health = FMath::Clamp(Value, 0.f, MaxHealth); }
	void Heal(float Amount) { if (Health > 0.f) { Set(Health + Amount); } }
	UFUNCTION(BlueprintPure, Category = "Starwright") float Fraction() const { return MaxHealth > 0.f ? Health / MaxHealth : 0.f; }
	UFUNCTION(BlueprintPure, Category = "Starwright") bool IsAlive() const { return Health > 0.f; }

	UPROPERTY(BlueprintReadOnly, Category = "Starwright") float MaxHealth = 100.f;
	UPROPERTY(BlueprintReadOnly, Category = "Starwright") float Health = 100.f;
	float Floor = 0.f;
};
