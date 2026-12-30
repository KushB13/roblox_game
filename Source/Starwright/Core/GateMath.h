#pragma once
#include "SwMath.h"

namespace sw
{
/** An upright doorway. Its yaw is the way it faces, i.e. the side you walk into and out of. */
struct FGateFrame { V3 Pos; double Yaw = 0; double HalfWidth = 90, HalfHeight = 150; };

/** Entering the front of A means leaving the front of B, so directions turn by the yaw difference plus 180. */
inline double GateYawDelta(const FGateFrame& A, const FGateFrame& B) { return WrapDeg(B.Yaw - A.Yaw + 180.0); }

inline V3 MapPointThroughGate(const V3& P, const FGateFrame& A, const FGateFrame& B)
{
	return B.Pos + RotateYaw(P - A.Pos, GateYawDelta(A, B));
}
inline V3 MapDirThroughGate(const V3& D, const FGateFrame& A, const FGateFrame& B) { return RotateYaw(D, GateYawDelta(A, B)); }

/** True when the segment crosses the doorway from its front. Fast movers cannot tunnel past this. */
inline bool CrossesGate(const V3& From, const V3& To, const FGateFrame& G)
{
	const V3 A = RotateYaw(From - G.Pos, -G.Yaw), B = RotateYaw(To - G.Pos, -G.Yaw);
	if (!(A.x > 0 && B.x <= 0)) { return false; }
	const double T = A.x / (A.x - B.x);
	return std::abs(Lerp(A.y, B.y, T)) <= G.HalfWidth && std::abs(Lerp(A.z, B.z, T)) <= G.HalfHeight;
}
}
