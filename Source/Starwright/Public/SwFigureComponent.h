#pragma once
#include "SwCommon.h"
#include "Core/PoseLibrary.h"
#include "Components/SceneComponent.h"
#include "SwFigureComponent.generated.h"

class UStaticMeshComponent;
class UMaterialInterface;

/** A jointed character: twelve scene components posed every frame from Core/PoseLibrary.h, each carrying one mesh. */
UCLASS()
class STARWRIGHT_API USwFigureComponent : public USceneComponent
{
	GENERATED_BODY()
public:
	USwFigureComponent();
	/** Kind picks the mesh set: Hero, Sage, Acolyte or Archon. Override recolours every part, for echoes. */
	void Build(const FString& Kind, UMaterialInterface* Override = nullptr);
	virtual void TickComponent(float Dt, ELevelTick Type, FActorComponentTickFunction* Fn) override;

	void Play(sw::EAct InAct) { Act = InAct; ActTime = 0.f; }
	void Stop(sw::EAct Only) { if (Act == Only) { Act = sw::EAct::None; } }
	sw::EAct Current() const { return Act; }
	void SetMotion(sw::EMove InMove, float InSpeed01) { Move = InMove; Speed01 = InSpeed01; }

	USceneComponent* Joint(sw::EJoint J) const { return Joints.IsValidIndex(J) ? Joints[J].Get() : nullptr; }
	/** Centre of the palm; the glowing "hand socket" that spells leave from. */
	FVector Hand(bool bRight) const;
	void SetGhost(bool bGhost);

private:
	UPROPERTY() TArray<TObjectPtr<USceneComponent>> Joints;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Parts;
	sw::EMove Move = sw::EMove::Ground;
	sw::EAct Act = sw::EAct::None;
	float ActTime = 0, Time = 0, Phase = 0, Speed01 = 0, ShownSpeed = 0;
	sw::FPose Shown;
	bool bHasPose = false;
};
