// Engine-free maths used by the gameplay core. Nothing in Core/ includes an Unreal header,
// so every rule in here can be unit-tested with a plain C++ compiler (see Tests/run_tests.sh).
#pragma once
#include <cmath>
#include <algorithm>

namespace sw
{
constexpr double Pi = 3.14159265358979323846;
constexpr double DegToRad = Pi / 180.0;

struct V3
{
	double x = 0, y = 0, z = 0;
	constexpr V3() = default;
	constexpr V3(double X, double Y, double Z) : x(X), y(Y), z(Z) {}
	constexpr V3 operator+(const V3& o) const { return {x + o.x, y + o.y, z + o.z}; }
	constexpr V3 operator-(const V3& o) const { return {x - o.x, y - o.y, z - o.z}; }
	constexpr V3 operator*(double s) const { return {x * s, y * s, z * s}; }
	double Len() const { return std::sqrt(x * x + y * y + z * z); }
	double Len2D() const { return std::sqrt(x * x + y * y); }
};

inline double Lerp(double a, double b, double t) { return a + (b - a) * t; }
inline V3 Lerp(const V3& a, const V3& b, double t) { return a + (b - a) * t; }
inline double Clamp01(double t) { return std::min(1.0, std::max(0.0, t)); }
inline double Smooth(double t) { t = Clamp01(t); return t * t * (3.0 - 2.0 * t); }

/** Wraps to (-180, 180]. */
inline double WrapDeg(double d)
{
	d = std::fmod(d + 180.0, 360.0);
	if (d <= 0) { d += 360.0; }
	return d - 180.0;
}
/** Interpolates yaw the short way round. */
inline double LerpDeg(double a, double b, double t) { return WrapDeg(a + WrapDeg(b - a) * t); }

/** Unreal-handed yaw rotation: yaw 0 faces +X, yaw 90 faces +Y. */
inline V3 RotateYaw(const V3& v, double yawDeg)
{
	const double c = std::cos(yawDeg * DegToRad), s = std::sin(yawDeg * DegToRad);
	return {v.x * c - v.y * s, v.x * s + v.y * c, v.z};
}
}
