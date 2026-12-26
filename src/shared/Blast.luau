--[[
	Shoves loose props (crates, barrels, tyres) away from an explosion. Runs on the server and on
	each client: an impulse only counts on the machine that is simulating that prop, so together
	they move everything exactly once.
]]
local CollectionService = game:GetService("CollectionService")

local Blast = {}

local POWER = { nova = 55, strike = 75, shotEnd = 45, cone = 26 }

function Blast.push(pos: Vector3, radius: number, power: number)
	for _, body in CollectionService:GetTagged("Loose") do
		if body:IsA("BasePart") and not body.Anchored then
			local away = body.Position - pos
			local distance = away.Magnitude
			if distance < radius then
				local falloff = 1 - distance / radius
				local dir = (if distance > 0.1 then away.Unit else Vector3.yAxis) + Vector3.new(0, 0.6, 0)
				-- Pushed off centre, so things tumble instead of sliding.
				local grip = body.Position + Vector3.new(0, -0.3, 0) * body.Size.Y
				body:ApplyImpulseAtPosition(dir.Unit * power * (0.35 + falloff) * body.AssemblyMass, grip)
			end
		end
	end
end

-- The shove, if any, that belongs to a combat event.
function Blast.fromEvent(e)
	local power = POWER[e.t]
	if not power or not e.pos then
		return
	end
	if e.t == "shotEnd" then
		if e.splash then
			Blast.push(e.pos, e.splash + 6, power)
		end
	elseif e.t == "cone" then
		Blast.push(e.pos + e.dir * e.range * 0.5, e.range * 0.7, power)
	else
		Blast.push(e.pos, e.radius + 6, power)
	end
end

return Blast
