--[[
	The soundtrack, written as code. A small sequencer plays Roblox's built-in "ping" recording at
	exact musical pitches (one sample for every note, so everything is in tune with itself) over
	drums made from other built-in sounds.

	Songs: "island" in the hub, "forge" while a menu is open, "battle", and short endings.
]]
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local State = require(script.Parent.State)

local Music = {}

local STEPS = 16 -- sixteenth notes in a bar

-- Chords are semitones above the home note.
local SONGS = {
	island = {
		bpm = 92, scale = { 0, 2, 4, 7, 9 }, chords = { { 0, 4, 7, 11 }, { -3, 0, 4, 7 }, { 5, 9, 12, 16 }, { 7, 11, 14, 17 } },
		bass = { [0] = 0, [6] = 0, [8] = 7, [14] = 0 }, arp = { [0] = 1, [3] = 2, [6] = 3, [8] = 4, [11] = 3, [14] = 2 },
		kick = { [0] = 1, [8] = 0.8, [10] = 0.4 }, snare = { [4] = 0.6, [12] = 0.6 }, hat = { [2] = 0.5, [6] = 0.7, [10] = 0.5, [14] = 0.7 },
		lead = 0.34,
	},
	forge = {
		bpm = 84, scale = { 0, 2, 4, 7, 9 }, chords = { { 0, 4, 7, 14 }, { 5, 9, 12, 16 }, { -3, 0, 4, 7 }, { 5, 9, 12, 19 } },
		bass = { [0] = 0, [8] = 0 }, arp = { [0] = 1, [4] = 2, [8] = 3, [12] = 4 },
		kick = { [0] = 0.6 }, snare = {}, hat = { [4] = 0.4, [12] = 0.4 },
		lead = 0.16,
	},
	battle = {
		bpm = 138, scale = { 0, 3, 5, 7, 10 }, chords = { { 0, 3, 7, 12 }, { 0, 3, 7, 12 }, { -4, 0, 3, 8 }, { -2, 2, 5, 10 } },
		bass = { [0] = 0, [2] = 0, [3] = 0, [6] = 0, [8] = 0, [10] = 12, [11] = 0, [14] = 7 }, arp = { [0] = 1, [2] = 3, [4] = 4, [6] = 3, [8] = 2, [10] = 3, [12] = 4, [14] = 3 },
		kick = { [0] = 1, [4] = 0.9, [8] = 1, [12] = 0.9, [15] = 0.5 }, snare = { [4] = 1, [12] = 1 }, hat = { [2] = 1, [6] = 1, [10] = 1, [14] = 1, [15] = 0.6 },
		lead = 0.4,
	},
	win = { bpm = 120, once = { { 0, 0, 1 }, { 2, 4, 0.8 }, { 4, 7, 0.9 }, { 6, 12, 1 }, { 6, 7, 0.7 }, { 10, 11, 0.8 }, { 12, 12, 1 }, { 12, 16, 0.9 }, { 12, 19, 0.8 }, { 12, 0, 0.9 } } },
	loss = { bpm = 88, once = { { 0, 7, 0.9 }, { 3, 5, 0.8 }, { 6, 3, 0.8 }, { 10, 0, 1 }, { 10, 3, 0.6 }, { 10, -12, 0.9 } } },
}
Music.songs = SONGS

local FILES = {
	note = { "electronicpingshort.wav", 0.12, 14 }, bass = { "electronicpingshort.wav", 0.34, 5 }, lead = { "electronicpingshort.wav", 0.15, 8 },
	kick = { "bass.wav", 0.3, 3 }, snare = { "snap.mp3", 0.11, 3 }, hat = { "clickfast.wav", 0.05, 4 },
}

local function tuned(semitones: number): number
	return 2 ^ (semitones / 12)
end

-- Everything that sounds on one step: { { voice, playback speed, loudness }, ... }. Same input, same music.
function Music.notes(name: string, step: number)
	local song = SONGS[name]
	local out = {}
	if song.once then
		for _, n in song.once do
			if n[1] == step then
				table.insert(out, { "lead", tuned(n[2]), n[3] * 1.6 })
				table.insert(out, { "bass", tuned(n[2] - 12), n[3] * 0.4 })
			end
		end
		return out
	end
	local bar, beat = step // STEPS, step % STEPS
	local chord = song.chords[bar % #song.chords + 1]
	local phrase = bar // 4 -- the arrangement changes every four bars and repeats after sixteen
	local full = phrase % 4
	if song.bass[beat] then
		table.insert(out, { "bass", tuned(chord[1] + song.bass[beat] - 24), if beat == 0 then 1 else 0.75 })
	end
	if song.arp[beat] and full ~= 3 then
		table.insert(out, { "note", tuned(chord[song.arp[beat]] + (if full == 2 then 12 else 0)), if beat % 4 == 0 then 1 else 0.7 })
	end
	if beat == 0 then
		for i = 2, 3 do
			table.insert(out, { "note", tuned(chord[i] - 12), 0.8 })
		end
	end
	if full > 0 and song.kick[beat] then
		table.insert(out, { "kick", 0.8, song.kick[beat] })
	end
	if full > 0 and song.snare[beat] then
		table.insert(out, { "snare", 0.9, song.snare[beat] })
	end
	if song.hat[beat] and full ~= 0 then
		table.insert(out, { "hat", 1.8, song.hat[beat] })
	end
	-- The tune wanders by small steps through the scale. Two bars are written, then answered.
	if full ~= 0 and beat % 2 == 0 then
		local rng = Random.new((bar % 2) * 97 + beat * 7 + (full * 31) + #song.scale)
		if rng:NextNumber() < song.lead then
			local degree = rng:NextInteger(1, #song.scale * 2)
			local note = song.scale[(degree - 1) % #song.scale + 1] + 12 * ((degree - 1) // #song.scale)
			if beat % 8 == 0 then
				note = chord[(degree - 1) % #chord + 1] + 12 -- strong beats land on the chord
			end
			table.insert(out, { "lead", tuned(note), 0.6 + rng:NextNumber() * 0.4 })
		end
	end
	return out
end

---------------------------------------------------------------- playing

local channel: SoundGroup
local voices = {}
local current, step, clock = "island", 0, 0
local override, overrideUntil = nil, 0

local function play(voice: string, speed: number, loudness: number)
	local file = FILES[voice]
	local bank = voices[voice]
	if not bank then
		bank = { next = 0 }
		voices[voice] = bank
	end
	bank.next = bank.next % file[3] + 1
	local sound = bank[bank.next]
	if not sound then
		sound = Instance.new("Sound")
		sound.SoundId = "rbxasset://sounds/" .. file[1]
		sound.SoundGroup = channel
		sound.Parent = channel
		bank[bank.next] = sound
	end
	sound.Volume = file[2] * loudness
	sound.PlaybackSpeed = speed
	sound:Play()
end

-- Plays an ending ("win" or "loss") once, then goes back to the song for wherever you are.
function Music.sting(name: string)
	override, overrideUntil = name, os.clock() + 4
	step, clock = 0, 0
end

Music.menuOpen = function(): boolean
	return false
end

local function wanted(): string
	if override then
		if os.clock() < overrideUntil then
			return override
		end
		override = nil
	end
	return if State.battle then "battle" elseif Music.menuOpen() then "forge" else "island"
end

function Music.start()
	channel = Instance.new("SoundGroup")
	channel.Name = "ForgeMusic"
	channel.Volume = 0
	channel.Parent = SoundService
	local hall = Instance.new("ReverbSoundEffect")
	hall.DecayTime, hall.WetLevel, hall.DryLevel = 2.6, -9, 0
	hall.Parent = channel
	local echo = Instance.new("EchoSoundEffect")
	echo.Delay, echo.Feedback, echo.WetLevel, echo.DryLevel = 0.33, 0.28, -15, 0
	echo.Parent = channel

	RunService.Heartbeat:Connect(function(dt)
		local on = State.profile ~= nil and State.profile.settings.music
		local song = wanted()
		if song ~= current then
			current, step, clock = song, 0, 0
		end
		channel.Volume += ((if on then 0.8 else 0) - channel.Volume) * math.min(1, dt * 2)
		if not on then
			return
		end
		local length = 60 / SONGS[current].bpm / 4
		-- After a long freeze, carry on from here instead of rushing through missed notes.
		clock = math.min(clock + dt, length * 2)
		while clock >= length do
			clock -= length
			for _, n in Music.notes(current, step) do
				play(n[1], n[2], n[3])
			end
			step += 1
		end
	end)
end

return Music
