#pragma once
#include "SwCommon.h"
#include "Core/ComboMachine.h"
#include "Core/SanctumLayout.h"
#include "GameFramework/Character.h"
#include "SwCharacter.generated.h"

class ASwEnemy;
class UCameraComponent;
class UInputAction;
class UInputMappingContext;
class USpellProgressionComponent;
class USpringArmComponent;
class USwFigureComponent;
class USwHealthComponent;
class USwHourwheelComponent;
class USwSorceryComponent;
struct FInputActionValue;

enum class ESwHit : uint8 { Hit, Blocked, Parried, Missed };

/** Maren Quill, starwright. Movement, camera and input live here; the powers live in three components. */
UCLASS()
class STARWRIGHT_API ASwCharacter : public ACharacter
{
	GENERATED_BODY()
public:
	ASwCharacter();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;
	virtual void SetupPlayerInputComponent(UInputComponent* In) override;
	virtual void PawnClientRestart() override;
	virtual void Landed(const FHitResult& Hit) override;

	static ASwCharacter* Get(const UObject* Ctx);
	static ASwCharacter* GetLiving(const UObject* Ctx);

	/** Every enemy attack comes through here, so wards, parries and dash immunity apply to all of them alike. */
	ESwHit ReceiveHit(float Damage, const FVector& From, ASwEnemy* Melee);
	void Revive(const FVector& At, float Yaw);
	void AddShake(float Amount) { Shake = FMath::Min(1.5f, Shake + Amount); }
	/** Freezes the whole world for a few real-time hundredths of a second. */
	void HitStop(float RealSeconds);

	bool IsAlive() const;
	bool IsDashing() const { return DashLeft > 0.f; }
	FVector Feet() const { return GetActorLocation() - FVector(0, 0, GetSimpleCollisionHalfHeight()); }
	FRotator AimRotation() const { return GetControlRotation(); }
	/** Where the crosshair meets the world. Returns false when it meets nothing in range. */
	bool Aim(float Range, FHitResult& Out) const;
	/** Solid ground under the crosshair, looking just past a ledge if the ray struck the side of an island. */
	bool AimGround(float Range, FVector& Out) const;
	/** Living enemy nearest the crosshair. */
	ASwEnemy* FindTarget(float Range, float ConeDeg) const;
	void FaceYaw(float Yaw) { SetActorRotation(FRotator(0, Yaw, 0)); }

	bool TryDash();
	/** Suspends normal movement while a power drives the character (rewind, grapple). */
	void SetDriven(bool bOn);
	bool IsDriven() const { return bDriven; }
	/** Gravity, speeds and flight settings back to normal. */
	void RestoreMovement();
	void Interact();

	UPROPERTY(VisibleAnywhere, Category = "Starwright") TObjectPtr<USpringArmComponent> Arm;
	UPROPERTY(VisibleAnywhere, Category = "Starwright") TObjectPtr<UCameraComponent> Camera;
	UPROPERTY(VisibleAnywhere, Category = "Starwright") TObjectPtr<USwFigureComponent> Figure;
	UPROPERTY(VisibleAnywhere, Category = "Starwright") TObjectPtr<USwHealthComponent> Health;
	UPROPERTY(VisibleAnywhere, Category = "Starwright") TObjectPtr<USwSorceryComponent> Sorcery;
	UPROPERTY(VisibleAnywhere, Category = "Starwright") TObjectPtr<USwHourwheelComponent> Hourwheel;
	UPROPERTY(VisibleAnywhere, Category = "Starwright") TObjectPtr<USpellProgressionComponent> Spells;

	float HurtFlash = 0.f;

private:
	void OnMove(const FInputActionValue& V);
	void OnLook(const FInputActionValue& V);
	void OnJumpPressed();
	void OnTimePressed();
	void OnWardsReleased();
	void OnPower(FName Name);
	void MakeInput();

	UPROPERTY() TObjectPtr<UInputMappingContext> Keys;
	UPROPERTY() TMap<FName, TObjectPtr<UInputAction>> Actions;

	sw::FDoubleTap SpaceTap;
	float DashLeft = 0.f, HoverLeft = 0.f, DashCool = 0.f, Shake = 0.f, SinceHurt = 100.f, DownFor = 0.f;
	double HitStopUntil = 0.0;
	bool bAirDashUsed = false, bDriven = false;
	FVector DashDir = FVector::ForwardVector;
	FVector GatePrev = FVector::ZeroVector;
	float GateCool = 0.f;
};
