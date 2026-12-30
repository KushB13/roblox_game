#pragma once
#include "SwCommon.h"
#include "Core/ComboMachine.h"
#include "Components/ActorComponent.h"
#include "SwSorceryComponent.generated.h"

class ASwAnchor;
class ASwCharacter;
class ASwEnemy;
class UStaticMeshComponent;
class USwBladeTrail;

/** Powers Maren starts with: Zenith Blades, Halo Wards, Comet Lash, Eclipse Gates and Parallax Echoes. */
UCLASS()
class STARWRIGHT_API USwSorceryComponent : public UActorComponent
{
	GENERATED_BODY()
public:
	USwSorceryComponent();
	virtual void BeginPlay() override;
	virtual void TickComponent(float Dt, ELevelTick Type, FActorComponentTickFunction* Fn) override;

	void PressBlades();
	void RaiseWards();
	void LowerWards();
	bool CastLash();
	bool CastGates();
	bool CastEchoes();
	void Interrupt();

	const sw::FWardState& Ward() const { return WardState; }
	const sw::FComboMachine& Combo() const { return ComboState; }
	bool IsGrappling() const { return Grapple.IsValid(); }
	void OnWardStruck(bool bParried, const FVector& From);

private:
	void StartSwing(int32 Step);
	void Strike(int32 Step);
	void TickLash(float Dt);
	void TickWards(float Dt);

	UPROPERTY() TObjectPtr<ASwCharacter> Hero;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> BladeL;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> BladeR;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Great;
	UPROPERTY() TArray<TObjectPtr<USwBladeTrail>> Trails;
	UPROPERTY() TArray<TObjectPtr<USceneComponent>> WardHubs;
	sw::FComboMachine ComboState;
	sw::FWardState WardState;
	TWeakObjectPtr<ASwAnchor> Grapple;
	TWeakObjectPtr<ASwEnemy> Leashed;
	float LashTime = -1.f, GrappleTime = 0.f, WardOpen = 0.f, WardSpin = 0.f, BladeShow = 0.f;
};
