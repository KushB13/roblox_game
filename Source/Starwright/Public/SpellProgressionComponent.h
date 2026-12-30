#pragma once
#include "SwCommon.h"
#include "Components/ActorComponent.h"
#include "SpellProgressionComponent.generated.h"

class ASwCharacter;

DECLARE_DYNAMIC_MULTICAST_DELEGATE_OneParam(FSwSpellUnlocked, FName, SpellName);

/** Tracks which spells are known and on cooldown, and casts the four that come from Ancient Tomes. */
UCLASS(ClassGroup = (Starwright), meta = (BlueprintSpawnableComponent))
class STARWRIGHT_API USpellProgressionComponent : public UActorComponent
{
	GENERATED_BODY()
public:
	virtual void BeginPlay() override;

	/** Returns true only the first time. */
	bool Unlock(sw::ESpell S);
	bool IsUnlocked(sw::ESpell S) const { return Book.IsUnlocked(S); }
	bool IsReady(sw::ESpell S) const { return Book.IsReady(S, Now()); }
	float Remaining(sw::ESpell S) const { return Book.Remaining(S, Now()); }
	/** Checks the lock and cooldown, tells the player why if it fails, and starts the cooldown if it succeeds. */
	bool Pay(sw::ESpell S);
	void Refund(sw::ESpell S) { Book.Refund(S); }
	bool CastTomeSpell(sw::ESpell S);

	/** Unlocks everything. Console: `ke * UnlockAllSpells`. */
	UFUNCTION(BlueprintCallable, Exec, Category = "Starwright") void UnlockAllSpells();
	UPROPERTY(BlueprintAssignable, Category = "Starwright") FSwSpellUnlocked OnSpellUnlocked;

private:
	bool GravityWell();
	bool PrismShatter();
	bool SpearBarrage();
	bool SkySteps();
	double Now() const;
	sw::FSpellBook Book;
	UPROPERTY() TObjectPtr<ASwCharacter> Hero;
};
