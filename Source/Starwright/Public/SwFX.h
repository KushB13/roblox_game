#pragma once
#include "SwCommon.h"
#include "GameFramework/Actor.h"
#include "ProceduralMeshComponent.h"
#include "SwFX.generated.h"

class UInstancedStaticMeshComponent;
class UPointLightComponent;
class USoundAttenuation;

/**
 * All sparks, rings, ropes, flashes and sounds. Motes are simulated here and drawn as instanced meshes,
 * one draw call per colour. If /Game/Starwright/FX/NS_<Name> exists, Play() also fires that Niagara system.
 * Every call is static and safe while the world is shutting down.
 */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwFX : public AActor
{
	GENERATED_BODY()
public:
	ASwFX();
	virtual void Tick(float Dt) override;

	static void Burst(const UObject* Ctx, const FVector& At, const FLinearColor& C, int32 Count, float Speed, float Life = 0.6f, float Size = 5.f, float Gravity = 0.f, const FVector& Dir = FVector::ZeroVector, float ConeDeg = 40.f);
	/** Motes on a circle, moving outward (negative Speed gathers them in). */
	static void Ring(const UObject* Ctx, const FVector& At, const FLinearColor& C, float Radius, int32 Count, float Speed, float Life = 0.6f, float Size = 6.f, const FVector& Normal = FVector::UpVector);
	static void Line(const UObject* Ctx, const FVector& A, const FVector& B, const FLinearColor& C, int32 Count, float Life = 0.35f, float Size = 4.f, float Jitter = 0.f);
	/** One frame's worth of a wavy tether; call it every frame while the tether is out. */
	static void Rope(const UObject* Ctx, const FVector& A, const FVector& B, const FLinearColor& C, float Wave, float Time);
	static void Flash(const UObject* Ctx, const FVector& At, const FLinearColor& C, float Intensity = 9000.f, float Radius = 900.f, float Life = 0.35f);
	static void Sound(const UObject* Ctx, const TCHAR* Name, const FVector& At, float Volume = 1.f, float PitchJitter = 0.06f);
	static void Sound2D(const UObject* Ctx, const TCHAR* Name, float Volume = 1.f);
	/** Fires an authored Niagara system when there is one. Returns false when the built-in effect is all there is. */
	static bool Play(const UObject* Ctx, const TCHAR* Name, const FVector& At, const FRotator& Rot, const FLinearColor& C);

	int32 NumMotes() const { return Motes.Num(); }
	static ASwFX* Get(const UObject* Ctx);

private:
	static constexpr int32 MaxMotes = 3500;
	struct FMote { FVector P, V; float Age, Life, Size, Gravity, Drag; int32 Layer; };
	struct FFlashState { float Age = 1, Life = 0, Peak = 0; };
	void Add(const FVector& P, const FVector& V, int32 Layer, float Life, float Size, float Gravity, float Drag);
	int32 LayerFor(const FLinearColor& C);

	TArray<FMote> Motes;
	TArray<FLinearColor> LayerColors;
	TArray<TArray<FTransform>> Scratch;
	TArray<FFlashState> FlashStates;
	UPROPERTY() TArray<TObjectPtr<UInstancedStaticMeshComponent>> Layers;
	UPROPERTY() TArray<TObjectPtr<UPointLightComponent>> Lights;
	UPROPERTY() TObjectPtr<USoundAttenuation> Falloff;
};

/** Ribbon swept by a blade: keeps the last few edge positions and rebuilds a fading strip from them. */
UCLASS()
class STARWRIGHT_API USwBladeTrail : public UProceduralMeshComponent
{
	GENERATED_BODY()
public:
	USwBladeTrail(const FObjectInitializer& Init);
	void Setup(USceneComponent* InBlade, float InBase, float InTip, const FLinearColor& C);
	void SetEmitting(bool bOn) { bEmitting = bOn; }
	virtual void TickComponent(float Dt, ELevelTick Type, FActorComponentTickFunction* Fn) override;
private:
	static constexpr float Fade = 0.16f;
	struct FEdge { FVector A, B; float Age; };
	TArray<FEdge> Edges;
	UPROPERTY() TObjectPtr<USceneComponent> Blade;
	float Base = 0, Tip = 0;
	bool bEmitting = false;
};
