#include "SwFX.h"
#include "SwAssets.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/PointLightComponent.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "Kismet/GameplayStatics.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "NiagaraComponent.h"
#include "NiagaraFunctionLibrary.h"
#include "NiagaraSystem.h"
#include "Sound/SoundAttenuation.h"
#include "Sound/SoundBase.h"

ASwFX::ASwFX()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickGroup = TG_PostUpdateWork; // after everything that moves
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	RootComponent->SetMobility(EComponentMobility::Movable);
}

ASwFX* ASwFX::Get(const UObject* Ctx)
{
	UWorld* W = Ctx ? Ctx->GetWorld() : nullptr;
	if (!W || W->bIsTearingDown) { return nullptr; }
	static TWeakObjectPtr<ASwFX> Cached;
	if (Cached.IsValid() && Cached->GetWorld() == W) { return Cached.Get(); }
	for (TActorIterator<ASwFX> It(W); It; ++It) { Cached = *It; return *It; }
	Cached = W->SpawnActor<ASwFX>();
	return Cached.Get();
}

int32 ASwFX::LayerFor(const FLinearColor& C)
{
	for (int32 i = 0; i < LayerColors.Num(); ++i) { if (LayerColors[i].Equals(C, 0.02f)) { return i; } }
	UInstancedStaticMeshComponent* L = NewObject<UInstancedStaticMeshComponent>(this);
	L->SetMobility(EComponentMobility::Movable);
	L->SetupAttachment(RootComponent);
	L->SetStaticMesh(SwAssets::Cube());
	L->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	L->SetCastShadow(false);
	L->RegisterComponent();
	if (UMaterialInstanceDynamic* M = SwAssets::Glow(L, C, 14.f)) { L->SetMaterial(0, M); }
	Layers.Add(L);
	Scratch.AddDefaulted();
	return LayerColors.Add(C);
}

void ASwFX::Add(const FVector& P, const FVector& V, int32 Layer, float Life, float Size, float Gravity, float Drag)
{
	if (Motes.Num() < MaxMotes) { Motes.Add({P, V, 0.f, Life, Size, Gravity, Drag, Layer}); }
}

void ASwFX::Tick(float Dt)
{
	Super::Tick(Dt);
	for (TArray<FTransform>& S : Scratch) { S.Reset(); }
	for (int32 i = Motes.Num() - 1; i >= 0; --i)
	{
		FMote& M = Motes[i];
		M.Age += Dt;
		if (M.Age >= M.Life) { Motes.RemoveAtSwap(i); continue; }
		M.V.Z -= M.Gravity * Dt;
		M.V *= FMath::Max(0.f, 1.f - M.Drag * Dt);
		M.P += M.V * Dt;
		const float K = 1.f - M.Age / M.Life;
		const float Speed = M.V.Size();
		const FQuat Q = Speed > 1.f ? FRotationMatrix::MakeFromX(M.V).ToQuat() : FQuat(FVector(0.6, 0.64, 0.48), M.Age * 4.f + M.P.X);
		const float Thick = M.Size * K * 0.01f;
		Scratch[M.Layer].Emplace(Q, M.P, FVector(Thick * (1.f + FMath::Min(Speed * 0.006f, 6.f)), Thick, Thick));
	}
	for (int32 i = 0; i < Layers.Num(); ++i)
	{
		if (Layers[i]->GetInstanceCount() > 0) { Layers[i]->ClearInstances(); }
		if (Scratch[i].Num() > 0) { Layers[i]->AddInstances(Scratch[i], false, true); }
	}
	for (int32 i = 0; i < Lights.Num(); ++i)
	{
		FFlashState& F = FlashStates[i];
		if (F.Age >= F.Life) { continue; }
		F.Age += Dt;
		const float K = FMath::Clamp(1.f - F.Age / F.Life, 0.f, 1.f);
		Lights[i]->SetIntensity(F.Peak * K * K);
		Lights[i]->SetVisibility(K > 0.f);
	}
}

void ASwFX::Burst(const UObject* Ctx, const FVector& At, const FLinearColor& C, int32 Count, float Speed, float Life, float Size, float Gravity, const FVector& Dir, float ConeDeg)
{
	ASwFX* FX = Get(Ctx);
	if (!FX) { return; }
	const int32 L = FX->LayerFor(C);
	for (int32 i = 0; i < Count; ++i)
	{
		const FVector D = Dir.IsNearlyZero() ? FMath::VRand() : FMath::VRandCone(Dir.GetSafeNormal(), FMath::DegreesToRadians(ConeDeg));
		FX->Add(At + D * 6.f, D * Speed * FMath::FRandRange(0.35f, 1.f), L, Life * FMath::FRandRange(0.5f, 1.f), Size * FMath::FRandRange(0.6f, 1.3f), Gravity, 2.2f);
	}
}

void ASwFX::Ring(const UObject* Ctx, const FVector& At, const FLinearColor& C, float Radius, int32 Count, float Speed, float Life, float Size, const FVector& Normal)
{
	ASwFX* FX = Get(Ctx);
	if (!FX) { return; }
	const int32 L = FX->LayerFor(C);
	const FMatrix Basis = FRotationMatrix::MakeFromZ(Normal);
	for (int32 i = 0; i < Count; ++i)
	{
		const float A = UE_TWO_PI * i / Count;
		const FVector D = Basis.TransformVector(FVector(FMath::Cos(A), FMath::Sin(A), 0));
		FX->Add(At + D * Radius, D * Speed, L, Life, Size, 0.f, 1.2f);
	}
}

void ASwFX::Line(const UObject* Ctx, const FVector& A, const FVector& B, const FLinearColor& C, int32 Count, float Life, float Size, float Jitter)
{
	ASwFX* FX = Get(Ctx);
	if (!FX) { return; }
	const int32 L = FX->LayerFor(C);
	for (int32 i = 0; i < Count; ++i)
	{
		FX->Add(FMath::Lerp(A, B, (i + 0.5f) / Count) + FMath::VRand() * Jitter, FMath::VRand() * (12.f + Jitter), L, Life * FMath::FRandRange(0.6f, 1.f), Size, 0.f, 1.f);
	}
}

void ASwFX::Rope(const UObject* Ctx, const FVector& A, const FVector& B, const FLinearColor& C, float Wave, float Time)
{
	ASwFX* FX = Get(Ctx);
	if (!FX) { return; }
	const int32 L = FX->LayerFor(C);
	const FVector D = (B - A).GetSafeNormal();
	const FVector Side = FVector::CrossProduct(D, FVector::UpVector).GetSafeNormal();
	const FVector Up = FVector::CrossProduct(Side, D);
	const int32 N = FMath::Clamp(FMath::RoundToInt32(FVector::Dist(A, B) / 22.f), 6, 90);
	for (int32 i = 0; i <= N; ++i)
	{
		const float T = float(i) / N;
		const float W = Wave * FMath::Sin(T * UE_PI);
		const FVector P = FMath::Lerp(A, B, T) + Side * W * FMath::Sin(T * 14.f - Time * 22.f) + Up * W * FMath::Cos(T * 11.f - Time * 17.f);
		FX->Add(P, D * 40.f, L, 0.05f, 7.f + 5.f * T, 0.f, 0.f);
	}
}

void ASwFX::Flash(const UObject* Ctx, const FVector& At, const FLinearColor& C, float Intensity, float Radius, float Life)
{
	ASwFX* FX = Get(Ctx);
	if (!FX) { return; }
	int32 Slot = INDEX_NONE;
	for (int32 i = 0; i < FX->FlashStates.Num(); ++i) { if (FX->FlashStates[i].Age >= FX->FlashStates[i].Life) { Slot = i; break; } }
	if (Slot == INDEX_NONE)
	{
		if (FX->Lights.Num() >= 8) { return; }
		UPointLightComponent* P = NewObject<UPointLightComponent>(FX);
		P->SetMobility(EComponentMobility::Movable);
		P->SetupAttachment(FX->RootComponent);
		P->SetCastShadows(false);
		P->RegisterComponent();
		FX->Lights.Add(P);
		Slot = FX->FlashStates.AddDefaulted();
	}
	UPointLightComponent* P = FX->Lights[Slot];
	P->SetWorldLocation(At);
	P->SetLightColor(C);
	P->SetAttenuationRadius(Radius);
	P->SetIntensity(Intensity);
	P->SetVisibility(true);
	FX->FlashStates[Slot].Age = 0.f;
	FX->FlashStates[Slot].Life = Life;
	FX->FlashStates[Slot].Peak = Intensity;
}

void ASwFX::Sound(const UObject* Ctx, const TCHAR* Name, const FVector& At, float Volume, float PitchJitter)
{
	ASwFX* FX = Get(Ctx);
	if (!FX) { return; }
	if (USoundBase* S = SwAssets::Sound(Name))
	{
		if (!FX->Falloff)
		{
			// Full volume within an arm's reach of the action, fading out over the width of the arena.
			FX->Falloff = NewObject<USoundAttenuation>(FX);
			FX->Falloff->Attenuation.AttenuationShapeExtents = FVector(700.f, 0, 0);
			FX->Falloff->Attenuation.FalloffDistance = 5000.f;
		}
		UGameplayStatics::PlaySoundAtLocation(Ctx, S, At, FRotator::ZeroRotator, Volume, FMath::FRandRange(1.f - PitchJitter, 1.f + PitchJitter), 0.f, FX->Falloff);
	}
}

void ASwFX::Sound2D(const UObject* Ctx, const TCHAR* Name, float Volume)
{
	if (!Get(Ctx)) { return; }
	if (USoundBase* S = SwAssets::Sound(Name)) { UGameplayStatics::PlaySound2D(Ctx, S, Volume); }
}

bool ASwFX::Play(const UObject* Ctx, const TCHAR* Name, const FVector& At, const FRotator& Rot, const FLinearColor& C)
{
	if (!Get(Ctx)) { return false; }
	UNiagaraSystem* S = SwAssets::Niagara(Name);
	if (!S) { return false; }
	if (UNiagaraComponent* N = UNiagaraFunctionLibrary::SpawnSystemAtLocation(Ctx, S, At, Rot))
	{
		N->SetVariableLinearColor(TEXT("User.Color"), C);
	}
	return true;
}

// ------------------------------------------------------------------ blade trail

USwBladeTrail::USwBladeTrail(const FObjectInitializer& Init) : Super(Init)
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.TickGroup = TG_PostUpdateWork;
	SetCollisionEnabled(ECollisionEnabled::NoCollision);
	SetCastShadow(false);
	SetUsingAbsoluteLocation(true);
	SetUsingAbsoluteRotation(true);
	SetUsingAbsoluteScale(true);
}

void USwBladeTrail::Setup(USceneComponent* InBlade, float InBase, float InTip, const FLinearColor& C)
{
	Blade = InBlade;
	Base = InBase;
	Tip = InTip;
	SetWorldTransform(FTransform::Identity);
	UMaterialInstanceDynamic* M = SwAssets::Veil(this, C * 5.f, 0.55f);
	if (M) { M->SetScalarParameterValue(TEXT("Rim"), 0.f); } // a flat ribbon has no edge to light
	SetMaterial(0, M ? M : SwAssets::Glow(this, C, 3.f));
}

void USwBladeTrail::TickComponent(float Dt, ELevelTick Type, FActorComponentTickFunction* Fn)
{
	Super::TickComponent(Dt, Type, Fn);
	for (FEdge& E : Edges) { E.Age += Dt; }
	Edges.RemoveAll([](const FEdge& E) { return E.Age > Fade; });
	if (bEmitting && Blade)
	{
		const FTransform T = Blade->GetComponentTransform();
		Edges.Add({T.TransformPosition(FVector(Base, 0, 0)), T.TransformPosition(FVector(Tip, 0, 0)), 0.f});
	}
	if (Edges.Num() < 2) { ClearAllMeshSections(); return; }

	TArray<FVector> V, N;
	TArray<FVector2D> UV;
	TArray<FLinearColor> Col;
	TArray<int32> Tri;
	for (int32 i = 0; i < Edges.Num(); ++i)
	{
		const FEdge& E = Edges[i];
		const float K = 1.f - E.Age / Fade;
		V.Add(FMath::Lerp(E.B, E.A, K)); // the strip narrows toward the tip as it ages
		V.Add(E.B);
		N.Add(FVector::UpVector); N.Add(FVector::UpVector);
		UV.Add(FVector2D(K, 0)); UV.Add(FVector2D(K, 1));
		Col.Add(FLinearColor(K, K, K, K)); Col.Add(FLinearColor(K, K, K, K));
		if (i > 0)
		{
			const int32 B = i * 2;
			Tri.Append({B - 2, B, B - 1, B - 1, B, B + 1, B - 2, B - 1, B, B - 1, B + 1, B}); // both windings
		}
	}
	CreateMeshSection_LinearColor(0, V, Tri, N, UV, Col, TArray<FProcMeshTangent>(), false);
}
