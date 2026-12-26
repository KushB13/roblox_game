-- Uses only sounds that ship with Roblox, so nothing has to be uploaded.
local SoundService = game:GetService("SoundService")
local State = require(script.Parent.State)

local IDS = {
	click = { "rbxasset://sounds/clickfast.wav", 0.35, 1 },
	good = { "rbxasset://sounds/electronicpingshort.wav", 0.4, 1.2 },
	bad = { "rbxasset://sounds/switch.wav", 0.4, 0.7 },
	swing = { "rbxasset://sounds/swordslash.wav", 0.35, 0.75 },
	shot = { "rbxasset://sounds/snap.mp3", 0.4, 0.8 },
	cast = { "rbxasset://sounds/swordlunge.wav", 0.4, 0.6 },
	hit = { "rbxasset://sounds/collide.wav", 0.7, 0.9 },
	boom = { "rbxasset://sounds/bass.wav", 0.8, 0.8 },
	step = { "rbxasset://sounds/collide.wav", 0.55, 0.42 },
	hatch = { "rbxasset://sounds/switch.wav", 0.5, 0.5 },
	power = { "rbxasset://sounds/electronicpingshort.wav", 0.4, 0.55 },
	win = { "rbxasset://sounds/victory.wav", 0.5, 1 },
}
local cache = {}

local Sounds = {}
function Sounds.play(name: string, pitch: number?, loudness: number?)
	local def = IDS[name]
	if not def or (State.profile and not State.profile.settings.sound) then
		return
	end
	local sound = cache[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.SoundId = def[1]
		sound.Volume = def[2]
		sound.Parent = SoundService
		cache[name] = sound
	end
	sound.Volume = def[2] * (loudness or 1)
	sound.PlaybackSpeed = def[3] * (pitch or 1) * (0.95 + math.random() * 0.1)
	sound:Play()
end
return Sounds
