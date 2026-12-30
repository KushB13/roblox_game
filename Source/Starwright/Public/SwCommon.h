#pragma once
#include "CoreMinimal.h"
#include "Core/SwMath.h"
#include "Core/SpellBook.h"

DECLARE_LOG_CATEGORY_EXTERN(LogStarwright, Log, All);

inline FVector ToUE(const sw::V3& V) { return FVector(V.x, V.y, V.z); }
inline sw::V3 ToCore(const FVector& V) { return sw::V3(V.X, V.Y, V.Z); }
inline FRotator ToRot(const sw::V3& V) { return FRotator(V.x, V.y, V.z); }
inline FString SwStr(const char* S) { return FString(UTF8_TO_TCHAR(S)); }
inline FLinearColor SpellColor(sw::ESpell S) { const sw::FSpellInfo& I = sw::SpellInfo(S); return FLinearColor(I.R, I.G, I.B); }

namespace SwColor
{
	inline const FLinearColor Shadow(0.50f, 0.12f, 1.0f);
	inline const FLinearColor Gold(1.0f, 0.80f, 0.30f);
	inline const FLinearColor Pale(0.62f, 0.72f, 1.0f);
}
