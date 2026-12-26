--[[
	A small stand-in for the Roblox runtime so the real scripts can run under Lune.
	It covers instances, signals, remotes, DataStores and a virtual clock. It does NOT simulate
	physics or rendering, so it finds logic and wiring errors, not feel or visuals.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Mock = {}

---------------------------------------------------------------- virtual scheduler
local clock = 0
local queue = {}
Mock.errors = {}

local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		table.insert(Mock.errors, tostring(err) .. "\n" .. debug.traceback(co))
	end
end
local function schedule(seconds, co, ...)
	table.insert(queue, { at = clock + seconds, co = co, args = table.pack(...) })
end
local function toThread(f)
	return type(f) == "thread" and f or coroutine.create(f)
end
local cancelled = {}
local task = {
	wait = function(seconds)
		local start = clock
		schedule(math.max(seconds or 0, 1 / 60), coroutine.running())
		coroutine.yield()
		return clock - start
	end,
	spawn = function(f, ...)
		local co = toThread(f)
		resume(co, ...)
		return co
	end,
	defer = function(f, ...)
		local co = toThread(f)
		schedule(0, co, ...)
		return co
	end,
	delay = function(seconds, f, ...)
		local co = toThread(f)
		schedule(seconds, co, ...)
		return co
	end,
	cancel = function(co)
		cancelled[co] = true
	end,
}
Mock.task = task

---------------------------------------------------------------- signals
local function newSignal()
	local signal = { handlers = {} }
	function signal:Connect(f)
		local c = { Connected = true }
		function c.Disconnect()
			c.Connected = false
			local i = table.find(signal.handlers, c)
			if i then
				table.remove(signal.handlers, i)
			end
		end
		c.f = f
		table.insert(signal.handlers, c)
		return c
	end
	function signal:Once(f)
		local c
		c = signal:Connect(function(...)
			c.Disconnect()
			f(...)
		end)
		return c
	end
	function signal:Wait()
		local co = coroutine.running()
		signal:Once(function(...)
			schedule(0, co, ...)
		end)
		return coroutine.yield()
	end
	function signal:Fire(...)
		for _, c in table.clone(signal.handlers) do
			task.spawn(c.f, ...)
		end
	end
	return signal
end

---------------------------------------------------------------- instances
local SIGNALS = {}
for _, n in { "Touched", "ChildAdded", "ChildRemoved", "DescendantAdded", "AncestryChanged", "Destroying", "Changed", "PlayerAdded", "PlayerRemoving", "CharacterAdded", "Heartbeat", "RenderStepped", "Stepped", "PreSimulation", "PreRender", "Activated", "MouseEnter", "MouseLeave", "MouseButton1Down", "MouseButton1Up", "InputBegan", "InputEnded", "InputChanged", "OnServerEvent", "OnClientEvent", "Triggered", "MouseClick", "Died", "LastInputTypeChanged", "FocusLost" } do
	SIGNALS[n] = true
end
local BASEPART = { Part = true, WedgePart = true, MeshPart = true, CornerWedgePart = true, UnionOperation = true, SpawnLocation = true }
local ANCESTRY = {
	GuiObject = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true, ScrollingFrame = true, ViewportFrame = true, CanvasGroup = true, TextBox = true },
	GuiButton = { TextButton = true, ImageButton = true },
	PVInstance = { Part = true, WedgePart = true, UnionOperation = true, SpawnLocation = true, Model = true },
	Constraint = { AlignOrientation = true, LinearVelocity = true },
}
local V3, V2, CF, C3, UD2 = roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.Color3, roblox.UDim2

-- Checks assignments against Roblox's real API, so typos and wrong value types fail here.
local database = roblox.getReflectionDatabase()
-- Reading the database is slow, so each class is flattened once into { [property] = datatype }.
local datatypes = {}
local function propertiesOf(class)
	if datatypes[class] == nil then
		local found = false
		local c = database:FindClass(class)
		if c then
			found = {}
			while c do
				for name, property in c.Properties do
					found[name] = found[name] or tostring(property.Datatype)
				end
				c = c.Superclass and database:FindClass(c.Superclass)
			end
		end
		datatypes[class] = found
	end
	return datatypes[class]
end
Mock.unknownProps = {}
local function checkProperty(class, key, value)
	local known = propertiesOf(class)
	if key == "OnServerInvoke" or not known then
		return
	end
	local want = known[key]
	if not want then
		error(`{class} has no property {key}`, 4)
	end
	local got = typeof(value)
	if value == nil or type(value) == "table" then
		return
	end
	if tostring(want):find("^Enum") then
		assert(got == "EnumItem" and tostring(value):find(tostring(want):gsub("^Enum%.", ""), 1, true), `{class}.{key} wants {want}, got {value}`)
	elseif got == "number" or got == "string" or got == "boolean" then
		local ok = (got == "number" and (want:find("[Ii]nt") or want:find("[Ff]loat") or want:find("double") or want:find("Number"))) or (got == "string" and (want:find("String") or want:find("Content"))) or (got == "boolean" and want:find("Bool"))
		assert(ok, `{class}.{key} wants {want}, got {got}`)
	elseif got ~= "EnumItem" then
		assert(tostring(want):find(got, 1, true), `{class}.{key} wants {want}, got {got}`)
	else
		error(`{class}.{key} wants {want}, got {value}`)
	end
end

local meta, methods = {}, {}
local raw = setmetatable({}, { __mode = "k" })
local function isInstance(v)
	return raw[v] ~= nil
end
local tags = {}
Mock.tagSignals = {}

local function create(class, name)
	local self = {}
	raw[self] = { ClassName = class, Name = name or class, props = {}, children = {}, signals = {}, attributes = {}, changed = {} }
	local p = raw[self].props
	if BASEPART[class] then
		p.Size, p.CFrame, p.AssemblyLinearVelocity = V3.new(4, 1, 2), CF.new(), V3.zero
		p.Color, p.Transparency = C3.new(1, 1, 1), 0
		p.AssemblyMass, p.AssemblyAngularVelocity, p.Anchored = 10, V3.zero, false
	elseif class == "Humanoid" then
		p.WalkSpeed, p.Health, p.MaxHealth, p.MoveDirection = 16, 100, 100, V3.zero
		p.CameraOffset = V3.zero
	elseif class == "Camera" then
		p.ViewportSize, p.CFrame, p.FieldOfView = V2.new(1280, 720), CF.new(), 70
	elseif ANCESTRY.GuiObject[class] then
		p.AbsoluteSize, p.AbsolutePosition, p.Size, p.Visible = V2.new(200, 100), V2.zero, UD2.new(), true
	elseif class == "Motor6D" or class == "Weld" then
		p.C0, p.C1 = CF.new(), CF.new()
	end
	return setmetatable(self, meta)
end

local function parentTo(self, parent)
	local d = raw[self]
	if d.Parent then
		local siblings = raw[d.Parent].children
		local i = table.find(siblings, self)
		if i then
			table.remove(siblings, i)
		end
	end
	d.Parent = parent
	if parent then
		assert(isInstance(parent), "Parent must be an Instance")
		table.insert(raw[parent].children, self)
		local s = raw[parent].signals.ChildAdded
		if s then
			s:Fire(self)
		end
	end
end

function meta.__index(self, key)
	local d = raw[self]
	if key == "ClassName" or key == "Name" or key == "Parent" then
		return d[key]
	elseif methods[key] then
		return methods[key]
	elseif SIGNALS[key] then
		d.signals[key] = d.signals[key] or newSignal()
		return d.signals[key]
	elseif d.props[key] ~= nil then
		return d.props[key]
	elseif key == "Position" and d.props.CFrame then
		return d.props.CFrame.Position
	end
	for _, child in d.children do
		if raw[child].Name == key then
			return child
		end
	end
	return nil
end
function meta.__newindex(self, key, value)
	local d = raw[self]
	if key == "Parent" then
		return parentTo(self, value)
	elseif key == "Name" then
		d.Name = value
		return
	elseif key == "Position" and BASEPART[d.ClassName] then
		d.props.CFrame = CF.new(value) * (d.props.CFrame - d.props.CFrame.Position)
		return
	end
	assert(not SIGNALS[key], "cannot assign event " .. key)
	if key == "WorldPivot" then
		d.props.pivot = value
	end
	checkProperty(d.ClassName, key, value)
	d.props[key] = value
	if d.changed[key] then
		d.changed[key]:Fire()
	end
	if key == "Character" and d.signals.CharacterAdded and value then
		d.signals.CharacterAdded:Fire(value)
	elseif key == "Health" and value <= 0 and d.signals.Died then
		d.signals.Died:Fire()
	end
end
meta.__tostring = function(self)
	return raw[self].Name
end

function methods.IsA(self, class)
	local c = raw[self].ClassName
	return c == class or class == "Instance" or (class == "BasePart" and BASEPART[c] == true) or (ANCESTRY[class] ~= nil and ANCESTRY[class][c] == true)
end
function methods.GetChildren(self)
	return table.clone(raw[self].children)
end
function methods.GetDescendants(self)
	local out = {}
	local function walk(x)
		for _, c in raw[x].children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function methods.FindFirstChild(self, name, deep)
	for _, c in deep and self:GetDescendants() or raw[self].children do
		if raw[c].Name == name then
			return c
		end
	end
	return nil
end
function methods.FindFirstChildOfClass(self, class)
	for _, c in raw[self].children do
		if raw[c].ClassName == class then
			return c
		end
	end
	return nil
end
methods.FindFirstChildWhichIsA = function(self, class)
	for _, c in raw[self].children do
		if c:IsA(class) then
			return c
		end
	end
	return nil
end
function methods.WaitForChild(self, name, timeout)
	local start = clock
	while true do
		local c = self:FindFirstChild(name)
		if c then
			return c
		end
		if clock - start > (timeout or 30) then
			if timeout then
				return nil
			end
			error("WaitForChild timed out: " .. name, 2)
		end
		task.wait()
	end
end
function methods.IsDescendantOf(self, other)
	local p = raw[self].Parent
	while p do
		if p == other then
			return true
		end
		p = raw[p].Parent
	end
	return false
end
function methods.Destroy(self)
	for _, c in table.clone(raw[self].children) do
		c:Destroy()
	end
	for _, list in tags do
		list[self] = nil
	end
	if raw[self].signals.Destroying then
		raw[self].signals.Destroying:Fire()
	end
	parentTo(self, nil)
	raw[self].destroyed = true
end
function methods.ClearAllChildren(self)
	for _, c in table.clone(raw[self].children) do
		c:Destroy()
	end
end
function methods.SetAttribute(self, k, v)
	raw[self].attributes[k] = v
	local s = raw[self].changed["@" .. k]
	if s then
		s:Fire()
	end
end
function methods.GetAttribute(self, k)
	return raw[self].attributes[k]
end
function methods.GetAttributeChangedSignal(self, k)
	raw[self].changed["@" .. k] = raw[self].changed["@" .. k] or newSignal()
	return raw[self].changed["@" .. k]
end
function methods.GetPropertyChangedSignal(self, k)
	raw[self].changed[k] = raw[self].changed[k] or newSignal()
	return raw[self].changed[k]
end
function methods.Clone(self)
	local d = raw[self]
	local c = create(d.ClassName, d.Name)
	raw[c].props = table.clone(d.props)
	raw[c].attributes = table.clone(d.attributes)
	for _, child in d.children do
		child:Clone().Parent = c
	end
	return c
end
function methods.PivotTo(self, cf)
	local d = raw[self]
	if d.ClassName == "Model" then
		local delta = cf * self:GetPivot():Inverse()
		for _, x in self:GetDescendants() do
			if x:IsA("BasePart") then
				x.CFrame = delta * x.CFrame
			end
		end
		d.props.pivot = cf
	else
		d.props.CFrame = cf
	end
end
function methods.GetPivot(self)
	local d = raw[self]
	if d.ClassName == "Model" then
		return d.props.PrimaryPart and d.props.PrimaryPart.CFrame or d.props.pivot or CF.new()
	end
	return d.props.CFrame
end
-- Carving returns a stand-in of the same size; the shape itself is not simulated.
local function carve(self, others)
	assert(BASEPART[raw[self].ClassName] and #others > 0, "carving needs parts")
	task.wait(0.01)
	local result = create("UnionOperation", "Union")
	result.Size, result.CFrame = self.Size, self.CFrame
	return result
end
methods.SubtractAsync, methods.UnionAsync = carve, carve
function methods.Move(self, dir)
	raw[self].props.MoveDirection = dir
end
function methods.Play(self)
	local play = raw[self].props.PlayTween
	if play then
		play()
	end
end
methods.ApplyImpulseAtPosition = function(self, impulse)
	assert(impulse == impulse, "impulse is not a number")
	self.AssemblyLinearVelocity += impulse / self.AssemblyMass
end
for _, n in { "ApplyImpulse", "ApplyAngularImpulse", "SetNetworkOwner", "Stop", "Emit", "BreakJoints", "Cancel", "ChangeState", "SetStateEnabled", "CaptureFocus" } do
	methods[n] = function() end
end

-- Tags work through the instance and through CollectionService (see the service below).
local function tagged(self, tag)
	tags[tag] = tags[tag] or {}
	tags[tag][self] = true
	if Mock.tagSignals[tag] then
		Mock.tagSignals[tag]:Fire(self)
	end
end
function methods.AddTag(self, a, b)
	if b then
		tagged(a, b)
	else
		tagged(self, a)
	end
end
function methods.HasTag(self, a, b)
	local x, tag = if b then a else self, b or a
	return tags[tag] ~= nil and tags[tag][x] == true
end

---------------------------------------------------------------- meshes from code

-- Enum items that Lune's copy of the API does not know yet.
local NEW_ENUMS = {
	MeshAttribute = { "Vertex", "Normal", "UV", "Color", "Face" },
	CreateContentResult = { "Success", "Failed" },
	LightingStyle = { "Realistic", "Soft" },
	BulkMoveMode = { "FireAllEvents", "FireCFrameChanged" },
}
local newEnums = {}
for name, items in NEW_ENUMS do
	newEnums[name] = {}
	for _, item in items do
		newEnums[name][item] = { Name = item, EnumType = name }
	end
end
local EnumMock = setmetatable({}, {
	__index = function(_, key)
		return newEnums[key] or roblox.Enum[key]
	end,
})

-- Follows the documented limits, so geometry that Roblox would refuse fails here too.
local MAX_VERTICES, MAX_FACES, MAX_OPEN = 60000, 20000, 8
Mock.openMeshes, Mock.bakedTriangles = 0, 0
local function editableMesh()
	Mock.openMeshes += 1
	local mesh = { values = {}, kinds = {}, faces = {}, vertices = 0 }
	local WANT = { Vertex = "Vector3", Normal = "Vector3", UV = "Vector2", Color = "Color3" }
	function mesh:BatchAdd(attribute, data, alphas)
		assert(not mesh.gone, "mesh was destroyed")
		local kind, ids = attribute.Name, table.create(#data)
		if kind == "Color" then
			assert(alphas and #alphas == #data, "colours need one alpha each")
		end
		for i, value in data do
			local id = #mesh.kinds + 1
			mesh.kinds[id] = kind
			if kind == "Face" then
				assert(#value == 3 and value[1] ~= value[2] and value[2] ~= value[3] and value[1] ~= value[3], "a face needs three different vertices")
				for _, v in value do
					assert(mesh.kinds[v] == "Vertex", "faces are made of vertices")
				end
				table.insert(mesh.faces, id)
				mesh.values[id] = { v = value }
			else
				assert(typeof(value) == WANT[kind], `{kind} wants {WANT[kind]}`)
				if kind ~= "Color" then
					assert(value.Magnitude == value.Magnitude and value.Magnitude < 1e5, `bad {kind}`)
				end
				mesh.vertices += if kind == "Vertex" then 1 else 0
				mesh.values[id] = value
			end
			ids[i] = id
		end
		assert(mesh.vertices <= MAX_VERTICES and #mesh.faces <= MAX_FACES, `mesh too big: {mesh.vertices} vertices, {#mesh.faces} faces`)
		return ids
	end
	function mesh:BatchSetFaceAttributes(ids, corners)
		assert(#ids == #corners, "one entry per face")
		local kind = mesh.kinds[corners[1][1]]
		for i, id in ids do
			for _, c in corners[i] do
				assert(mesh.kinds[c] == kind, "mixed attributes")
			end
			mesh.values[id][kind] = corners[i]
		end
	end
	function mesh:Destroy()
		if not mesh.gone then
			mesh.gone = true
			Mock.openMeshes -= 1
		end
	end
	return mesh
end
local function meshPart(content)
	local mesh = content.mesh
	local low, high = V3.one * math.huge, V3.one * -math.huge
	for id, kind in mesh.kinds do
		if kind == "Vertex" then
			low, high = low:Min(mesh.values[id]), high:Max(mesh.values[id])
		end
	end
	Mock.bakedTriangles += #mesh.faces
	local part = create("MeshPart")
	part.Size = high - low
	assert(((high + low) / 2).Magnitude < 1e-3, "meshes must be centred, or the part would shift")
	raw[part].props.mesh = mesh
	return part
end

---------------------------------------------------------------- source files
-- Every file is read once per run. Lune 0.8.9 now and then hangs on file reads made late in a
-- run, and each world would otherwise read all of src/ again.
local disk = {}
for _, name in { "readDir", "isDir", "readFile" } do
	local seen = {}
	disk[name] = function(path)
		if seen[path] == nil then
			seen[path] = fs[name](path)
		end
		return seen[path]
	end
end

---------------------------------------------------------------- services
local function randomLibrary()
	local R = {}
	R.__index = R
	function R.new(seed)
		return setmetatable({ s = (seed or os.clock() * 1000) % 2147483647 // 1 + 1 }, R)
	end
	function R:raw()
		self.s = (self.s * 48271) % 2147483647
		return self.s / 2147483647
	end
	function R:NextNumber(a, b)
		self:raw()
		local x = self:raw()
		return a and a + (b - a) * x or x
	end
	function R:NextInteger(a, b)
		assert(a <= b, "NextInteger: empty range")
		return math.min(b, a + math.floor(self:NextNumber() * (b - a + 1)))
	end
	return R
end

-- One world per call: its own game tree, shared by the "server" and all "clients".
function Mock.world(options)
	options = options or {}
	local world = { datastore = options.datastore or {}, kicked = {} }
	local services = {}
	local game = create("DataModel", "game")
	world.game = game

	local function service(name)
		if not services[name] then
			services[name] = create(name, name)
			services[name].Parent = game
		end
		return services[name]
	end
	raw[game].props.GetService = function(_, name)
		return service(name)
	end
	raw[game].props.JobId = options.jobId or "job-1"
	raw[game].props.GameId = 1
	raw[game].props.PlaceId = 1
	world.closers = {}
	raw[game].props.BindToClose = function(_, f)
		table.insert(world.closers, f)
	end
	local function prop(name, props)
		for k, v in props do
			raw[service(name)].props[k] = v
		end
	end

	local players = {}
	prop("Players", {
		GetPlayers = function()
			return table.clone(players)
		end,
		GetPlayerByUserId = function(_, id)
			for _, p in players do
				if p.UserId == id then
					return p
				end
			end
			return nil
		end,
		GetNameFromUserIdAsync = function(_, id)
			return "User" .. id
		end,
	})
	prop("RunService", {
		IsStudio = function()
			return options.studio or false
		end,
		IsClient = function()
			return true
		end,
		IsServer = function()
			return true
		end,
		BindToRenderStep = function(_, _, _, f)
			service("RunService").RenderStepped:Connect(f)
		end,
		UnbindFromRenderStep = function() end,
	})
	prop("HttpService", {
		GenerateGUID = function()
			return tostring(math.random(1e9))
		end,
	})
	prop("CollectionService", {
		RemoveTag = function(_, x, tag)
			if tags[tag] then
				tags[tag][x] = nil
			end
		end,
		GetTagged = function(_, tag)
			local out = {}
			for x in tags[tag] or {} do
				table.insert(out, x)
			end
			return out
		end,
		GetInstanceAddedSignal = function(_, tag)
			Mock.tagSignals[tag] = Mock.tagSignals[tag] or newSignal()
			return Mock.tagSignals[tag]
		end,
		GetInstanceRemovedSignal = function()
			return newSignal()
		end,
	})
	-- options.noMeshes acts like a published game without "Allow Mesh / Image APIs".
	prop("AssetService", {
		CreateEditableMesh = function()
			assert(not options.noMeshes, "mesh APIs are not allowed here")
			return if Mock.openMeshes < MAX_OPEN then editableMesh() else nil
		end,
		CreateDataModelContentAsync = function(_, content)
			task.wait(0)
			return newEnums.CreateContentResult.Success, content
		end,
		CreateMeshPartAsync = function(_, content)
			return meshPart(content)
		end,
	})
	prop("PhysicsService", { RegisterCollisionGroup = function() end, CollisionGroupSetCollidable = function() end })
	prop("TweenService", {
		Create = function(_, x, _, goal)
			local tween = create("Tween")
			raw[tween].props.Completed = newSignal()
			raw[tween].props.PlayTween = function()
				for k, v in goal do
					x[k] = v
				end
			end
			return tween
		end,
	})
	prop("Debris", {
		AddItem = function(_, x, seconds)
			task.delay(seconds or 10, function()
				if not raw[x].destroyed then
					x:Destroy()
				end
			end)
		end,
	})
	prop("UserInputService", {
		TouchEnabled = options.touch or false,
		KeyboardEnabled = true,
		GetMouseLocation = function()
			return V2.new(640, 360)
		end,
		GetLastInputType = function()
			return roblox.Enum.UserInputType.Keyboard
		end,
	})
	prop("StarterGui", { SetCore = function() end, SetCoreGuiEnabled = function() end })
	prop("GuiService", { GetGuiInset = function()
		return V2.new(0, 36), V2.zero
	end })
	prop("ContextActionService", { BindAction = function() end, UnbindAction = function() end })

	local function copy(v)
		if type(v) ~= "table" or isInstance(v) then
			return v
		end
		local t = {}
		for k, x in v do
			assert(type(k) == "string" or type(k) == "number", "bad key type in stored or sent data")
			t[k] = copy(x)
		end
		return t
	end
	Mock.copy = copy
	local function store(name)
		world.datastore[name] = world.datastore[name] or {}
		local data = world.datastore[name]
		local function check()
			if world.datastoreDown then
				error("DataStore unavailable")
			end
			task.wait(0.05)
		end
		return {
			UpdateAsync = function(_, key, f)
				check()
				local new = f(copy(data[key]))
				if new ~= nil then
					data[key] = copy(new)
				end
				return copy(new)
			end,
			GetAsync = function(_, key)
				check()
				return copy(data[key])
			end,
			SetAsync = function(_, key, v)
				check()
				data[key] = copy(v)
			end,
			GetSortedAsync = function(_, ascending, size)
				check()
				local rows = {}
				for k, v in data do
					table.insert(rows, { key = k, value = v })
				end
				table.sort(rows, function(a, b)
					return a.value > b.value
				end)
				return {
					GetCurrentPage = function()
						return rows
					end,
				}
			end,
		}
	end
	prop("DataStoreService", {
		GetDataStore = function(_, name)
			return store(name)
		end,
		GetOrderedDataStore = function(_, name)
			return store("ordered:" .. name)
		end,
	})

	local workspace = service("Workspace")
	raw[game].props.Workspace = workspace
	raw[workspace].props.Raycast = function()
		return nil
	end
	raw[workspace].props.GetServerTimeNow = function()
		return os.time()
	end
	raw[workspace].props.BulkMoveTo = function(_, parts, frames)
		assert(#parts == #frames, "one frame per part")
		for i, part in parts do
			part.CFrame = frames[i]
		end
	end
	raw[workspace].props.Gravity = 196.2
	local camera = create("Camera", "Camera")
	raw[camera].props.ViewportPointToRay = function()
		return { Origin = V3.zero, Direction = V3.new(0, 0, -1) }
	end
	camera.Parent = workspace
	raw[workspace].props.CurrentCamera = camera
	local terrain = create("Terrain", "Terrain")
	for _, n in { "FillBlock", "FillBall", "FillCylinder", "SetMaterialColor" } do
		raw[terrain].props[n] = function(_, ...)
			for i = 1, select("#", ...) do
				assert(select(i, ...) ~= nil, "missing terrain argument")
			end
		end
	end
	terrain.Parent = workspace
	raw[workspace].props.Terrain = terrain

	-- Loads src/ into the tree exactly the way default.project.json maps it.
	local function loadTree(path, parent)
		for _, entry in disk.readDir(path) do
			local full = path .. "/" .. entry
			if disk.isDir(full) then
				local folder = create("Folder", entry)
				folder.Parent = parent
				loadTree(full, folder)
			else
				local name = entry:gsub("%.luau$", "")
				local class = "ModuleScript"
				if name:match("%.server$") then
					class, name = "Script", name:gsub("%.server$", "")
				elseif name:match("%.client$") then
					class, name = "LocalScript", name:gsub("%.client$", "")
				end
				local s = create(class, name)
				raw[s].source, raw[s].path = disk.readFile(full), full
				s.Parent = parent
			end
		end
	end
	local function folder(name, parent, path)
		local f = create("Folder", name)
		f.Parent = parent
		loadTree(path, f)
		return f
	end
	folder("Shared", service("ReplicatedStorage"), "src/shared")
	world.server = folder("Server", service("ServerScriptService"), "src/server")

	function world.loadClient(container)
		return folder("Client", container, "src/client")
	end

	-- A separate module cache per VM, like the real server and client.
	function world.vm(localPlayer)
		local cache = {}
		local vm = {}
		local env = {}
		local function run(script)
			local fenv = setmetatable({ script = script }, { __index = env })
			local chunk = luau.load(raw[script].source, { debugName = raw[script].path, environment = fenv, injectGlobals = false })
			return chunk()
		end
		vm.run = run
		for _, n in { "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Enum", "BrickColor", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint", "Ray", "Rect", "Font", "PhysicalProperties" } do
			env[n] = roblox[n]
		end
		for n, v in { math = math, string = string, table = table, coroutine = coroutine, bit32 = bit32, utf8 = utf8, buffer = buffer, debug = debug, pairs = pairs, ipairs = ipairs, next = next, pcall = pcall, xpcall = xpcall, error = error, assert = assert, tostring = tostring, tonumber = tonumber, type = type, select = select, setmetatable = setmetatable, getmetatable = getmetatable, rawget = rawget, rawset = rawset, print = print, unpack = unpack } do
			env[n] = v
		end
		env.Enum = EnumMock
		env.Content = { fromObject = function(mesh)
			return { mesh = mesh }
		end }
		env.TweenInfo = { new = function(...)
			return { ... }
		end }
		env.RaycastParams = { new = function()
			return {}
		end }
		env.OverlapParams = env.RaycastParams
		env.Random = randomLibrary()
		env.task = task
		env.game = game
		env.workspace = workspace
		env.Instance = { new = function(class, parent)
			local x = create(class)
			if parent then
				x.Parent = parent
			end
			return x
		end }
		env.typeof = function(v)
			return if isInstance(v) then "Instance" else typeof(v)
		end
		env.warn = function(...)
			if options.verbose then
				print("[warn]", ...)
			end
			world.warnings = (world.warnings or 0) + 1
		end
		env.os = setmetatable({
			clock = function()
				return clock
			end,
			time = function()
				return math.floor((options.now or 1_800_000_000) + clock)
			end,
		}, { __index = os })
		env.tick = env.os.clock
		env.UserSettings = function()
			return { GetService = function()
				return {}
			end }
		end
		env.require = function(module)
			assert(isInstance(module), "require expects a ModuleScript")
			if cache[module] == nil then
				local result = run(module)
				assert(result ~= nil, tostring(module) .. " did not return a value")
				cache[module] = result
			end
			return cache[module]
		end
		env.game = if localPlayer
			then setmetatable({}, {
				__index = function(_, k)
					if k == "GetService" then
						return function(_, name)
							if name == "Players" then
								return setmetatable({}, { __index = function(_, key)
									local v = if key == "LocalPlayer" then localPlayer else service("Players")[key]
									return v
								end })
							end
							return service(name)
						end
					end
					return game[k]
				end,
			})
			else game
		vm.require = env.require
		vm.env = env
		return vm
	end

	-- Remotes: created by the server through Instance.new; give them behaviour here.
	function methods.FireServer(self, ...)
		self.OnServerEvent:Fire(world.sender, table.unpack(copy({ ... })))
	end
	function methods.FireClient(self, player, ...)
		world.sent = world.sent or {}
		local args = copy({ ... })
		table.insert(world.sent, { player = player, args = args })
		if world.clients and world.clients[player] then
			self.OnClientEvent:Fire(table.unpack(args))
		end
	end
	function methods.InvokeServer(self, ...)
		return raw[self].props.OnServerInvoke(world.sender, table.unpack(copy({ ... })))
	end

	function world.join(userId)
		local p = create("Player", "User" .. userId)
		raw[p].props.UserId = userId
		raw[p].props.DisplayName = "User" .. userId
		raw[p].props.Kick = function(_, reason)
			world.kicked[userId] = reason
			world.leave(p)
		end
		-- A bare-bones avatar, loaded after a short delay like the real one.
		raw[p].props.LoadCharacterAsync = function(self)
			task.wait(0.2)
			if not raw[self].Parent then
				error("player left")
			end
			local old = raw[self].props.Character
			if old and not raw[old].destroyed then
				old:Destroy()
			end
			local avatar = create("Model", raw[self].Name)
			local root = create("Part", "HumanoidRootPart")
			root.Parent = avatar
			create("Humanoid", "Humanoid").Parent = avatar
			raw[avatar].props.PrimaryPart = root
			avatar.Parent = workspace
			self.Character = avatar
		end
		create("PlayerGui", "PlayerGui").Parent = p
		create("Folder", "PlayerScripts").Parent = p
		p.Parent = service("Players")
		table.insert(players, p)
		service("Players").PlayerAdded:Fire(p)
		return p
	end
	function world.leave(p)
		local i = table.find(players, p)
		if i then
			table.remove(players, i)
			service("Players").PlayerRemoving:Fire(p)
			raw[p].Parent = nil
		end
	end
	function world.raw(x)
		return raw[x]
	end
	-- Runs virtual time forward, firing frame events 30 times per second.
	-- Calls something that may wait (like a remote function) and runs the clock until it returns.
	function world.call(f, ...)
		local result
		local args = table.pack(...)
		Mock.task.spawn(function()
			result = table.pack(f(table.unpack(args, 1, args.n)))
		end)
		local start, errors = clock, #Mock.errors
		while not result do
			assert(#Mock.errors == errors, Mock.errors[#Mock.errors])
			assert(clock - start < 30, "call never returned")
			world.advance(1 / 30)
		end
		return table.unpack(result, 1, result.n)
	end
	function world.advance(seconds, onFrame)
		local stop = clock + seconds
		local run = service("RunService")
		while clock < stop do
			clock += 1 / 30
			if onFrame then
				onFrame()
			end
			run.Heartbeat:Fire(1 / 30)
			run.PreSimulation:Fire(1 / 30)
			run.RenderStepped:Fire(1 / 30)
			local due = {}
			for i = #queue, 1, -1 do
				if queue[i].at <= clock then
					table.insert(due, table.remove(queue, i))
				end
			end
			table.sort(due, function(a, b)
				return a.at < b.at
			end)
			for _, job in due do
				if not cancelled[job.co] and coroutine.status(job.co) == "suspended" then
					resume(job.co, table.unpack(job.args, 1, job.args.n))
				end
			end
		end
	end
	return world
end

return Mock
