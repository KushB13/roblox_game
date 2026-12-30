#include "SwFigureComponent.h"
#include "SwAssets.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "GameFramework/Actor.h"

namespace
{
	/** Mesh suffix per joint, and a box (centre, size) to stand in until the art is imported. */
	struct FPartDef { const TCHAR* Suffix; FVector Centre, Size; };
	const FPartDef GParts[sw::NumJoints] = {
		{TEXT("Pelvis"), {0, 0, -4}, {20, 28, 22}}, {TEXT("Chest"), {0, 0, 22}, {22, 34, 46}}, {TEXT("Head"), {1, 0, 16}, {18, 17, 24}},
		{TEXT("ArmU"), {0, 0, -14}, {10, 10, 30}}, {TEXT("ArmL"), {0, 0, -18}, {9, 9, 34}}, {TEXT("ArmU"), {0, 0, -14}, {10, 10, 30}}, {TEXT("ArmL"), {0, 0, -18}, {9, 9, 34}},
		{TEXT("LegU"), {0, 0, -21}, {13, 13, 44}}, {TEXT("LegL"), {2, 0, -24}, {12, 11, 48}}, {TEXT("LegU"), {0, 0, -21}, {13, 13, 44}}, {TEXT("LegL"), {2, 0, -24}, {12, 11, 48}},
		{TEXT("Tail"), {-10, 0, -32}, {4, 34, 64}}};
}

USwFigureComponent::USwFigureComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	SetMobility(EComponentMobility::Movable);
}

void USwFigureComponent::Build(const FString& Kind, UMaterialInterface* Override)
{
	const bool bHasLegs = Kind == TEXT("Hero");
	for (int32 j = 0; j < sw::NumJoints; ++j)
	{
		const sw::FJointDef& Def = sw::JointDef(j);
		USceneComponent* S = NewObject<USceneComponent>(GetOwner());
		S->SetMobility(EComponentMobility::Movable);
		S->SetupAttachment(Def.Parent < 0 ? static_cast<USceneComponent*>(this) : Joints[Def.Parent].Get());
		S->SetRelativeLocation(ToUE(Def.Offset));
		S->RegisterComponent();
		Joints.Add(S);

		const bool bLeg = j >= sw::LegUL && j <= sw::LegLR;
		if (bLeg && !bHasLegs) { continue; } // robed figures have none to show
		UStaticMesh* Mesh = SwAssets::Mesh(Kind + TEXT("_") + GParts[j].Suffix);
		UStaticMeshComponent* P = NewObject<UStaticMeshComponent>(GetOwner());
		P->SetMobility(EComponentMobility::Movable);
		P->SetupAttachment(S);
		P->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		P->SetStaticMesh(Mesh ? Mesh : SwAssets::Cube());
		if (!Mesh)
		{
			P->SetRelativeLocation(GParts[j].Centre);
			P->SetRelativeScale3D(GParts[j].Size / 100.0);
		}
		P->RegisterComponent();
		if (Override)
		{
			for (int32 m = 0; m < P->GetNumMaterials(); ++m) { P->SetMaterial(m, Override); }
			P->SetCastShadow(false);
		}
		Parts.Add(P);
	}
}

void USwFigureComponent::SetGhost(bool bGhost)
{
	for (UStaticMeshComponent* P : Parts) { P->SetVisibility(!bGhost); }
}

FVector USwFigureComponent::Hand(bool bRight) const
{
	const USceneComponent* J = Joint(bRight ? sw::ArmLR : sw::ArmLL);
	return J ? J->GetComponentTransform().TransformPosition(FVector(2, 0, -sw::HandDrop)) : GetComponentLocation();
}

void USwFigureComponent::TickComponent(float Dt, ELevelTick Type, FActorComponentTickFunction* Fn)
{
	Super::TickComponent(Dt, Type, Fn);
	if (Joints.Num() < sw::NumJoints) { return; }
	Time += Dt;
	ActTime += Dt;
	ShownSpeed = FMath::FInterpTo(ShownSpeed, Speed01, Dt, 10.f);
	Phase = FMath::Fmod(Phase + ShownSpeed * Dt * 2.55f, 1.f); // strides per second at full run
	if (Act != sw::EAct::None && !sw::ActHolds(Act) && ActTime > sw::ActDuration(Act)) { Act = sw::EAct::None; }

	const sw::FPose Target = sw::Layer(sw::MovePose(Move, Time, Phase, ShownSpeed), Act, ActTime);
	// Light smoothing hides changes of layer without blurring the strikes.
	Shown = bHasPose ? sw::Blend(Shown, Target, 1.0 - FMath::Exp(-38.0 * Dt)) : Target;
	bHasPose = true;
	for (int32 j = 0; j < sw::NumJoints; ++j) { Joints[j]->SetRelativeRotation(ToRot(Shown.J[j])); }
	Joints[sw::Pelvis]->SetRelativeLocation(ToUE(sw::JointDef(sw::Pelvis).Offset + Shown.Root));
}
