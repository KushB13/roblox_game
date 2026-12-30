#pragma once
#include "SwCommon.h"

class UStaticMesh;
class USoundBase;
class UFont;
class UNiagaraSystem;
class UMaterialInstanceDynamic;

/**
 * Looks art up by name under /Game/Starwright. Everything is optional: a missing asset returns null
 * (or an engine stand-in), so the game is playable before Content/Python/init_unreal.py has imported the art.
 */
namespace SwAssets
{
	/** Forgets earlier misses, so art imported between two Play sessions is picked up. */
	void Reset();
	UStaticMesh* Mesh(const FString& Name);
	UStaticMesh* Cube();
	UStaticMesh* Sphere();
	UStaticMesh* Cylinder();
	USoundBase* Sound(const FString& Name);
	/** /Game/Starwright/FX/NS_<Name>, if someone has authored one. */
	UNiagaraSystem* Niagara(const FString& Name);
	UFont* Font();
	/** Opaque, unlit and bright enough to bloom. */
	UMaterialInstanceDynamic* Glow(UObject* Outer, const FLinearColor& Color, float Intensity = 6.f);
	/** See-through rim-lit film. Null until the project materials exist, and callers then skip the mesh. */
	UMaterialInstanceDynamic* Veil(UObject* Outer, const FLinearColor& Color, float Opacity = 0.5f);
}
