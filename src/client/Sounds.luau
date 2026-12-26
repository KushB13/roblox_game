--[[
	Every sound in the game. Nothing is uploaded: each effect layers a few of the short recordings
	that ship inside Roblox at different pitches, so a stomp is a thump, a clank and a low boom.
]]
local SoundService = game:GetService("SoundService")
local State = require(script.Parent.State)

local Sounds = {}

-- name = { { file, volume, pitch, delay? }, ... }
local LAYERS = {
	click = { { "clickfast.wav", 0.35, 1 } },
	good = { { "electronicpingshort.wav", 0.3, 1.2 }, { "electronicpingshort.wav", 0.25, 1.8, 0.07 } },
	bad = { { "switch.wav", 0.4, 0.7 }, { "electronicpingshort.wav", 0.2, 0.5 } },
	tab = { { "switch.wav", 0.25, 1.3 } },
	step = { { "collide.wav", 0.5, 0.42 }, { "bass.wav", 0.35, 0.7 }, { "action_jump_land.mp3", 0.35, 0.6 } },
	servo = { { "swoosh.wav", 0.07, 0.45 } },
	land = { { "collide.wav", 0.8, 0.32 }, { "bass.wav", 0.8, 0.55 }, { "action_jump_land.mp3", 0.6, 0.45 } },
	swing = { { "swordslash.wav", 0.35, 0.7 }, { "swoosh.wav", 0.4, 0.6 } },
	hit = { { "collide.wav", 0.6, 0.9 }, { "hit.wav", 0.35, 0.7 }, { "electronicpingshort.wav", 0.06, 0.42 } },
	hurt = { { "collide.wav", 0.7, 0.6 }, { "bass.wav", 0.6, 0.9 } },
	boom = { { "bass.wav", 0.8, 0.6 }, { "impact_explosion_03.mp3", 0.6, 0.85 }, { "collide.wav", 0.4, 0.35 } },
	cast = { { "swordlunge.wav", 0.35, 0.6 }, { "electronicpingshort.wav", 0.18, 0.5, 0.04 } },
	beam = { { "electronicpingshort.wav", 0.4, 0.3 }, { "Rocket shot.wav", 0.4, 1.5 }, { "bass.wav", 0.5, 1.3 } },
	charge = { { "electronicpingshort.wav", 0.16, 0.6 }, { "electronicpingshort.wav", 0.16, 0.9, 0.12 }, { "electronicpingshort.wav", 0.16, 1.35, 0.24 } },
	blink = { { "swoosh.wav", 0.5, 1.5 }, { "electronicpingshort.wav", 0.2, 2.2 } },
	clink = { { "collide.wav", 0.14, 1.9 } },
	thud = { { "collide.wav", 0.5, 0.65 }, { "bass.wav", 0.2, 1 } },
	hatch = { { "switch.wav", 0.5, 0.5 }, { "swoosh.wav", 0.3, 0.5, 0.1 }, { "collide.wav", 0.3, 0.6, 0.3 } },
	power = { { "electronicpingshort.wav", 0.3, 0.55 }, { "electronicpingshort.wav", 0.3, 0.82, 0.13 }, { "electronicpingshort.wav", 0.3, 1.1, 0.26 } },
	wreck = { { "impact_explosion_03.mp3", 1, 0.6 }, { "bass.wav", 1, 0.4 }, { "collide.wav", 0.8, 0.5, 0.12 }, { "collide.wav", 0.7, 0.7, 0.34 }, { "collide.wav", 0.5, 0.9, 0.6 } },
	win = { { "victory.wav", 0.5, 1 } },
	-- One voice per weapon
	WrenchClub = { { "swordslash.wav", 0.35, 0.62 }, { "swoosh.wav", 0.4, 0.5 } },
	BuzzCutter = { { "swordlunge.wav", 0.25, 2.2 }, { "swoosh.wav", 0.3, 1.8 } },
	QuakeMaul = { { "swoosh.wav", 0.5, 0.35 }, { "bass.wav", 0.9, 0.45, 0.1 }, { "collide.wav", 0.6, 0.35, 0.1 } },
	BoltCaster = { { "snap.mp3", 0.35, 0.9 }, { "Rocket shot.wav", 0.25, 2.1 }, { "collide.wav", 0.15, 1.5 } },
	ScatterGun = { { "Rocket shot.wav", 0.5, 1.1 }, { "bass.wav", 0.6, 1.1 }, { "switch.wav", 0.3, 0.7, 0.3 } },
	RailDriver = { { "Rocket shot.wav", 0.55, 0.7 }, { "electronicpingshort.wav", 0.35, 0.25 }, { "bass.wav", 0.8, 0.8 } },
}
Sounds.layers = LAYERS

local VOICES = 4 -- copies of one file that may overlap on the interface channel
local PLACES = 22 -- sounds that may play at points in the world at once

local world: SoundGroup, interface: SoundGroup
local flat = {} -- [file] = { sounds, next }
local places = {} -- { attachment, sound }
local turn = 0

local function group(name: string, volume: number): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Volume = volume
	g.Parent = SoundService
	return g
end

local function setup()
	if world then
		return
	end
	interface, world = group("ForgeInterface", 0.9), group("ForgeWorld", 1)
	-- A touch of space and punch for everything in the world.
	local room = Instance.new("ReverbSoundEffect")
	room.DecayTime, room.WetLevel, room.DryLevel = 1.1, -16, 0
	room.Parent = world
	local punch = Instance.new("CompressorSoundEffect")
	punch.Threshold, punch.Ratio, punch.Attack, punch.Release, punch.GainMakeup = -18, 4, 0.01, 0.12, 4
	punch.Parent = world
end

local function muted(): boolean
	return State.profile ~= nil and not State.profile.settings.sound
end

local function later(delay: number?, run)
	if delay then
		task.delay(delay, run)
	else
		run()
	end
end

-- Plays at the listener: interface clicks and your own cockpit.
function Sounds.play(name: string, pitch: number?, loudness: number?)
	local layers = LAYERS[name]
	if not layers or muted() then
		return
	end
	setup()
	local drift = (pitch or 1) * (0.96 + math.random() * 0.08)
	for _, layer in layers do
		later(layer[4], function()
			local bank = flat[layer[1]]
			if not bank then
				bank = { next = 0 }
				flat[layer[1]] = bank
			end
			bank.next = bank.next % VOICES + 1
			local sound = bank[bank.next]
			if not sound then
				sound = Instance.new("Sound")
				sound.SoundId = "rbxasset://sounds/" .. layer[1]
				sound.SoundGroup = interface
				sound.Parent = SoundService
				bank[bank.next] = sound
			end
			sound.Volume = layer[2] * (loudness or 1)
			sound.PlaybackSpeed = layer[3] * drift
			sound:Play()
		end)
	end
end

-- Plays at a point in the world, so it fades with distance and comes from the right side.
function Sounds.at(name: string, pos: Vector3, pitch: number?, loudness: number?)
	local layers = LAYERS[name]
	if not layers or muted() or (pos - workspace.CurrentCamera.CFrame.Position).Magnitude > 170 then
		return
	end
	setup()
	local drift = (pitch or 1) * (0.94 + math.random() * 0.12)
	for _, layer in layers do
		later(layer[4], function()
			turn = turn % PLACES + 1
			local place = places[turn]
			if not place then
				local spot = Instance.new("Attachment")
				spot.Name = "ForgeSound"
				local sound = Instance.new("Sound")
				sound.SoundGroup = world
				sound.RollOffMode = Enum.RollOffMode.InverseTapered
				sound.RollOffMinDistance, sound.RollOffMaxDistance = 14, 170
				sound.Parent = spot
				spot.Parent = workspace.Terrain
				place = { spot = spot, sound = sound }
				places[turn] = place
			end
			place.spot.WorldPosition = pos
			place.sound.SoundId = "rbxasset://sounds/" .. layer[1]
			place.sound.Volume = layer[2] * (loudness or 1) * 1.3
			place.sound.PlaybackSpeed = layer[3] * drift
			place.sound:Play()
		end)
	end
end

return Sounds
