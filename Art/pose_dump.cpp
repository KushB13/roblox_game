// Prints world matrices for a posed rig, using the same rotation maths as Unreal's FRotator.
// Usage: pose_dump <move> <act> <time> <phase> <speed>
#include <cstdio>
#include <cstdlib>
#include "../Source/Starwright/Core/PoseLibrary.h"
using namespace sw;
struct M { double r[3][3]; V3 t; }; // rows are the transformed axes, as in Unreal
static M Rot(const V3& e)
{
	const double sp = std::sin(e.x * DegToRad), cp = std::cos(e.x * DegToRad), sy = std::sin(e.y * DegToRad), cy = std::cos(e.y * DegToRad), sr = std::sin(e.z * DegToRad), cr = std::cos(e.z * DegToRad);
	return {{{cp * cy, cp * sy, sp}, {sr * sp * cy - cr * sy, sr * sp * sy + cr * cy, -sr * cp}, {-(cr * sp * cy + sr * sy), cy * sr - cr * sp * sy, cr * cp}}, {}};
}
static V3 Apply(const M& m, const V3& v)
{
	return {v.x * m.r[0][0] + v.y * m.r[1][0] + v.z * m.r[2][0] + m.t.x, v.x * m.r[0][1] + v.y * m.r[1][1] + v.z * m.r[2][1] + m.t.y, v.x * m.r[0][2] + v.y * m.r[1][2] + v.z * m.r[2][2] + m.t.z};
}
int main(int c, char** a)
{
	const EMove Mv = EMove(atoi(a[1])); const EAct Ac = EAct(atoi(a[2])); const double T = atof(a[3]); (void)c;
	const FPose P = Layer(MovePose(Mv, T, atof(a[4]), atof(a[5])), Ac, T);
	M W[NumJoints];
	std::printf("{");
	for (int j = 0; j < NumJoints; ++j)
	{
		M L = Rot(P.J[j]); L.t = JointDef(j).Offset + (j == 0 ? P.Root : V3());
		if (JointDef(j).Parent >= 0)
		{
			const M& Pa = W[JointDef(j).Parent]; M R;
			for (int i = 0; i < 3; ++i) { const M Pz{{{Pa.r[0][0], Pa.r[0][1], Pa.r[0][2]}, {Pa.r[1][0], Pa.r[1][1], Pa.r[1][2]}, {Pa.r[2][0], Pa.r[2][1], Pa.r[2][2]}}, {}}; const V3 v = Apply(Pz, {L.r[i][0], L.r[i][1], L.r[i][2]}); R.r[i][0] = v.x; R.r[i][1] = v.y; R.r[i][2] = v.z; }
			R.t = Apply(Pa, L.t); L = R;
		}
		W[j] = L;
		std::printf("%s\"%s\":[[%f,%f,%f],[%f,%f,%f],[%f,%f,%f],[%f,%f,%f]]", j ? "," : "", JointDef(j).Name, L.r[0][0], L.r[0][1], L.r[0][2], L.r[1][0], L.r[1][1], L.r[1][2], L.r[2][0], L.r[2][1], L.r[2][2], L.t.x, L.t.y, L.t.z);
	}
	std::printf("}\n");
}
