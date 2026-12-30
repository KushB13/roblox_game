#pragma once
#include "SwCommon.h"
#include "Core/BattleDirector.h"
#include "GameFramework/Character.h"
#include "SwEnemy.generated.h"

class ASwCharacter;
class USwFigureComponent;
class USwHealthComponent;
class UStaticMeshComponent;

/** Anything the player can fight. All timing uses Tick's delta, so CustomTimeDilation slows every behaviour. */
UCLASS(Abstract)
class STARWRIGHT_API ASwEnemy : public ACharacter
{
	GENERATED_BODY()
public:
	ASwEnemy();
	virtual void Tick(float Dt) override;

	/** Source says what dealt the blow (Blade, Echo, Lash, Well, Prism, Spear, Deflect) for quest credit. */
	virtual void Hurt(float Damage, const FVector& Knock, FName Source);
	virtual void Bind(float Seconds);
	void PullToward(const FVector& Point, float Speed, float Dt);
	bool IsAlive() const;
	bool IsBound() const { return BoundLeft > 0.f; }
	/** 1 is a normal foe; smaller numbers resist knockback, pulls and yanks. */
	virtual float Give() const { return 1.f; }
	virtual bool CountsForWaves() const { return true; }
	FVector Centre() const { return GetActorLocation(); }

	static TArray<ASwEnemy*> All(const UObject* Ctx);
	static TArray<ASwEnemy*> Near(const UObject* Ctx, const FVector& At, float Radius);

	UPROPERTY(VisibleAnywhere, Category = "Starwright") TObjectPtr<USwHealthComponent> Health;
	UPROPERTY(VisibleAnywhere, Category = "Starwright") TObjectPtr<USwFigureComponent> Figure;

protected:
	virtual void Think(float Dt, ASwCharacter* Hero) {}
	virtual void Die(FName Source);
	void Face(const FVector& Point, float Dt, float DegPerSec);
	/** Walks toward a point while keeping out of other enemies' way. */
	void Approach(const FVector& Point, float Scale);

	float BoundLeft = 0.f, DeadFor = 0.f, HurtGlow = 0.f;
};

/** Harmless courtyard target. Shrugs damage off so the player can practise. */
UCLASS()
class STARWRIGHT_API ASwWisp : public ASwEnemy
{
	GENERATED_BODY()
public:
	ASwWisp();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;
	virtual void Hurt(float Damage, const FVector& Knock, FName Source) override;
	virtual float Give() const override { return 0.f; }
	virtual bool CountsForWaves() const override { return false; }
	int32 HitsTaken = 0;
private:
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Body;
	float Spin = 0.f;
};

UCLASS()
class STARWRIGHT_API ASwAcolyte : public ASwEnemy
{
	GENERATED_BODY()
public:
	ASwAcolyte();
	virtual void BeginPlay() override;
	bool bCaster = false;
protected:
	virtual void Think(float Dt, ASwCharacter* Hero) override;
private:
	float Cool = 1.f, ActTime = -1.f, Strafe = 1.f;
	bool bStruck = false;
};

UCLASS()
class STARWRIGHT_API ASwArchon : public ASwEnemy
{
	GENERATED_BODY()
public:
	ASwArchon();
	virtual void BeginPlay() override;
	virtual void Hurt(float Damage, const FVector& Knock, FName Source) override;
	virtual void Bind(float Seconds) override;
	virtual float Give() const override { return 0.12f; }
	virtual bool CountsForWaves() const override { return false; }
	int32 Phase() const { return Brain.Phase(); }
protected:
	virtual void Think(float Dt, ASwCharacter* Hero) override;
	virtual void Die(FName Source) override;
private:
	void Begin(sw::EBossAttack A, ASwCharacter* Hero);
	void Run(float Dt, ASwCharacter* Hero);
	sw::FBossBrain Brain;
	sw::EBossAttack Attack = sw::EBossAttack::None;
	float T = 0.f, BeamTick = 0.f;
	int32 Fired = 0;
	FVector Mark = FVector::ZeroVector;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Beam;
};
