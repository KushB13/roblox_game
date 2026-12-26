-- "Fast graphics": switches off the costly lighting extras, and suggests it when frames run low.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local State = require(script.Parent.State)

local Graphics = {}

local EXTRAS = { DepthOfFieldEffect = true, SunRaysEffect = true, BloomEffect = true }

local function apply()
	local fast = State.profile ~= nil and State.profile.settings.fast
	Lighting.GlobalShadows = not fast
	for _, x in Lighting:GetChildren() do
		if EXTRAS[x.ClassName] then
			x.Enabled = not fast
		end
	end
end

function Graphics.start()
	local was = nil
	State.onChange(function()
		local fast = State.profile ~= nil and State.profile.settings.fast
		if fast ~= was then
			was = fast
			apply()
		end
	end)
	-- Judge only after loading has settled, and speak up once at most.
	local seconds, frames, told = -25, 0, false
	RunService.Heartbeat:Connect(function(dt)
		seconds += dt
		if told or seconds < 0 then
			return
		end
		frames += 1
		if seconds >= 12 then
			if frames / seconds < 28 and State.profile and not State.profile.settings.fast then
				told = true
				State.notify("Running slowly? Turn on Fast graphics in Settings.", true)
			end
			seconds, frames = 0, 0
		end
	end)
end

return Graphics
