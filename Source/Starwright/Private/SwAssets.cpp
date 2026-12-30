#include "SwAssets.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "NiagaraSystem.h"
#include "Sound/SoundBase.h"

namespace
{
	TMap<FString, TWeakObjectPtr<UObject>> GSwLoaded;
	TSet<FString> GSwMissing;

	template <typename T>
	T* FindAsset(const FString& Path)
	{
		if (const TWeakObjectPtr<UObject>* Hit = GSwLoaded.Find(Path))
		{
			if (T* Obj = Cast<T>(Hit->Get())) { return Obj; }
		}
		if (GSwMissing.Contains(Path)) { return nullptr; }
		T* Obj = LoadObject<T>(nullptr, *Path, nullptr, LOAD_NoWarn | LOAD_Quiet);
		if (Obj) { GSwLoaded.Add(Path, Obj); } else { GSwMissing.Add(Path); }
		return Obj;
	}
	FString GamePath(const TCHAR* Folder, const FString& Asset)
	{
		return FString::Printf(TEXT("/Game/Starwright/%s/%s.%s"), Folder, *Asset, *Asset);
	}
}

void SwAssets::Reset() { GSwMissing.Empty(); }
UStaticMesh* SwAssets::Mesh(const FString& Name) { return FindAsset<UStaticMesh>(GamePath(TEXT("Meshes"), TEXT("SM_") + Name)); }
UStaticMesh* SwAssets::Cube() { return FindAsset<UStaticMesh>(TEXT("/Engine/BasicShapes/Cube.Cube")); }
UStaticMesh* SwAssets::Sphere() { return FindAsset<UStaticMesh>(TEXT("/Engine/BasicShapes/Sphere.Sphere")); }
UStaticMesh* SwAssets::Cylinder() { return FindAsset<UStaticMesh>(TEXT("/Engine/BasicShapes/Cylinder.Cylinder")); }
USoundBase* SwAssets::Sound(const FString& Name) { return FindAsset<USoundBase>(GamePath(TEXT("Sounds"), Name)); }
UNiagaraSystem* SwAssets::Niagara(const FString& Name) { return FindAsset<UNiagaraSystem>(GamePath(TEXT("FX"), TEXT("NS_") + Name)); }

UFont* SwAssets::Font()
{
	UFont* F = FindAsset<UFont>(TEXT("/Engine/EngineFonts/RobotoDistanceField.RobotoDistanceField"));
	return F ? F : GEngine->GetLargeFont();
}

UMaterialInstanceDynamic* SwAssets::Glow(UObject* Outer, const FLinearColor& Color, float Intensity)
{
	UMaterialInterface* Base = FindAsset<UMaterialInterface>(GamePath(TEXT("Materials"), TEXT("M_SwGlow")));
	if (!Base) { Base = FindAsset<UMaterialInterface>(TEXT("/Engine/EngineMaterials/EmissiveMeshMaterial.EmissiveMeshMaterial")); }
	if (!Base) { return nullptr; }
	UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(Base, Outer);
	M->SetVectorParameterValue(TEXT("Color"), Color * Intensity);
	return M;
}

UMaterialInstanceDynamic* SwAssets::Veil(UObject* Outer, const FLinearColor& Color, float Opacity)
{
	UMaterialInterface* Base = FindAsset<UMaterialInterface>(GamePath(TEXT("Materials"), TEXT("M_SwVeil")));
	if (!Base) { return nullptr; }
	UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(Base, Outer);
	M->SetVectorParameterValue(TEXT("Color"), Color);
	M->SetScalarParameterValue(TEXT("Opacity"), Opacity);
	return M;
}
