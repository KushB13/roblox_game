#include "SwWorldActors.h"
#include "SwAssets.h"
#include "Components/BoxComponent.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/PostProcessComponent.h"
#include "Components/SkyAtmosphereComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Materials/MaterialInstanceDynamic.h"

ASwSanctum::ASwSanctum()
{
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	RootComponent->SetMobility(EComponentMobility::Movable);
	Data = sw::MakeLayout();
}

template <typename T>
T* ASwSanctum::Make()
{
	T* C = NewObject<T>(this);
	C->SetMobility(EComponentMobility::Movable);
	C->SetupAttachment(RootComponent);
	Built.Add(C);
	return C;
}

UStaticMeshComponent* ASwSanctum::Place(UStaticMesh* Mesh, const FVector& At, const FRotator& Rot, const FVector& Scale, bool bCollide, bool bVisible)
{
	UStaticMeshComponent* C = Make<UStaticMeshComponent>();
	C->SetStaticMesh(Mesh);
	C->SetRelativeTransform(FTransform(Rot, At, Scale));
	if (bCollide) { C->SetCollisionProfileName(TEXT("BlockAll")); } else { C->SetCollisionEnabled(ECollisionEnabled::NoCollision); }
	C->SetVisibility(bVisible);
	C->RegisterComponent();
	return C;
}

void ASwSanctum::ClearSanctum()
{
	for (USceneComponent* C : Built) { if (C) { C->DestroyComponent(); } }
	Built.Empty();
}

int32 ASwSanctum::IsleAt(const FVector& P) const
{
	for (int32 i = 0; i < int32(Data.Isles.size()); ++i)
	{
		const FVector Top = ToUE(Data.Isles[i].Top);
		if (FVector::Dist2D(P, Top) < Data.Isles[i].Radius && P.Z > Top.Z - 20.f && P.Z < Top.Z + 420.f) { return i; }
	}
	return -1;
}

void ASwSanctum::BuildSanctum()
{
	ClearSanctum();
	static const TCHAR* IsleArt[] = {TEXT("Isle_Courtyard"), TEXT("Isle_Shrine"), TEXT("Isle_Arena"), TEXT("Isle_RiftTerrace"), TEXT("Isle_Lantern"), TEXT("Isle_MirrorHollow"), TEXT("Isle_SpearPerch")};

	for (int32 i = 0; i < int32(Data.Isles.size()); ++i)
	{
		// Walkable floors are plain engine cylinders, so collision never depends on imported art.
		const sw::FIsle& I = Data.Isles[i];
		const FVector Top = ToUE(I.Top);
		UStaticMesh* Art = SwAssets::Mesh(IsleArt[i]);
		Place(SwAssets::Cylinder(), Top - FVector(0, 0, 30), FRotator::ZeroRotator, FVector(I.Radius / 50, I.Radius / 50, 0.6), true, !Art);
		Place(SwAssets::Cylinder(), Top - FVector(0, 0, 60 + I.Depth * 0.25), FRotator::ZeroRotator, FVector(I.Radius / 72, I.Radius / 72, I.Depth * 0.005), true, !Art);
		if (Art) { Place(Art, Top, FRotator::ZeroRotator, FVector::OneVector, false, true); }
	}
	for (const sw::FStairs& S : Data.Stairs)
	{
		const FVector A = ToUE(S.From), B = ToUE(S.To);
		const FVector Run = (B - A) * FVector(1, 1, 0) / S.Steps;
		for (int32 k = 0; k < S.Steps; ++k)
		{
			const double Z = FMath::Lerp(A.Z, B.Z, double(k + 1) / S.Steps);
			const FVector C(A.X + Run.X * (k + 0.5), A.Y + Run.Y * (k + 0.5), Z - 30);
			UStaticMesh* Art = SwAssets::Mesh(TEXT("StairTread"));
			Place(SwAssets::Cube(), C, Run.Rotation(), FVector(Run.Size() * 1.02, S.Width, 60) / 100.0, true, !Art);
			if (Art) { Place(Art, C + FVector(0, 0, 30), Run.Rotation(), FVector(Run.Size() * 1.02 / 100, S.Width / 100, 1), false, true); }
		}
	}

	struct FBlock { const char* Name; FVector Half; };
	static const FBlock Blocks[] = {{"Pillar", {48, 48, 250}}, {"PillarBroken", {48, 48, 140}}, {"Statue", {68, 68, 210}}, {"Lantern", {12, 12, 80}}, {"Crystal", {42, 42, 95}}, {"RiftArch", {42, 270, 300}}};
	for (const sw::FProp& P : Data.Props)
	{
		const FVector At = ToUE(P.Pos);
		const FRotator Rot(0, P.Yaw, 0);
		UStaticMesh* Art = SwAssets::Mesh(SwStr(P.Mesh));
		if (Art) { Place(Art, At, Rot, FVector(P.Scale), false, true); }
		if (P.bBlocks)
		{
			for (const FBlock& B : Blocks)
			{
				if (FCStringAnsi::Strcmp(B.Name, P.Mesh) != 0) { continue; }
				const FVector Half = B.Half * P.Scale;
				Place(SwAssets::Cube(), At + FVector(0, 0, Half.Z), Rot, Half / 50.0, true, !Art);
			}
		}
		if (FCStringAnsi::Strcmp(P.Mesh, "Lantern") == 0 || FCStringAnsi::Strcmp(P.Mesh, "RiftArch") == 0)
		{
			const bool bRift = P.Mesh[0] == 'R';
			UPointLightComponent* L = Make<UPointLightComponent>();
			L->SetRelativeLocation(At + (bRift ? FVector(-160, 0, 290) : FVector(0, 42, 140)));
			L->SetLightColor(bRift ? SwColor::Shadow : FLinearColor(1.f, 0.78f, 0.5f));
			L->SetIntensity(bRift ? 60000.f : 5200.f);
			L->SetAttenuationRadius(bRift ? 2200.f : 850.f);
			L->SetCastShadows(false);
			L->RegisterComponent();
		}
	}
	BuildSky();
	UE_LOG(LogStarwright, Display, TEXT("Sanctum built: %d components, %d isles"), Built.Num(), int32(Data.Isles.size()));
}

void ASwSanctum::BuildSky()
{
	// Early dusk: a low warm sun, cool sky fill, and stars above.
	UDirectionalLightComponent* Sun = Make<UDirectionalLightComponent>();
	Sun->SetRelativeRotation(FRotator(-17, 38, 0));
	Sun->SetIntensity(5.5f);
	Sun->SetLightColor(FLinearColor(1.f, 0.72f, 0.52f));
	Sun->SetAtmosphereSunLight(true);
	Sun->RegisterComponent();

	USkyAtmosphereComponent* Air = Make<USkyAtmosphereComponent>();
	Air->RegisterComponent();

	USkyLightComponent* Fill = Make<USkyLightComponent>();
	Fill->SetRealTimeCaptureEnabled(true);
	Fill->SetIntensity(1.6f);
	Fill->SetLightColor(FLinearColor(0.72f, 0.78f, 1.f));
	Fill->RegisterComponent();

	UExponentialHeightFogComponent* Fog = Make<UExponentialHeightFogComponent>();
	Fog->SetRelativeLocation(FVector(0, 0, -1600));
	Fog->SetFogDensity(0.012f);
	Fog->SetFogHeightFalloff(0.08f);
	Fog->SetVolumetricFog(true);
	Fog->RegisterComponent();

	UPostProcessComponent* Post = Make<UPostProcessComponent>();
	Post->bUnbound = true;
	Post->Settings.bOverride_AutoExposureMinBrightness = true;
	Post->Settings.AutoExposureMinBrightness = 0.f;
	Post->Settings.bOverride_AutoExposureMaxBrightness = true;
	Post->Settings.AutoExposureMaxBrightness = 3.f;
	Post->Settings.bOverride_BloomIntensity = true;
	Post->Settings.BloomIntensity = 0.9f;
	Post->Settings.bOverride_VignetteIntensity = true;
	Post->Settings.VignetteIntensity = 0.45f;
	Post->Settings.bOverride_MotionBlurAmount = true;
	Post->Settings.MotionBlurAmount = 0.2f;
	Post->RegisterComponent();

	UInstancedStaticMeshComponent* Stars = Make<UInstancedStaticMeshComponent>();
	Stars->SetStaticMesh(SwAssets::Cube());
	Stars->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Stars->SetCastShadow(false);
	Stars->RegisterComponent();
	Stars->SetMaterial(0, SwAssets::Glow(Stars, SwColor::Pale, 30.f));
	FRandomStream Rand(12);
	TArray<FTransform> At;
	for (int32 i = 0; i < 900; ++i)
	{
		FVector D = Rand.GetUnitVector();
		D.Z = FMath::Abs(D.Z) * 0.95 + 0.05;
		const float Size = Rand.FRandRange(0.6f, 1.f) * (Rand.FRand() < 0.06f ? 2.6f : 1.f);
		At.Emplace(Rand.GetUnitVector().Rotation(), D.GetSafeNormal() * 60000.0, FVector(Size));
	}
	Stars->AddInstances(At, false, false);
}
