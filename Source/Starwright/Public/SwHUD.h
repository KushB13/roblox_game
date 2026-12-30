#pragma once
#include "SwCommon.h"
#include "GameFramework/HUD.h"
#include "SwHUD.generated.h"

class ASwCharacter;
class ASwGameMode;

/** The whole interface, drawn on the canvas so it needs no widget assets. The spell bar is the Sanctum Grimoire. */
UCLASS()
class STARWRIGHT_API ASwHUD : public AHUD
{
	GENERATED_BODY()
public:
	virtual void DrawHUD() override;
	void ShowBanner(const FString& Title, const FString& Sub, const FLinearColor& C, float Seconds);
	void ShowHint(const FString& Text);
	void ShowSubtitle(const FString& Text, float Seconds);
	void AddNumber(const FVector& At, float Damage);

private:
	/** Text at a height in 1080p pixels. AlignX: 0 left, 0.5 centred, 1 right. */
	void Text(const FString& T, float X, float Y, float Px, const FLinearColor& C, float AlignX = 0.f);
	float TextWidth(const FString& T, float Px);
	void Box(float X, float Y, float W, float H, const FLinearColor& C);
	void Stroke(float X0, float Y0, float X1, float Y1, const FLinearColor& C, float Thick = 1.5f);
	void Arc(float X, float Y, float R, float From01, float To01, const FLinearColor& C, float Thick);
	void Glyph(sw::ESpell S, float X, float Y, float R, const FLinearColor& C);

	void DrawGrimoire(const ASwCharacter& H);
	void DrawVitals(const ASwCharacter& H);
	void DrawQuest(const ASwGameMode& GM);
	void DrawBoss(const ASwGameMode& GM);
	void DrawReticle(const ASwCharacter& H);
	void DrawMessages(const ASwCharacter& H);
	void DrawNumbers();

	struct FNote { FString Title, Sub; FLinearColor Color = FLinearColor::White; double From = -100, Until = -100; };
	struct FNumber { FVector At; float Damage; double From; float Drift; };
	FNote BannerNote, HintNote, SubtitleNote;
	TArray<FNumber> Numbers;
	float FlashAt[sw::NumSpells] = {};
	bool bWasReady[sw::NumSpells] = {};
	float S = 1.f, W = 1920.f; // pixels per 1080p unit, and the width in those units
	double Now = 0.0;
};
