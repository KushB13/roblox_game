#include "SwCharacter.h"
#include "SpellProgressionComponent.h"
#include "SwEnemy.h"
#include "SwFigureComponent.h"
#include "SwFX.h"
#include "SwGameMode.h"
#include "SwHealthComponent.h"
#include "SwHourwheelComponent.h"
#include "SwSorceryComponent.h"
#include "SwWorldActors.h"
#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "Engine/LocalPlayer.h"
#include "Engine/World.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/SpringArmComponent.h"
#include "InputAction.h"
#include "InputActionValue.h"
#include "InputMappingContext.h"
#include "InputModifiers.h"
#include "Kismet/GameplayStatics.h"

using FTune = sw::FMoveTuning;

ASwCharacter::ASwCharacter()
{
	PrimaryActorTick.bCanEverTick = true;
	GetCapsuleComponent()->InitCapsuleSize(34.f, 92.f);
	bUseControllerRotationYaw = false;

	Arm = CreateDefaultSubobject<USpringArmComponent>(TEXT("Arm"));
	Arm->SetupAttachment(RootComponent);
	Arm->TargetArmLength = 430.f;
	Arm->SocketOffset = FVector(0, 55, 60);
	Arm->bUsePawnControlRotation = true;
	Arm->bEnableCameraLag = true;
	Arm->CameraLagSpeed = 14.f;
	Camera = CreateDefaultSubobject<UCameraComponent>(TEXT("Camera"));
	Camera->SetupAttachment(Arm);
	Camera->SetFieldOfView(82.f);

	Figure = CreateDefaultSubobject<USwFigureComponent>(TEXT("Figure"));
	Figure->SetupAttachment(RootComponent);
	Figure->SetRelativeLocation(FVector(0, 0, -92));
	Health = CreateDefaultSubobject<USwHealthComponent>(TEXT("Health"));
	Sorcery = CreateDefaultSubobject<USwSorceryComponent>(TEXT("Sorcery"));
	Hourwheel = CreateDefaultSubobject<USwHourwheelComponent>(TEXT("Hourwheel"));
	Spells = CreateDefaultSubobject<USpellProgressionComponent>(TEXT("Spells"));

	UCharacterMovementComponent* M = GetCharacterMovement();
	M->bOrientRotationToMovement = true;
	M->RotationRate = FRotator(0, 900, 0);
	M->MaxAcceleration = 4200.f;
	M->BrakingDecelerationWalking = 3000.f;
	M->BrakingDecelerationFlying = 900.f;
	M->GroundFriction = 9.f;
	M->JumpZVelocity = FTune::JumpZ;
	M->MaxStepHeight = FTune::CapsuleStep;
	M->SetWalkableFloorAngle(50.f);
	RestoreMovement();
}

void ASwCharacter::RestoreMovement()
{
	UCharacterMovementComponent* M = GetCharacterMovement();
	M->GravityScale = FTune::Gravity / 980.f;
	M->MaxWalkSpeed = FTune::RunSpeed;
	M->MaxFlySpeed = FTune::HoverSpeed;
	M->AirControl = 0.65f;
}

ASwCharacter* ASwCharacter::Get(const UObject* Ctx) { return Ctx ? Cast<ASwCharacter>(UGameplayStatics::GetPlayerPawn(Ctx, 0)) : nullptr; }
ASwCharacter* ASwCharacter::GetLiving(const UObject* Ctx) { ASwCharacter* H = Get(Ctx); return H && H->IsAlive() ? H : nullptr; }
bool ASwCharacter::IsAlive() const { return Health->IsAlive(); }

void ASwCharacter::BeginPlay()
{
	// The powers attach blades and wards to the figure's joints in their own BeginPlay, which runs inside Super.
	Figure->Build(TEXT("Hero"));
	Health->Init(150.f);
	Super::BeginPlay();
	GatePrev = GetActorLocation();
}

// ------------------------------------------------------------------ input

void ASwCharacter::MakeInput()
{
	if (Keys) { return; }
	Keys = NewObject<UInputMappingContext>(this, TEXT("IMC_Starwright"));
	auto Action = [this](const TCHAR* Name, EInputActionValueType Type)
	{
		UInputAction* A = NewObject<UInputAction>(this, Name);
		A->ValueType = Type;
		Actions.Add(Name, A);
		return A;
	};
	UInputAction* Move = Action(TEXT("Move"), EInputActionValueType::Axis2D);
	auto Bind = [&](const FKey& K, bool bSwizzle, bool bNegate)
	{
		FEnhancedActionKeyMapping& Map = Keys->MapKey(Move, K);
		if (bSwizzle) { Map.Modifiers.Add(NewObject<UInputModifierSwizzleAxis>(Keys)); }
		if (bNegate) { Map.Modifiers.Add(NewObject<UInputModifierNegate>(Keys)); }
	};
	Bind(EKeys::W, true, false);
	Bind(EKeys::S, true, true);
	Bind(EKeys::D, false, false);
	Bind(EKeys::A, false, true);
	Keys->MapKey(Action(TEXT("Look"), EInputActionValueType::Axis2D), EKeys::Mouse2D);

	struct FButton { const TCHAR* Name; FKey Key; };
	const FButton Buttons[] = {
		{TEXT("Jump"), EKeys::SpaceBar}, {TEXT("Blades"), EKeys::LeftMouseButton}, {TEXT("Wards"), EKeys::RightMouseButton},
		{TEXT("Lash"), EKeys::E}, {TEXT("Gates"), EKeys::Q}, {TEXT("Echoes"), EKeys::C}, {TEXT("Time"), EKeys::T}, {TEXT("TimeMode"), EKeys::Tab},
		{TEXT("Well"), EKeys::One}, {TEXT("Prism"), EKeys::Two}, {TEXT("Spears"), EKeys::Three}, {TEXT("Steps"), EKeys::R}, {TEXT("Interact"), EKeys::F}};
	for (const FButton& B : Buttons) { Keys->MapKey(Action(B.Name, EInputActionValueType::Boolean), B.Key); }
}

void ASwCharacter::PawnClientRestart()
{
	Super::PawnClientRestart();
	MakeInput();
	if (const APlayerController* PC = Cast<APlayerController>(GetController()))
	{
		if (UEnhancedInputLocalPlayerSubsystem* S = ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(PC->GetLocalPlayer()))
		{
			S->RemoveMappingContext(Keys);
			S->AddMappingContext(Keys, 0);
		}
	}
}

void ASwCharacter::SetupPlayerInputComponent(UInputComponent* In)
{
	Super::SetupPlayerInputComponent(In);
	MakeInput();
	UEnhancedInputComponent* E = Cast<UEnhancedInputComponent>(In);
	if (!E)
	{
		UE_LOG(LogStarwright, Error, TEXT("Enhanced Input is not the default input component; check Config/DefaultInput.ini"));
		return;
	}
	E->BindAction(Actions[TEXT("Move")].Get(), ETriggerEvent::Triggered, this, &ASwCharacter::OnMove);
	E->BindAction(Actions[TEXT("Look")].Get(), ETriggerEvent::Triggered, this, &ASwCharacter::OnLook);
	E->BindAction(Actions[TEXT("Jump")].Get(), ETriggerEvent::Started, this, &ASwCharacter::OnJumpPressed);
	E->BindAction(Actions[TEXT("Jump")].Get(), ETriggerEvent::Completed, this, &ACharacter::StopJumping);
	E->BindAction(Actions[TEXT("Time")].Get(), ETriggerEvent::Started, this, &ASwCharacter::OnTimePressed);
	E->BindAction(Actions[TEXT("Interact")].Get(), ETriggerEvent::Started, this, &ASwCharacter::Interact);
	E->BindAction(Actions[TEXT("Wards")].Get(), ETriggerEvent::Completed, this, &ASwCharacter::OnWardsReleased);
	for (const TCHAR* Name : {TEXT("Blades"), TEXT("Wards"), TEXT("Lash"), TEXT("Gates"), TEXT("Echoes"), TEXT("TimeMode"), TEXT("Well"), TEXT("Prism"), TEXT("Spears"), TEXT("Steps")})
	{
		E->BindAction(Actions[Name].Get(), ETriggerEvent::Started, this, &ASwCharacter::OnPower, FName(Name));
	}
}

void ASwCharacter::OnWardsReleased() { Sorcery->LowerWards(); }

void ASwCharacter::OnPower(FName Name)
{
	if (Name == TEXT("Blades")) { Sorcery->PressBlades(); }
	else if (Name == TEXT("Wards")) { Sorcery->RaiseWards(); }
	else if (Name == TEXT("Lash")) { Sorcery->CastLash(); }
	else if (Name == TEXT("Gates")) { Sorcery->CastGates(); }
	else if (Name == TEXT("Echoes")) { Sorcery->CastEchoes(); }
	else if (Name == TEXT("TimeMode")) { Hourwheel->ToggleMode(); }
	else if (Name == TEXT("Well")) { Spells->CastTomeSpell(sw::ESpell::GravityWell); }
	else if (Name == TEXT("Prism")) { Spells->CastTomeSpell(sw::ESpell::PrismShatter); }
	else if (Name == TEXT("Spears")) { Spells->CastTomeSpell(sw::ESpell::SpearBarrage); }
	else if (Name == TEXT("Steps")) { Spells->CastTomeSpell(sw::ESpell::SkySteps); }
}

void ASwCharacter::OnMove(const FInputActionValue& V)
{
	if (!IsAlive() || bDriven) { return; }
	const FVector2D A = V.Get<FVector2D>();
	const FRotator Yaw(0, GetControlRotation().Yaw, 0);
	const float Scale = Sorcery->Combo().IsSwinging() ? 0.25f : Sorcery->Ward().IsUp() ? 0.45f : 1.f;
	AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::X), A.Y * Scale);
	AddMovementInput(FRotationMatrix(Yaw).GetUnitAxis(EAxis::Y), A.X * Scale);
}

void ASwCharacter::OnLook(const FInputActionValue& V)
{
	const FVector2D A = V.Get<FVector2D>();
	AddControllerYawInput(A.X * 0.55f);
	AddControllerPitchInput(-A.Y * 0.55f);
}

void ASwCharacter::OnTimePressed()
{
	const APlayerController* PC = Cast<APlayerController>(GetController());
	const bool bShift = PC && (PC->IsInputKeyDown(EKeys::LeftShift) || PC->IsInputKeyDown(EKeys::RightShift));
	if (bShift) { Hourwheel->ToggleMode(); } else { Hourwheel->Cast(); }
}

void ASwCharacter::OnJumpPressed()
{
	if (!IsAlive() || bDriven) { return; }
	if (SpaceTap.Press(GetWorld()->GetRealTimeSeconds()) && TryDash()) { return; }
	if (GetCharacterMovement()->IsMovingOnGround()) { ASwFX::Sound(this, TEXT("Jump"), GetActorLocation(), 0.6f); }
	Jump();
}

void ASwCharacter::Interact()
{
	if (!IsAlive()) { return; }
	if (ASwTome* T = ASwTome::InReach(this, GetActorLocation()))
	{
		T->Claim();
		Spells->Unlock(T->Spell());
		Figure->Play(sw::EAct::CastUp);
	}
}

// ------------------------------------------------------------------ movement

bool ASwCharacter::TryDash()
{
	if (!IsAlive() || bDriven || DashCool > 0.f || bAirDashUsed) { return false; }
	const FVector Wish = GetLastMovementInputVector().GetSafeNormal2D();
	DashDir = Wish.IsNearlyZero() ? GetActorForwardVector() : Wish;
	DashLeft = FTune::DashTime;
	HoverLeft = FTune::HoverTime;
	DashCool = 0.75f;
	bAirDashUsed = true;
	Sorcery->Interrupt();
	StopJumping();
	GetCharacterMovement()->SetMovementMode(MOVE_Flying);
	GetCharacterMovement()->MaxFlySpeed = FTune::DashSpeed;
	FaceYaw(DashDir.Rotation().Yaw);
	const FLinearColor C = SpellColor(sw::ESpell::Blades);
	ASwFX::Play(this, TEXT("Dash"), GetActorLocation(), DashDir.Rotation(), C);
	ASwFX::Ring(this, GetActorLocation(), C, 30.f, 26, 330.f, 0.35f, 6.f, DashDir);
	ASwFX::Sound(this, TEXT("Dash"), GetActorLocation());
	return true;
}

void ASwCharacter::Landed(const FHitResult& Hit)
{
	Super::Landed(Hit);
	bAirDashUsed = false;
}

void ASwCharacter::SetDriven(bool bOn)
{
	bDriven = bOn;
	DashLeft = HoverLeft = 0.f;
	UCharacterMovementComponent* M = GetCharacterMovement();
	M->StopMovementImmediately();
	if (bOn) { M->DisableMovement(); }
	else { RestoreMovement(); M->SetMovementMode(MOVE_Falling); bAirDashUsed = false; }
}

void ASwCharacter::Tick(float Dt)
{
	Super::Tick(Dt);
	UWorld* W = GetWorld();
	UCharacterMovementComponent* M = GetCharacterMovement();

	if (HitStopUntil > 0.0 && W->GetRealTimeSeconds() >= HitStopUntil)
	{
		HitStopUntil = 0.0;
		UGameplayStatics::SetGlobalTimeDilation(this, 1.f);
	}
	DashCool -= Dt;
	GateCool -= Dt;
	SinceHurt += Dt;
	HurtFlash = FMath::Max(0.f, HurtFlash - Dt * 2.2f);
	if (M->IsMovingOnGround()) { bAirDashUsed = false; }

	if (DashLeft > 0.f)
	{
		DashLeft -= Dt;
		M->Velocity = DashDir * FTune::DashSpeed;
		ASwFX::Line(this, Figure->Hand(true), Figure->Hand(false), SpellColor(sw::ESpell::Blades), 3, 0.4f, 6.f, 8.f);
		if (DashLeft <= 0.f) { M->MaxFlySpeed = FTune::HoverSpeed; M->Velocity = DashDir * FTune::HoverSpeed; } // no long coast past the ledge
	}
	else if (HoverLeft > 0.f && !bDriven)
	{
		HoverLeft -= Dt;
		M->Velocity.Z = FMath::FInterpTo(float(M->Velocity.Z), -40.f, Dt, 8.f);
		if (FMath::FRand() < 0.5f) { ASwFX::Burst(this, Feet(), SpellColor(sw::ESpell::Blades), 1, 120.f, 0.4f, 5.f, 200.f); }
		if (HoverLeft <= 0.f) { RestoreMovement(); M->SetMovementMode(MOVE_Falling); }
	}

	// Walk through a gate: position, velocity and view all turn with it.
	const FVector Here = GetActorLocation();
	if (GateCool <= 0.f && !Hourwheel->IsRewinding() && FVector::Dist(GatePrev, Here) < 600.f)
	{
		if (const ASwGate* G = ASwGate::FindCrossed(this, GatePrev, Here))
		{
			const FVector Out = G->MapDir(GetActorForwardVector());
			const FVector To = G->MapPoint(Here) + Out * 60.f;
			const float Turn = G->YawChange();
			M->Velocity = G->MapDir(M->Velocity);
			DashDir = G->MapDir(DashDir);
			TeleportTo(To, FRotator(0, GetActorRotation().Yaw + Turn, 0), false, true);
			if (Controller) { Controller->SetControlRotation(GetControlRotation() + FRotator(0, Turn, 0)); }
			GateCool = 0.5f;
			ASwFX::Sound2D(this, TEXT("GateTravel"), 0.8f);
			ASwFX::Burst(this, To, SpellColor(sw::ESpell::Gates), 40, 520.f, 0.5f, 6.f);
		}
	}
	GatePrev = GetActorLocation();

	if (IsAlive())
	{
		if (SinceHurt > 6.f) { Health->Heal(9.f * Dt); }
		ASwGameMode* GM = ASwGameMode::Get(this);
		if (GM && GM->Sanctum() && Here.Z < GM->Sanctum()->Layout().KillZ && !Hourwheel->IsRewinding())
		{
			Health->Take(FMath::Min(25.f, Health->Health - 1.f)); // a fall costs health but never the last of it
			SinceHurt = 0.f;
			HurtFlash = 1.f;
			GM->ReturnHero();
		}
	}
	else
	{
		DownFor += Dt;
		if (DownFor > 2.8f) { if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->ReviveHero(); } }
	}

	const bool bAir = M->IsFalling() || M->MovementMode == MOVE_Flying || bDriven;
	const sw::EMove Mv = DashLeft > 0.f || Sorcery->IsGrappling() ? sw::EMove::Dash : bAir ? sw::EMove::Air : sw::EMove::Ground;
	Figure->SetMotion(Mv, GetVelocity().Size2D() / FTune::RunSpeed);

	Shake = FMath::Max(0.f, Shake - Dt * 2.4f);
	const float T = W->GetTimeSeconds() * 38.f;
	const FVector Jolt(0, FMath::PerlinNoise1D(T) * 34.f, FMath::PerlinNoise1D(T + 71.f) * 34.f);
	Arm->SocketOffset = FVector(0, 55, 60) + Jolt * Shake * Shake;
	Camera->SetFieldOfView(FMath::FInterpTo(Camera->FieldOfView, DashLeft > 0.f || Sorcery->IsGrappling() ? 94.f : 82.f, Dt, 9.f));
}

void ASwCharacter::HitStop(float RealSeconds)
{
	HitStopUntil = GetWorld()->GetRealTimeSeconds() + RealSeconds;
	UGameplayStatics::SetGlobalTimeDilation(this, 0.03f);
}

// ------------------------------------------------------------------ being hit

ESwHit ASwCharacter::ReceiveHit(float Damage, const FVector& From, ASwEnemy* Melee)
{
	if (!IsAlive() || DashLeft > 0.f || Hourwheel->IsRewinding()) { return ESwHit::Missed; }
	const double Now = GetWorld()->GetTimeSeconds();
	const FVector To = (From - GetActorLocation()).GetSafeNormal2D();
	const bool bFacing = FVector::DotProduct(To, GetActorForwardVector()) > -0.15f;
	if (bFacing && Sorcery->Ward().IsBlocking(Now))
	{
		const bool bParried = Sorcery->Ward().IsParrying(Now);
		Sorcery->OnWardStruck(bParried, From);
		if (bParried) { return ESwHit::Parried; }
		Health->Take(FMath::Min(Damage * float(sw::FWardState::BlockedDamageScale), FMath::Max(0.f, Health->Health - 1.f))); // a held ward never lets a blow kill
		SinceHurt = 0.f;
		return ESwHit::Blocked;
	}
	Health->Take(Damage);
	SinceHurt = 0.f;
	HurtFlash = 1.f;
	AddShake(0.35f);
	ASwFX::Sound2D(this, TEXT("Hurt"), 0.8f);
	ASwFX::Burst(this, GetActorLocation(), SwColor::Shadow, 14, 380.f, 0.4f, 6.f);
	if (!IsAlive())
	{
		Sorcery->Interrupt();
		SetDriven(false);
		GetCharacterMovement()->DisableMovement();
		DownFor = 0.f;
		Figure->Play(sw::EAct::Down);
		if (ASwGameMode* GM = ASwGameMode::Get(this)) { GM->Banner(TEXT("The light gutters"), TEXT("The Sanctum pulls you back"), SwColor::Shadow, 2.8f); }
	}
	else if (Damage >= 15.f && !Sorcery->Combo().IsSwinging() && !bDriven)
	{
		Figure->Play(sw::EAct::Hurt);
		LaunchCharacter(-To * 320.f, true, false);
	}
	return ESwHit::Hit;
}

void ASwCharacter::Revive(const FVector& At, float Yaw)
{
	Sorcery->Interrupt();
	SetDriven(false);
	TeleportTo(At, FRotator(0, Yaw, 0), false, true);
	if (Controller) { Controller->SetControlRotation(FRotator(-10, Yaw, 0)); }
	GatePrev = At;
	Hourwheel->Forget();
	Figure->Stop(sw::EAct::Down);
	if (!IsAlive()) { Health->Init(Health->MaxHealth); }
}

// ------------------------------------------------------------------ aiming

bool ASwCharacter::Aim(float Range, FHitResult& Out) const
{
	const FVector Eye = Camera->GetComponentLocation();
	const FVector Dir = GetControlRotation().Vector();
	FCollisionQueryParams Q(SCENE_QUERY_STAT(SwAim), false, this);
	return GetWorld()->LineTraceSingleByChannel(Out, Eye + Dir * 300.f, Eye + Dir * (Range + 430.f), ECC_Visibility, Q);
}

bool ASwCharacter::AimGround(float Range, FVector& Out) const
{
	FHitResult Hit;
	FCollisionQueryParams Q(SCENE_QUERY_STAT(SwAimGround), false, this);
	const FVector Flat = GetControlRotation().Vector().GetSafeNormal2D();
	FVector Probe;
	if (Aim(Range, Hit))
	{
		if (Hit.ImpactNormal.Z > 0.7f) { Out = Hit.ImpactPoint; return true; }
		Probe = FVector(Hit.ImpactPoint) + Flat * 170.f; // struck a wall or an island's flank: try the top of it
	}
	else { Probe = Camera->GetComponentLocation() + GetControlRotation().Vector() * Range; }
	if (GetWorld()->LineTraceSingleByChannel(Hit, Probe + FVector(0, 0, 700), Probe - FVector(0, 0, 900), ECC_Visibility, Q) && Hit.ImpactNormal.Z > 0.7f)
	{
		Out = Hit.ImpactPoint;
		return true;
	}
	return false;
}

ASwEnemy* ASwCharacter::FindTarget(float Range, float ConeDeg) const
{
	ASwEnemy* Best = nullptr;
	float BestScore = TNumericLimits<float>::Max();
	const FVector Look = GetControlRotation().Vector().GetSafeNormal2D();
	for (ASwEnemy* E : ASwEnemy::Near(this, GetActorLocation(), Range))
	{
		const FVector To = E->Centre() - GetActorLocation();
		const float Deg = FMath::RadiansToDegrees(FMath::Acos(FMath::Clamp(float(FVector::DotProduct(To.GetSafeNormal2D(), Look)), -1.f, 1.f)));
		if (Deg > ConeDeg) { continue; }
		const float Score = To.Size() + Deg * 14.f;
		if (Score < BestScore) { BestScore = Score; Best = E; }
	}
	return Best;
}
