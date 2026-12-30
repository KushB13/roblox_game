#pragma once
#include "SwCommon.h"
#include "GameFramework/Actor.h"
#include "SwSelfTest.generated.h"

class ASwAcolyte;
class ASwCharacter;
class ASwGameMode;

/**
 * Plays through every power, tome, quest and boss phase in the running game and logs PASS or FAIL for each.
 * Console: SwSelfTest. Command line: -SwSelfTest, which also quits with the number of failures as exit code.
 */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwSelfTest : public AActor
{
	GENERATED_BODY()
public:
	ASwSelfTest();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;
private:
	struct FStep { FString Name; TFunction<void()> Start; TFunction<bool()> Check; float Timeout; };
	void Step(const TCHAR* Name, float Timeout, TFunction<void()> Start, TFunction<bool()> Check);
	void Script();
	/** Puts the hero somewhere with cooldowns, health and movement reset. */
	void Stand(const FVector& At, float Yaw, float Pitch = -8.f);
	ASwAcolyte* Dummy(const FVector& At);
	void Clear();

	TArray<FStep> Steps;
	int32 Index = -1, Failures = 0;
	float Clock = 0.f, Rest = 1.5f;
	UPROPERTY() TObjectPtr<ASwCharacter> Hero;
	UPROPERTY() TObjectPtr<ASwGameMode> GM;
	UPROPERTY() TArray<TObjectPtr<ASwAcolyte>> Foes;
	FVector Mark = FVector::ZeroVector;
	float Value = 0.f;
	bool bFlag = false;
};
