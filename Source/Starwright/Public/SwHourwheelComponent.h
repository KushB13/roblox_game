#pragma once
#include "SwCommon.h"
#include "Core/RewindBuffer.h"
#include "Components/ActorComponent.h"
#include "SwHourwheelComponent.generated.h"

class ASwCharacter;
class UStaticMeshComponent;

UENUM(BlueprintType)
enum class ESwTimeMode : uint8 { Stillness, Unwind };

/** Time magic: a dome that slows foes, or a rewind of the hero's own last four seconds. */
UCLASS()
class STARWRIGHT_API USwHourwheelComponent : public UActorComponent
{
	GENERATED_BODY()
public:
	USwHourwheelComponent();
	virtual void BeginPlay() override;
	virtual void TickComponent(float Dt, ELevelTick Type, FActorComponentTickFunction* Fn) override;

	bool Cast();
	void ToggleMode();
	bool IsRewinding() const { return Playback.bActive; }
	/** Seconds of history ready to unwind, 0 to 4. */
	float Charge() const;
	void Forget() { Buffer.Clear(); }

	UPROPERTY(BlueprintReadOnly, Category = "Starwright") ESwTimeMode Mode = ESwTimeMode::Stillness;
private:
	void TickDial(float Dt);
	sw::TRewindBuffer<128> Buffer; // four seconds
	sw::FRewindPlayback Playback;
	double Clock = 0.0; // own clock, so hit-stop and rewinds leave no gaps in the history
	float DialShow = 0.f, DialAngle = 0.f;
	UPROPERTY() TObjectPtr<ASwCharacter> Hero;
	UPROPERTY() TObjectPtr<USceneComponent> DialRoot;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Dial;
};
