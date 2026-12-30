#pragma once
#include "SwCommon.h"
#include "Core/BattleDirector.h"
#include "Core/QuestLog.h"
#include "GameFramework/GameModeBase.h"
#include "SwGameMode.generated.h"

class ASwArchon;
class ASwEnemy;
class ASwHUD;
class ASwSanctum;

/** Raises the Sanctum, runs the three quests, the arena waves and the boss, and brings the hero back after a fall. */
UCLASS()
class STARWRIGHT_API ASwGameMode : public AGameModeBase
{
	GENERATED_BODY()
public:
	ASwGameMode();
	static ASwGameMode* Get(const UObject* Ctx);
	virtual void InitGame(const FString& MapName, const FString& Options, FString& ErrorMessage) override;
	virtual void RestartPlayer(AController* NewPlayer) override;
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;

	void Notify(sw::EQuestEvent E);
	void Banner(const FString& Title, const FString& Sub, const FLinearColor& C, float Seconds);
	void Hint(const FString& Text);
	void Say(const FString& Text, float Seconds);

	void OnEnemyHurt(ASwEnemy* E, float Damage, FName Source);
	void OnEnemyKilled(ASwEnemy* E, FName Source);
	void OnBossPhase(int32 Phase);
	void SpawnAcolytes(int32 Count, int32 Casters, const FVector& Centre, float Radius);
	/** After a fall: back to the last solid ground. */
	void ReturnHero();
	/** After a defeat: back to the courtyard, or to the arena steps while a fight is on. */
	void ReviveHero();

	const sw::FQuestLog& Quests() const { return Log; }
	ASwSanctum* Sanctum() const { return Place; }
	ASwArchon* Boss() const { return Archon.Get(); }

	/** Console shortcuts for testing one part of the game at a time. */
	UFUNCTION(Exec) void SwUnlock();
	UFUNCTION(Exec) void SwWave();
	UFUNCTION(Exec) void SwBoss();
	UFUNCTION(Exec) void SwSelfTest();

private:
	void RaiseSanctum();
	void Populate();
	void TickBattle(float Dt);
	ASwHUD* Hud() const;

	UPROPERTY() TObjectPtr<ASwSanctum> Place;
	TWeakObjectPtr<ASwArchon> Archon;
	sw::FQuestLog Log;
	sw::FWaveDirector Waves;
	float StragglerWait = 4.f, BossWait = 4.f;
	bool bBossSpawned = false;
	FVector SafeSpot = FVector::ZeroVector;
};
