#pragma once
#include "SwCommon.h"
#include "Core/GateMath.h"
#include "Core/SanctumLayout.h"
#include "GameFramework/Actor.h"
#include "SwWorldActors.generated.h"

class ASwCharacter;
class ASwEnemy;
class UBoxComponent;
class UMaterialInstanceDynamic;
class UPointLightComponent;
class USphereComponent;
class USwBladeTrail;
class USwFigureComponent;
class UStaticMeshComponent;

/** One half of an Eclipse Gate pair. Heroes and projectiles entering the front leave from the partner's front. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwGate : public AActor
{
	GENERATED_BODY()
public:
	ASwGate();
	static constexpr float Lifetime = 14.f;
	/** Replaces any earlier pair. A faces the caster; walking in continues in the direction you were heading. */
	static void OpenPair(const UObject* Ctx, const FVector& AtA, float YawA, const FVector& AtB, float YawB);
	static ASwGate* FindCrossed(const UObject* Ctx, const FVector& From, const FVector& To);
	static TArray<ASwGate*> All(const UObject* Ctx);
	virtual void Tick(float Dt) override;
	virtual void BeginPlay() override;

	sw::FGateFrame Frame() const;
	FVector MapPoint(const FVector& P) const;
	FVector MapDir(const FVector& D) const;
	float YawChange() const;
	bool IsLinked() const { return Partner.IsValid(); }
private:
	void Close();
	TWeakObjectPtr<ASwGate> Partner;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Body;
	UPROPERTY() TObjectPtr<UPointLightComponent> Light;
	float Age = 0.f;
};

/** Hourwheel, first mode: everything hostile inside runs at a twentieth of normal speed. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwStillnessDome : public AActor
{
	GENERATED_BODY()
public:
	ASwStillnessDome();
	static constexpr float Radius = 700.f, Lifetime = 5.f, SlowTo = 0.05f;
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
private:
	void Release(AActor* A);
	TSet<TWeakObjectPtr<AActor>> Held;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Shell;
	float Age = 0.f;
	bool bReported = false;
};

UCLASS(NotPlaceable)
class STARWRIGHT_API ASwGravityWell : public AActor
{
	GENERATED_BODY()
public:
	ASwGravityWell();
	static constexpr float Radius = 950.f, PullTime = 2.6f, BurstRadius = 460.f, Damage = 85.f;
	virtual void Tick(float Dt) override;
	virtual void BeginPlay() override;
private:
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Core;
	float Age = 0.f;
};

/** Mirror shards closing on one enemy, which then burst. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwPrism : public AActor
{
	GENERATED_BODY()
public:
	ASwPrism();
	static constexpr float HoldTime = 1.15f, Damage = 75.f, Splash = 25.f, SplashRadius = 280.f;
	void Encase(ASwEnemy* E);
	virtual void Tick(float Dt) override;
private:
	TWeakObjectPtr<ASwEnemy> Target;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Shards;
	float Age = 0.f;
};

/** Six small gates open over a spot and each sends one spear down. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwSpearBarrage : public AActor
{
	GENERATED_BODY()
public:
	ASwSpearBarrage();
	static constexpr int32 Count = 6;
	static constexpr float Height = 1050.f, Spread = 230.f, Damage = 36.f, Splash = 190.f;
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;
	TWeakObjectPtr<ASwEnemy> Track;
private:
	FVector Mouth(int32 i) const;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> Mouths;
	float Age = 0.f;
	int32 Fired = 0;
};

UCLASS(NotPlaceable)
class STARWRIGHT_API ASwSkyStep : public AActor
{
	GENERATED_BODY()
public:
	ASwSkyStep();
	/** Conjures the whole flight in front of someone standing at Feet. */
	static void Raise(const UObject* Ctx, const FVector& Feet, float Yaw);
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;
	float Delay = 0.f;
private:
	UPROPERTY() TObjectPtr<UBoxComponent> Slab;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Body;
	float Age = 0.f;
	bool bAnnounced = false;
};

/** A Parallax Echo: repeats the hero's swings from its own side of the target. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwEcho : public AActor
{
	GENERATED_BODY()
public:
	ASwEcho();
	static constexpr float Lifetime = 6.f, DamageScale = 0.45f;
	void Start(ASwEnemy* InTarget, float InAngle);
	void Mimic(int32 Step);
	static void MimicAll(const UObject* Ctx, int32 Step);
	virtual void Tick(float Dt) override;
private:
	UPROPERTY() TObjectPtr<USwFigureComponent> Figure;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Blade;
	UPROPERTY() TObjectPtr<USwBladeTrail> Trail;
	TWeakObjectPtr<ASwEnemy> Target;
	float Age = 0.f, Angle = 0.f, SwingTime = -1.f, SinceSwing = 0.f;
	int32 Swing = 0;
	bool bHit = false;
};

/** An Ancient Spell Tome on its pedestal. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwTome : public AActor
{
	GENERATED_BODY()
public:
	ASwTome();
	void Setup(sw::ESpell InSpell);
	virtual void Tick(float Dt) override;
	void Claim();
	bool IsClaimed() const { return bClaimed; }
	sw::ESpell Spell() const { return Kind; }
	static ASwTome* InReach(const UObject* Ctx, const FVector& At);
private:
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Pedestal;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Book;
	UPROPERTY() TObjectPtr<UPointLightComponent> Light;
	sw::ESpell Kind = sw::ESpell::GravityWell;
	float Age = 0.f;
	bool bClaimed = false;
};

/** Point the Comet Lash can grapple to. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwAnchor : public AActor
{
	GENERATED_BODY()
public:
	ASwAnchor();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;
private:
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Body;
};

/** Loose pottery: a physics prop for the Gravity Well to throw around. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwUrn : public AActor
{
	GENERATED_BODY()
public:
	ASwUrn();
	virtual void BeginPlay() override;
	UPROPERTY() TObjectPtr<USphereComponent> Ball;
private:
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Body;
};

/** Archivist Tobren Hale, who keeps the Sanctum and explains things. */
UCLASS(NotPlaceable)
class STARWRIGHT_API ASwArchivist : public AActor
{
	GENERATED_BODY()
public:
	ASwArchivist();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;
private:
	UPROPERTY() TObjectPtr<USwFigureComponent> Figure;
	bool bGreeted = false;
};

/** Builds all static scenery and lighting from Core/SanctumLayout.h. */
UCLASS()
class STARWRIGHT_API ASwSanctum : public AActor
{
	GENERATED_BODY()
public:
	ASwSanctum();
	/** Runs by itself at Play; press it in the Details panel to preview the level in the editor. */
	UFUNCTION(CallInEditor, Category = "Starwright") void BuildSanctum();
	UFUNCTION(CallInEditor, Category = "Starwright") void ClearSanctum();
	const sw::FLayout& Layout() const { return Data; }
	/** Which isle a point stands on, or -1. */
	int32 IsleAt(const FVector& P) const;
private:
	UStaticMeshComponent* Place(UStaticMesh* Mesh, const FVector& At, const FRotator& Rot, const FVector& Scale, bool bCollide, bool bVisible);
	template <typename T> T* Make();
	void BuildSky();
	sw::FLayout Data;
	UPROPERTY() TArray<TObjectPtr<USceneComponent>> Built;
};
