-- A turning robot inside a ViewportFrame. Drag to spin it.
local RunService = game:GetService("RunService")
local RobotBuilder = require(game:GetService("ReplicatedStorage").Shared.RobotBuilder)
local Kit = require(script.Parent.Kit)

local Preview = {}

function Preview.new(props)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	local view = Kit.make("ViewportFrame", {
		BackgroundColor3 = Color3.fromRGB(120, 176, 240),
		Ambient = Color3.fromRGB(176, 180, 196),
		LightColor = Color3.fromRGB(255, 236, 214),
		LightDirection = Vector3.new(-1, -1.4, 1.2),
		CurrentCamera = camera,
		Active = true,
	}, { Kit.corner(14) })
	for key, value in props do
		view[key] = value
	end
	camera.Parent = view
	local world = Instance.new("WorldModel")
	world.Parent = view

	local model, signature
	local angle, dragging, lastX = 0.5, false, 0
	view.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, lastX = true, input.Position.X
		end
	end)
	view.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			angle += (input.Position.X - lastX) * 0.012
			lastX = input.Position.X
		end
	end)
	view.InputEnded:Connect(function()
		dragging = false
	end)
	local connection = RunService.RenderStepped:Connect(function(dt)
		if not dragging then
			angle += dt * 0.35
		end
		camera.CFrame = CFrame.lookAt(Vector3.new(math.sin(angle) * 17, 3.2, -math.cos(angle) * 17), Vector3.new(0, -0.6, 0))
	end)
	view.Destroying:Connect(function()
		connection:Disconnect()
	end)

	-- Rebuilds only when something visible changed.
	local function show(build)
		local bits = {}
		for slot, id in build.equipped do
			local owned = build.parts[id] or { level = 0, condition = 100 }
			table.insert(bits, `{slot}{id}{owned.level}/{math.floor(owned.condition)}`)
		end
		table.sort(bits)
		table.insert(bits, `{build.paint.primary},{build.paint.secondary},{build.paint.glow}`)
		table.insert(bits, table.concat(build.loadout, ","))
		local new = table.concat(bits, "|")
		if new == signature then
			return
		end
		signature = new
		if model then
			model:Destroy()
		end
		model = RobotBuilder.create(build, "Preview")
		model.Parent = world
	end
	return view, show
end

return Preview
