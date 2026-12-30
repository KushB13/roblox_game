#include "SwHUD.h"
#include "SpellProgressionComponent.h"
#include "SwAssets.h"
#include "SwCharacter.h"
#include "SwEnemy.h"
#include "SwGameMode.h"
#include "SwHealthComponent.h"
#include "SwHourwheelComponent.h"
#include "SwSorceryComponent.h"
#include "SwWorldActors.h"
#include "CanvasItem.h"
#include "Engine/Canvas.h"
#include "Engine/Font.h"
#include "Engine/World.h"

namespace
{
	const FLinearColor Ink(0.012f, 0.014f, 0.035f, 0.78f);
	const FLinearColor Brass(0.72f, 0.50f, 0.22f, 1.f);
	const FLinearColor Parchment(0.90f, 0.86f, 0.76f, 1.f);
	FLinearColor Faded(FLinearColor C, float A) { C.A *= A; return C; }

	/** Line drawings for the ten spells: runs of points in a -1..1 square, separated by a point beyond 5. */
	constexpr float Lift = 9.f;
	const TArray<FVector2f>& GlyphPoints(sw::ESpell S)
	{
		static const TArray<FVector2f> G[sw::NumSpells] = {
			{{-.8f, .8f}, {.2f, -.2f}, {.35f, -.85f}, {-.2f, -.35f}, {-.8f, .8f}, {Lift, 0}, {.8f, .8f}, {.1f, .1f}, {Lift, 0}, {.05f, .5f}, {.55f, .1f}},
			{{0, -.9f}, {.78f, -.45f}, {.78f, .45f}, {0, .9f}, {-.78f, .45f}, {-.78f, -.45f}, {0, -.9f}, {Lift, 0}, {0, -.4f}, {.35f, -.2f}, {.35f, .2f}, {0, .4f}, {-.35f, .2f}, {-.35f, -.2f}, {0, -.4f}},
			{{-.85f, .8f}, {-.4f, .5f}, {-.6f, 0}, {0, .1f}, {-.05f, -.5f}, {.5f, -.3f}, {.8f, -.85f}, {Lift, 0}, {.45f, -.85f}, {.8f, -.85f}, {.8f, -.5f}},
			{{-.45f, -.85f}, {-.85f, 0}, {-.45f, .85f}, {-.05f, 0}, {-.45f, -.85f}, {Lift, 0}, {.45f, -.85f}, {.05f, 0}, {.45f, .85f}, {.85f, 0}, {.45f, -.85f}},
			{{0, -.85f}, {.22f, -.4f}, {0, .1f}, {-.22f, -.4f}, {0, -.85f}, {Lift, 0}, {-.6f, -.1f}, {-.38f, .35f}, {-.6f, .85f}, {-.82f, .35f}, {-.6f, -.1f}, {Lift, 0}, {.6f, -.1f}, {.82f, .35f}, {.6f, .85f}, {.38f, .35f}, {.6f, -.1f}},
			{{0, -.85f}, {.6f, -.6f}, {.85f, 0}, {.6f, .6f}, {0, .85f}, {-.6f, .6f}, {-.85f, 0}, {-.6f, -.6f}, {0, -.85f}, {Lift, 0}, {0, -.55f}, {0, 0}, {.38f, .24f}},
			{{.85f, -.1f}, {.5f, -.7f}, {-.2f, -.8f}, {-.75f, -.2f}, {-.6f, .45f}, {0, .65f}, {.45f, .3f}, {.35f, -.2f}, {0, -.35f}, {-.25f, 0}, {0, .15f}},
			{{0, -.9f}, {.7f, .5f}, {-.7f, .5f}, {0, -.9f}, {Lift, 0}, {0, -.9f}, {0, .5f}, {Lift, 0}, {-.35f, -.2f}, {.35f, -.2f}, {Lift, 0}, {-.55f, .85f}, {-.2f, .7f}, {Lift, 0}, {.2f, .85f}, {.6f, .7f}},
			{{-.6f, -.9f}, {-.6f, .5f}, {Lift, 0}, {-.78f, .2f}, {-.6f, .6f}, {-.42f, .2f}, {Lift, 0}, {0, -.7f}, {0, .8f}, {Lift, 0}, {-.18f, .5f}, {0, .9f}, {.18f, .5f}, {Lift, 0}, {.6f, -.9f}, {.6f, .5f}, {Lift, 0}, {.42f, .2f}, {.6f, .6f}, {.78f, .2f}},
			{{-.9f, .7f}, {-.4f, .7f}, {Lift, 0}, {-.5f, .3f}, {0, .3f}, {Lift, 0}, {-.1f, -.1f}, {.4f, -.1f}, {Lift, 0}, {.3f, -.5f}, {.85f, -.5f}, {Lift, 0}, {.1f, .8f}, {.7f, .1f}, {Lift, 0}, {.42f, .12f}, {.7f, .1f}, {.72f, .4f}},
		};
		return G[int32(S)];
	}
}

// ------------------------------------------------------------------ drawing helpers (all in 1080p units)

void ASwHUD::Text(const FString& T, float X, float Y, float Px, const FLinearColor& C, float AlignX)
{
	UFont* F = SwAssets::Font();
	float FW = 0, FH = 0;
	GetTextSize(TEXT("Ag"), FW, FH, F, 1.f);
	const float Scale = Px * S * 1.25f / FMath::Max(1.f, FH);
	float TW = 0, TH = 0;
	GetTextSize(T, TW, TH, F, Scale);
	FCanvasTextItem Item(FVector2D(X * S - TW * AlignX, Y * S), FText::FromString(T), F, C);
	Item.Scale = FVector2D(Scale, Scale);
	Item.BlendMode = SE_BLEND_Translucent;
	Item.EnableShadow(FLinearColor(0, 0, 0, 0.75f * C.A), FVector2D(1.5f * S, 1.5f * S));
	Canvas->DrawItem(Item);
}

float ASwHUD::TextWidth(const FString& T, float Px)
{
	UFont* F = SwAssets::Font();
	float FW = 0, FH = 0, TW = 0, TH = 0;
	GetTextSize(TEXT("Ag"), FW, FH, F, 1.f);
	GetTextSize(T, TW, TH, F, Px * 1.25f / FMath::Max(1.f, FH));
	return TW;
}

void ASwHUD::Box(float X, float Y, float BoxW, float BoxH, const FLinearColor& C) { DrawRect(C, X * S, Y * S, BoxW * S, BoxH * S); }
void ASwHUD::Stroke(float X0, float Y0, float X1, float Y1, const FLinearColor& C, float Thick) { DrawLine(X0 * S, Y0 * S, X1 * S, Y1 * S, C, FMath::Max(1.f, Thick * S)); }

void ASwHUD::Arc(float X, float Y, float R, float From01, float To01, const FLinearColor& C, float Thick)
{
	const int32 N = FMath::Max(2, FMath::CeilToInt32((To01 - From01) * 40.f));
	FVector2f Last(0, 0);
	for (int32 i = 0; i <= N; ++i)
	{
		const float A = UE_TWO_PI * FMath::Lerp(From01, To01, float(i) / N);
		const FVector2f P(X + R * FMath::Sin(A), Y - R * FMath::Cos(A));
		if (i > 0) { Stroke(Last.X, Last.Y, P.X, P.Y, C, Thick); }
		Last = P;
	}
}

void ASwHUD::Glyph(sw::ESpell Sp, float X, float Y, float R, const FLinearColor& C)
{
	const TArray<FVector2f>& P = GlyphPoints(Sp);
	for (int32 i = 1; i < P.Num(); ++i)
	{
		if (P[i].X > 5.f || P[i - 1].X > 5.f) { continue; }
		Stroke(X + P[i - 1].X * R, Y + P[i - 1].Y * R, X + P[i].X * R, Y + P[i].Y * R, C, 2.f);
	}
}

// ------------------------------------------------------------------ messages coming in

void ASwHUD::ShowBanner(const FString& Title, const FString& Sub, const FLinearColor& C, float Seconds)
{
	const double T = GetWorld()->GetRealTimeSeconds();
	BannerNote = {Title, Sub, C, T, T + Seconds};
}
void ASwHUD::ShowHint(const FString& T) { const double At = GetWorld()->GetRealTimeSeconds(); HintNote = {T, FString(), Parchment, At, At + 2.2}; }
void ASwHUD::ShowSubtitle(const FString& T, float Seconds) { const double At = GetWorld()->GetRealTimeSeconds(); SubtitleNote = {T, FString(), Parchment, At, At + Seconds}; }
void ASwHUD::AddNumber(const FVector& At, float Damage)
{
	if (Numbers.Num() > 40) { Numbers.RemoveAt(0); }
	Numbers.Add({At, Damage, GetWorld()->GetRealTimeSeconds(), FMath::FRandRange(-26.f, 26.f)});
}

// ------------------------------------------------------------------ the frame

void ASwHUD::DrawHUD()
{
	Super::DrawHUD();
	const ASwCharacter* H = ASwCharacter::Get(this);
	const ASwGameMode* GM = ASwGameMode::Get(this);
	if (!Canvas || !H || !GM) { return; }
	S = Canvas->ClipY / 1080.f;
	W = Canvas->ClipX / S;
	Now = GetWorld()->GetRealTimeSeconds();

	if (H->HurtFlash > 0.f || !H->IsAlive())
	{
		const float A = H->IsAlive() ? H->HurtFlash : 1.f;
		for (int32 i = 0; i < 6; ++i) // stacked strips make a soft edge without a texture
		{
			const float D = 26.f * (i + 1);
			const FLinearColor C(0.35f, 0.02f, 0.22f, 0.10f * A);
			Box(0, 0, W, D, C); Box(0, 1080 - D, W, D, C); Box(0, 0, D, 1080, C); Box(W - D, 0, D, 1080, C);
		}
	}
	DrawNumbers();
	DrawReticle(*H);
	DrawVitals(*H);
	DrawGrimoire(*H);
	DrawQuest(*GM);
	DrawBoss(*GM);
	DrawMessages(*H);
}

void ASwHUD::DrawGrimoire(const ASwCharacter& H)
{
	constexpr float Slot = 76.f, Gap = 8.f, Top = 956.f;
	const float Full = sw::NumSpells * Slot + (sw::NumSpells - 1) * Gap + 22.f; // extra room at the "spine" before the tome spells
	const float X0 = (W - Full) * 0.5f;
	Box(X0 - 16, Top - 26, Full + 32, Slot + 60, Ink);
	Stroke(X0 - 16, Top - 26, X0 + Full + 16, Top - 26, Brass, 2.f);
	Stroke(X0 - 16, Top + Slot + 34, X0 + Full + 16, Top + Slot + 34, Brass, 2.f);
	Text(TEXT("SANCTUM GRIMOIRE"), X0, Top - 21, 11.f, Brass);
	const float Spine = X0 + 6 * (Slot + Gap) + 7.f;
	Stroke(Spine, Top - 8, Spine, Top + Slot + 22, Faded(Brass, 0.6f), 2.f);

	for (int32 i = 0; i < sw::NumSpells; ++i)
	{
		const sw::ESpell Sp = sw::ESpell(i);
		const sw::FSpellInfo& Info = sw::SpellInfo(Sp);
		const float X = X0 + i * (Slot + Gap) + (i >= 6 ? 22.f : 0.f), Mid = X + Slot * 0.5f;
		const bool bKnown = H.Spells->IsUnlocked(Sp), bReady = bKnown && H.Spells->IsReady(Sp);
		const FLinearColor C = SpellColor(Sp);
		if (bReady && !bWasReady[i]) { FlashAt[i] = float(Now); }
		bWasReady[i] = bReady;
		const float Pulse = FMath::Clamp(1.f - (float(Now) - FlashAt[i]) * 2.2f, 0.f, 1.f);

		Box(X, Top, Slot, Slot, FLinearColor(C.R * 0.06f + 0.01f, C.G * 0.06f + 0.01f, C.B * 0.06f + 0.02f, 0.92f));
		if (!bKnown)
		{
			// A sealed page: faint outline and a wax seal.
			Glyph(Sp, Mid, Top + 35, 21, FLinearColor(1, 1, 1, 0.08f));
			Arc(Mid, Top + 35, 11, 0, 1, Faded(Brass, 0.55f), 2.f);
			Stroke(Mid - 5, Top + 35, Mid + 5, Top + 35, Faded(Brass, 0.55f), 2.f);
			Text(TEXT("sealed"), Mid, Top + Slot - 19, 10.f, FLinearColor(1, 1, 1, 0.35f), 0.5f);
		}
		else
		{
			Glyph(Sp, Mid, Top + 35, 21, bReady ? C : Faded(C, 0.35f));
			const float Left = H.Spells->Remaining(Sp);
			if (Left > 0.f && Info.Cooldown > 0)
			{
				const float K = FMath::Clamp(Left / float(Info.Cooldown), 0.f, 1.f);
				Box(X, Top + Slot * (1.f - K), Slot, Slot * K, FLinearColor(0, 0, 0, 0.55f));
				Text(Left >= 1.f ? FString::FromInt(FMath::CeilToInt32(Left)) : FString::Printf(TEXT("%.1f"), Left), Mid, Top + 20, 24.f, FLinearColor::White, 0.5f);
			}
			if (Pulse > 0.f) { Box(X, Top, Slot, Slot, Faded(C, Pulse * 0.45f)); }
		}
		const FLinearColor Edge = bReady ? C : FLinearColor(1, 1, 1, 0.15f);
		Stroke(X, Top, X + Slot, Top, Edge); Stroke(X, Top + Slot, X + Slot, Top + Slot, Edge);
		Stroke(X, Top, X, Top + Slot, Edge); Stroke(X + Slot, Top, X + Slot, Top + Slot, Edge);
		Text(SwStr(Info.Key), Mid, Top + Slot + 8, 14.f, bKnown ? Parchment : FLinearColor(1, 1, 1, 0.35f), 0.5f);
	}
	// What the Hourwheel is set to, above its slot.
	const float TimeMid = X0 + 5 * (Slot + Gap) + Slot * 0.5f;
	Text(H.Hourwheel->Mode == ESwTimeMode::Stillness ? TEXT("Stillness") : TEXT("Unwind"), TimeMid, Top - 21, 11.f, SpellColor(sw::ESpell::Hourwheel), 0.5f);
}

void ASwHUD::DrawVitals(const ASwCharacter& H)
{
	const float X = 48, Y = 984, Len = 330;
	Text(TEXT("Maren Quill"), X, Y - 30, 17.f, Parchment);
	Box(X, Y, Len, 16, Ink);
	const float K = H.Health->Fraction();
	Box(X, Y, Len * K, 16, K > 0.3f ? FLinearColor(0.10f, 0.78f, 0.66f, 0.95f) : FLinearColor(0.95f, 0.25f, 0.35f, 0.95f));
	Stroke(X, Y + 16, X + Len, Y + 16, Brass);
	Text(FString::Printf(TEXT("%d / %d"), FMath::CeilToInt32(H.Health->Health), FMath::RoundToInt32(H.Health->MaxHealth)), X + Len, Y - 26, 13.f, Parchment, 1.f);
	// How much of the last four seconds the Hourwheel is holding.
	const float Held = H.Hourwheel->Charge() / 4.f;
	Box(X, Y + 22, Len, 4, Ink);
	Box(X, Y + 22, Len * Held, 4, Faded(SpellColor(sw::ESpell::Hourwheel), 0.9f));
	Text(TEXT("Space jump, twice to dash    F read    Tab time mode"), X, Y + 34, 12.f, Faded(Parchment, 0.6f));
}

void ASwHUD::DrawQuest(const ASwGameMode& GM)
{
	const sw::FQuest* Q = GM.Quests().ActiveQuest();
	const float X = 48, Y = 48;
	if (!Q) { Text(TEXT("The Rift is sealed"), X, Y, 22.f, SwColor::Gold); return; }
	Text(FString::Printf(TEXT("Quest %d of %d"), GM.Quests().ActiveIndex() + 1, GM.Quests().Num()), X, Y - 18, 12.f, Brass);
	Text(SwStr(Q->Title), X, Y, 22.f, Parchment);
	Stroke(X, Y + 34, X + 330, Y + 34, Brass);
	float Row = Y + 46;
	for (const sw::FObjective& O : Q->Objectives)
	{
		const bool bDone = O.Done();
		const FLinearColor C = bDone ? Faded(SwColor::Gold, 0.65f) : Parchment;
		// Diamond marker, filled with a cross once done.
		Stroke(X + 6, Row + 2, X + 12, Row + 9, C); Stroke(X + 12, Row + 9, X + 6, Row + 16, C); Stroke(X + 6, Row + 16, X, Row + 9, C); Stroke(X, Row + 9, X + 6, Row + 2, C);
		if (bDone) { Stroke(X + 3, Row + 9, X + 9, Row + 9, C, 3.f); Stroke(X + 6, Row + 6, X + 6, Row + 12, C, 3.f); }
		const FString Count = O.Goal > 1 ? FString::Printf(TEXT("  %d/%d"), O.Progress, O.Goal) : FString();
		Text(SwStr(O.Text) + Count, X + 22, Row, 15.f, C);
		Row += 27;
	}
}

void ASwHUD::DrawBoss(const ASwGameMode& GM)
{
	const ASwArchon* B = GM.Boss();
	if (!B || !B->IsAlive()) { return; }
	const float Len = 760, X = (W - Len) * 0.5f, Y = 74;
	Text(TEXT("The Dread Archon"), W * 0.5f, Y - 32, 20.f, Parchment, 0.5f);
	Box(X, Y, Len, 14, Ink);
	Box(X, Y, Len * B->Health->Fraction(), 14, FLinearColor(0.56f, 0.18f, 1.f, 0.95f));
	for (const float K : {0.33f, 0.66f}) { Stroke(X + Len * K, Y - 4, X + Len * K, Y + 18, Brass, 2.f); }
	Stroke(X, Y + 14, X + Len, Y + 14, Brass);
}

void ASwHUD::DrawReticle(const ASwCharacter& H)
{
	const float X = W * 0.5f, Y = 540;
	const FLinearColor C(1, 1, 1, 0.75f);
	Stroke(X - 9, Y, X - 4, Y, C); Stroke(X + 4, Y, X + 9, Y, C); Stroke(X, Y - 9, X, Y - 4, C); Stroke(X, Y + 4, X, Y + 9, C);
	if (const ASwEnemy* E = H.FindTarget(1800.f, 22.f))
	{
		const FVector P = Project(E->Centre());
		if (P.Z > 0) { Arc(P.X / S, P.Y / S, 17, 0, 1, FLinearColor(1.f, 0.8f, 0.35f, 0.7f), 1.5f); }
	}
}

void ASwHUD::DrawNumbers()
{
	Numbers.RemoveAll([this](const FNumber& N) { return Now - N.From > 0.8; });
	for (const FNumber& N : Numbers)
	{
		const float T = float(Now - N.From) / 0.8f;
		const FVector P = Project(N.At);
		if (P.Z <= 0) { continue; }
		const float Px = N.Damage >= 40.f ? 30.f : 21.f;
		Text(FString::FromInt(FMath::RoundToInt32(N.Damage)), P.X / S + N.Drift * T, P.Y / S - 60.f * FMath::Sqrt(T), Px, FLinearColor(1.f, 0.92f, 0.7f, 1.f - T * T), 0.5f);
	}
}

void ASwHUD::DrawMessages(const ASwCharacter& H)
{
	auto Alpha = [this](const FNote& N) { return N.Until <= Now ? 0.f : float(FMath::Min(1.0, FMath::Min((Now - N.From) * 4.0, (N.Until - Now) * 2.0))); };

	if (const float A = Alpha(BannerNote); A > 0.f)
	{
		const float Open = FMath::InterpEaseOut(0.f, 1.f, float(FMath::Min(1.0, (Now - BannerNote.From) * 2.0)), 3.f);
		const float Half = FMath::Max(260.f, TextWidth(BannerNote.Sub, 17.f) * 0.5f + 40.f) * Open;
		const float Mid = W * 0.5f;
		Box(Mid - Half, 214, Half * 2, 112, Faded(Ink, A * 0.8f));
		Stroke(Mid - Half, 214, Mid + Half, 214, Faded(BannerNote.Color, A), 2.f);
		Stroke(Mid - Half, 326, Mid + Half, 326, Faded(BannerNote.Color, A), 2.f);
		Text(BannerNote.Title, Mid, 228, 40.f, Faded(FMath::Lerp(BannerNote.Color, FLinearColor::White, 0.35f), A), 0.5f);
		Text(BannerNote.Sub, Mid, 288, 17.f, Faded(Parchment, A), 0.5f);
	}
	if (const float A = Alpha(HintNote); A > 0.f) { Text(HintNote.Title, W * 0.5f, 640, 18.f, Faded(Parchment, A), 0.5f); }
	if (const float A = Alpha(SubtitleNote); A > 0.f)
	{
		const float Half = TextWidth(SubtitleNote.Title, 18.f) * 0.5f + 20.f;
		Box(W * 0.5f - Half, 868, Half * 2, 38, Faded(Ink, A));
		Text(SubtitleNote.Title, W * 0.5f, 874, 18.f, Faded(Parchment, A), 0.5f);
	}
	if (const ASwTome* T = ASwTome::InReach(this, H.GetActorLocation()))
	{
		const FVector P = Project(T->GetActorLocation() + FVector(0, 0, 205));
		if (P.Z > 0) { Text(FString::Printf(TEXT("F   Read: %s"), *SwStr(sw::SpellInfo(T->Spell()).Name)), P.X / S, P.Y / S, 20.f, SpellColor(T->Spell()), 0.5f); }
	}
}
