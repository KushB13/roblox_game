--[[
	Dresses every robot on this screen. The server sends only the rig and a short description
	(see RobotBuilder); this module bakes the meshes, welds them on, and redraws a part when its
	paint, level or condition changes.
]]
local CollectionService = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Compounds = require(Shared.Compounds)
local Config = require(Shared.Config)
local Elements = require(Shared.Elements)
local Forge = require(Shared.MeshForge)
local PartVisuals = require(Shared.PartVisuals)
local RobotBuilder = require(Shared.RobotBuilder)
local RobotMeshes = require(Shared.RobotMeshes)
local Shapes = require(Shared.Shapes)
local Baker = require(script.Parent.MeshBaker)

local Skins = { onDressed = function(_model: Model) end }

local M = Enum.Material
local WEAR_STEPS = 5 -- how many stages of rust are drawn between new and wrecked
local FINISH = {
	P = { material = M.SmoothPlastic, shine = 0.05, shadow = true },
	M = { material = M.Metal, shine = 0.1, shadow = true },
	G = { material = M.Neon, shine = 0, shadow = false },
	N = { material = M.Neon, shine = 0, shadow = false },
	W = { material = M.Glass, shine = 0.1, shadow = false, transparency = 0.45 },
}
local GRIP = CFrame.new(RobotBuilder.Hand - RobotBuilder.Joints.ElbowR.Position)

local states = {} -- [model] = { [slot] = { key, parts } }

---------------------------------------------------------------- pieces of one robot

local function weld(joint: BasePart, part: BasePart, offset: CFrame)
	part.Anchored = false
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
	part.CFrame = joint.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0, w.Part1, w.C0 = joint, part, offset
	w.Parent = part
end

local function attach(model: Model, slot: string, entry, joint: BasePart, base: CFrame, tint: Color3?, gold: boolean?): BasePart
	local scale = model:GetAttribute("Scale") or 1
	local part = entry.part:Clone()
	local finish = FINISH[entry.group]
	part.Name = slot
	part:SetAttribute("Slot", slot)
	part.Size = entry.part.Size * scale
	part.Material = if gold and entry.group ~= "G" then M.Metal else finish.material
	part.Reflectance = if gold then 0.18 else finish.shine
	part.Transparency = if gold then 0 else finish.transparency or 0
	part.CastShadow = finish.shadow
	if tint then
		part.Color = tint
	end
	weld(joint, part, CFrame.new(base.Position * scale) * base.Rotation * CFrame.new(entry.centre * scale))
	part.Parent = model
	return part
end

-- Plain bevelled shapes, for devices or games where meshes from code are not allowed.
local PLAIN = { P = M.SmoothPlastic, L = M.SmoothPlastic, Q = M.SmoothPlastic, S = M.SmoothPlastic, Y = M.SmoothPlastic, G = M.Neon, N = M.Neon, D = M.Metal, A = M.Metal, K = M.Rubber, W = M.Glass }
local RUST = Color3.fromRGB(112, 62, 34)
local function plain(model: Model, slot: string, id: string, mirrored: boolean, palette, worn: number, out)
	local scale = model:GetAttribute("Scale") or 1
	local joints = RobotMeshes.SlotJoints[slot]
	local side = if mirrored then -1 else 1
	for _, row in PartVisuals[id] do
		local name = if joints[2] and row[7] < -1.5 then joints[2] else joints[1]
		local joint = model:FindFirstChild(if mirrored then name:gsub("R$", "L") else name) :: BasePart
		local base = if slot == "Weapon" then GRIP.Position elseif joints[2] == name then -RobotBuilder.Joints[name].Position * Vector3.new(side, 1, 1) else Vector3.zero
		local part = Shapes.new(row[1], Vector3.new(row[3], row[4], row[5]) * scale)
		local role = row[2]
		part.Name = slot
		part:SetAttribute("Slot", slot)
		part.Color = if role == "G" or role == "N" or role == "W" or role == "K" then palette[role] else palette[role]:Lerp(RUST, worn * 0.7)
		part.Material = PLAIN[role]
		part.Transparency = if role == "W" then 0.45 else 0
		part.CastShadow = role ~= "G" and role ~= "N"
		weld(joint, part, CFrame.new((base + Vector3.new(row[6] * side, row[7], row[8])) * scale) * CFrame.Angles(math.rad(row[9] or 0), math.rad((row[10] or 0) * side), math.rad((row[11] or 0) * side)))
		part.Parent = model
		table.insert(out, part)
	end
end

local function recipeColor(id: string): Color3?
	local compound = Compounds.byId[id]
	if not compound then
		return nil
	end
	local function color(i: number)
		return RobotBuilder.rgb(Elements.byName[compound.recipe[i]].color)
	end
	return color(1):Lerp(color(2), 0.5)
end

local function damageEffects(joint: BasePart, slot: string, condition: number, scale: number)
	for _, name in { "Sparks_", "Smoke_" } do
		local old = joint:FindFirstChild(name .. slot)
		if old then
			old:Destroy()
		end
	end
	if condition < 35 then
		local sparks = Instance.new("ParticleEmitter")
		sparks.Name = "Sparks_" .. slot
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 120, 40))
		sparks.Size = NumberSequence.new(0.2 * scale, 0)
		sparks.Lifetime = NumberRange.new(0.3, 0.7)
		sparks.Speed = NumberRange.new(5 * scale, 12 * scale)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Acceleration = Vector3.new(0, -60, 0)
		sparks.LightEmission = 1
		sparks.Rate = if condition < 15 then 9 else 4
		sparks.Parent = joint
	end
	if condition < 18 then
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "Smoke_" .. slot
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(64, 64, 70))
		smoke.Size = NumberSequence.new(0.6 * scale, 2.4 * scale)
		smoke.Transparency = NumberSequence.new(0.5, 1)
		smoke.Lifetime = NumberRange.new(0.9, 1.6)
		smoke.Speed = NumberRange.new(2, 4)
		smoke.Rate = 5
		smoke.Parent = joint
	end
end

---------------------------------------------------------------- dressing

local function swap(state, slot: string, parts: { BasePart })
	for _, part in state[slot].parts do
		part:Destroy()
	end
	state[slot].parts = parts
end

local function dressSlot(model: Model, state, slot: string, id: string, level: number, look, gold: boolean, urgent: boolean)
	local condition = model:GetAttribute("Wear_" .. slot) or 100
	local step = math.floor((1 - condition / 100) * WEAR_STEPS + 0.5)
	local paint = if gold then "gold" else `{look.primary},{look.secondary},{look.glow}`
	local key = `{id}/{level}/{paint}/{step}`
	state[slot] = state[slot] or { parts = {} }
	local joints = RobotMeshes.SlotJoints[slot]
	damageEffects(model:FindFirstChild(joints[1]) :: BasePart, slot, condition, model:GetAttribute("Scale") or 1)
	if state[slot].key == key then
		return
	end
	state[slot].key = key
	local palette = RobotBuilder.palette(look.primary, look.secondary, look.glow, gold)
	local worn = step / WEAR_STEPS

	task.spawn(function()
		local sides = if slot == "Arms" or slot == "Legs" then { false, true } else { false }
		local sets = {}
		for i, mirrored in sides do
			local entries = Baker.get(`{key}/{mirrored}`, function()
				local pieces = {}
				for _, segment in RobotMeshes.build(slot, id, mirrored, level) do
					for group, mesh in segment.groups do
						-- Glow and glass use the part's own colour, so they stay even and bright.
						local flat = group == "G" or group == "N" or group == "W"
						table.insert(pieces, { group = group, mesh = mesh, colors = if flat then nil else Forge.paint(mesh, palette, worn), tag = segment.joint })
					end
				end
				return pieces
			end, urgent)
			if states[model] ~= state or state[slot].key ~= key then
				return -- replaced while this was being made
			end
			sets[i] = entries or false
		end
		local parts = {}
		for i, mirrored in sides do
			local entries = sets[i]
			if not entries then
				plain(model, slot, id, mirrored, palette, worn, parts)
				continue
			end
			for _, entry in entries do
				local joint = model:FindFirstChild(entry.tag) :: BasePart?
				if joint then
					local offset = CFrame.new()
					if slot == "Weapon" then
						offset = GRIP
					elseif entry.tag:find("^Elbow") or entry.tag:find("^Knee") then
						-- Forearms and shins are modelled from the shoulder and hip.
						offset = RobotBuilder.Joints[entry.tag]:Inverse()
					end
					local tint = nil
					if entry.group == "G" then
						tint = palette.G:Lerp(Color3.new(0.12, 0.12, 0.14), worn * 0.6)
					elseif entry.group == "N" or entry.group == "W" then
						tint = palette[entry.group]
					end
					table.insert(parts, attach(model, slot, entry, joint, offset, tint, gold))
				end
			end
		end
		swap(state, slot, parts)
		Skins.onDressed(model)
	end)
end

local function dressCans(model: Model, state, look)
	local key = table.concat(look.cans, ",")
	state.Cans = state.Cans or { parts = {} }
	if state.Cans.key == key then
		return
	end
	state.Cans.key = key
	task.spawn(function()
		local entries = Baker.get("canister", function()
			local pieces = {}
			local steel = RobotBuilder.palette(1, 1, 1)
			for group, mesh in RobotMeshes.canister() do
				table.insert(pieces, { group = group, mesh = mesh, colors = if group == "G" then nil else Forge.paint(mesh, steel, 0) })
			end
			return pieces
		end)
		if states[model] ~= state or state.Cans.key ~= key then
			return
		end
		local parts = {}
		local torso = model:FindFirstChild("Torso") :: BasePart
		for slot, id in look.cans do
			local color = recipeColor(id)
			if color and entries then
				for _, entry in entries do
					table.insert(parts, attach(model, "Canister", entry, torso, CFrame.new((slot - 2) * 0.8, -1.05, 1.62), if entry.group == "G" then color else nil))
				end
			end
		end
		swap(state, "Cans", parts)
		Skins.onDressed(model)
	end)
end

-- Brings a robot's outside up to date with its attributes. Unchanged parts are left alone.
function Skins.dress(model: Model)
	local look = RobotBuilder.readLook(model)
	if not look then
		return
	end
	for _, name in RobotBuilder.JointOrder do
		if not model:WaitForChild(name, 8) then
			return
		end
	end
	local state = states[model]
	if not state then
		return
	end
	local gold = model:GetAttribute("Gold") == true
	local urgent = model:GetAttribute("FighterId") ~= nil
	for slot, item in look.slots do
		dressSlot(model, state, slot, item.id, item.level, look, gold, urgent)
	end
	dressCans(model, state, look)
end

local function watch(model: Instance)
	if states[model] then
		return
	end
	states[model] = {}
	model:GetAttributeChangedSignal("Look"):Connect(function()
		Skins.dress(model :: Model)
	end)
	-- Several slots usually wear together, so redraw them in one go.
	local pending = false
	for _, slot in Config.Slots do
		model:GetAttributeChangedSignal("Wear_" .. slot):Connect(function()
			if not pending then
				pending = true
				task.delay(0.1, function()
					pending = false
					if states[model] then
						Skins.dress(model :: Model)
					end
				end)
			end
		end)
	end
	model.Destroying:Connect(function()
		states[model] = nil
	end)
	task.spawn(Skins.dress, model)
end

function Skins.start()
	CollectionService:GetInstanceAddedSignal(RobotBuilder.SKIN):Connect(watch)
	for _, model in CollectionService:GetTagged(RobotBuilder.SKIN) do
		watch(model)
	end
end

return Skins
