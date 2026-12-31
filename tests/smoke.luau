-- Runs the real client and server code against a stand-in Roblox so errors show up without Studio.
-- It checks properties and game flow, not physics or looks.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local function signal()
	local handlers = {}
	return {
		Connect = function(_, handler)
			table.insert(handlers, handler)
		end,
		Fire = function(_, ...)
			for _, handler in handlers do
				handler(...)
			end
		end,
	}
end

local EVENTS = {
	Activated = true,
	InputBegan = true,
	Changed = true,
	OnServerEvent = true,
	OnClientEvent = true,
	MouseEnter = true,
	MouseLeave = true,
	SelectionGained = true,
	SelectionLost = true,
}
local wrap

local localPlayer = nil

-- Remote events copy their tables, as the real ones do.
local function copy(value)
	if type(value) ~= "table" then
		return value
	end
	local made = {}
	for key, item in value do
		made[key] = copy(item)
	end
	return made
end

local function copies(...)
	local list = table.pack(...)
	for i = 1, list.n do
		list[i] = copy(list[i])
	end
	return table.unpack(list, 1, list.n)
end

local function new(className: string)
	return wrap(roblox.Instance.new(className), className)
end

function wrap(real, className)
	local values, children, events, attributes = {}, {}, {}, {}
	local self = {}
	local methods = {
		Play = function() end,
		Stop = function() end,
		SetAttribute = function(_, name, value)
			attributes[name] = value
		end,
		GetAttribute = function(_, name)
			return attributes[name]
		end,
		PivotTo = function(_, cframe)
			values.pivot = cframe
		end,
		GetPivot = function()
			return values.pivot or roblox.CFrame.identity
		end,
		Destroy = function()
			self.Parent = nil
		end,
		GetChildren = function()
			return table.clone(children)
		end,
		ClearAllChildren = function()
			table.clear(children)
		end,
		Clone = function()
			local made = new(className)
			made.Name = self.Name
			if className == "Part" or className == "MeshPart" then
				made.CFrame, made.Size = self.CFrame, self.Size
			end
			for _, child in children do
				child:Clone().Parent = made
			end
			return made
		end,
		IsA = function(_, kind)
			return kind == className
				or (kind == "BasePart" and (className == "Part" or className == "MeshPart"))
		end,
		GetDescendants = function()
			local list = {}
			for _, child in children do
				table.insert(list, child)
				for _, inner in child:GetDescendants() do
					table.insert(list, inner)
				end
			end
			return list
		end,
		ScaleTo = function() end,
		FindFirstChild = function(_, name)
			for _, child in children do
				if child.Name == name then
					return child
				end
			end
			return nil
		end,
		FindFirstChildOfClass = function(_, kind)
			for _, child in children do
				if child.ClassName == kind then
					return child
				end
			end
			return nil
		end,
		WaitForChild = function(_, name)
			for _, child in children do
				if child.Name == name then
					return child
				end
			end
			return new(name)
		end,
		FireServer = function(_, ...)
			self.OnServerEvent:Fire(localPlayer, copies(...))
		end,
		FireClient = function(_, player, ...)
			assert(player == localPlayer)
			self.OnClientEvent:Fire(copies(...))
		end,
		children = function()
			return children
		end,
	}
	return setmetatable(self, {
		__index = function(_, key)
			if methods[key] then
				return methods[key]
			elseif EVENTS[key] then
				events[key] = events[key] or signal()
				return events[key]
			elseif key == "Parent" or key == "PrimaryPart" then
				return values[key]
			elseif key == "ClassName" then
				return className
			end
			if key == "ViewportSize" then
				return roblox.Vector2.new(1920, 1080)
			elseif key == "Position" and className == "Part" then
				return (real :: any).CFrame.Position
			elseif key == "AssemblyLinearVelocity" then
				return values.velocity or roblox.Vector3.zero
			end
			return (real :: any)[key]
		end,
		__newindex = function(_, key, value)
			if key == "Parent" then
				local old = values.Parent
				if old then
					local at = table.find(old.children(), self)
					if at then
						table.remove(old.children(), at)
					end
				end
				values.Parent = value
				if value then
					table.insert(value.children(), self)
				end
			elseif key == "PrimaryPart" then
				values[key] = value
			elseif key == "Position" and className == "Part" then
				(real :: any).CFrame = roblox.CFrame.new(value)
			elseif key == "AssemblyLinearVelocity" then
				values.velocity = value
			elseif key == "AssemblyAngularVelocity" then
				return
			else
				(real :: any)[key] = value -- errors on a bad property name or type
			end
		end,
	})
end

-- Services
local keys = {}
local preSimulation, renderStep = signal(), nil
local players = new("Folder")
local saved = { coins = 1000 } -- the stand-in data store, with coins from "before"
local heartbeat = signal()
local playerGui = nil
local services = {
	RunService = {
		Heartbeat = heartbeat,
		PreSimulation = preSimulation,
		BindToRenderStep = function(_, _, _, callback)
			renderStep = callback
		end,
	},
	UserInputService = {
		InputBegan = signal(),
		PreferredInput = roblox.Enum.UserInputType.Keyboard,
		GamepadEnabled = false,
		GetMouseLocation = function()
			return roblox.Vector2.new(400, 300)
		end,
		GetFocusedTextBox = function()
			return nil
		end,
		IsKeyDown = function(_, key)
			return keys[key.Name] == true
		end,
		IsGamepadButtonDown = function()
			return false
		end,
		GetGamepadConnected = function()
			return false
		end,
	},
	Lighting = new("Lighting"),
	Players = {
		PlayerRemoving = signal(),
		GetPlayers = function()
			return {}
		end,
		LocalPlayer = {
			UserId = 7,
			Name = "tester",
			WaitForChild = function()
				playerGui = players
				return players
			end,
		},
	},
	GuiService = { MenuOpened = signal() },
	SoundService = new("Folder"),
	AssetService = {
		CreateEditableMesh = function()
			local count = 0
			local function id()
				count += 1
				return count
			end
			local function nothing() end
			return {
				AddVertex = id,
				AddNormal = id,
				AddColor = id,
				AddTriangle = id,
				SetFaceNormals = nothing,
				SetFaceColors = nothing,
				Destroy = nothing,
			}
		end,
		CreateDataModelContentAsync = function(_, content)
			return "Success", content
		end,
		CreateMeshPartAsync = function()
			return new("MeshPart")
		end,
	},
	DataStoreService = {
		GetDataStore = function()
			return {
				GetAsync = function()
					return saved
				end,
				SetAsync = function(_, _, data)
					saved = copy(data)
				end,
			}
		end,
	},
}

local modules = {}
local environment

local function load(path: string, script)
	if modules[path] == nil then
		local env = table.clone(environment)
		env.script = script
		modules[path] = luau.load(fs.readFile(path), { debugName = path, environment = env })()
	end
	return modules[path]
end

local function node(name: string, parent)
	local made = { Name = name, Parent = parent }
	function made.WaitForChild(self, child)
		return node(child, self)
	end
	return setmetatable(made, {
		__index = function(self, child)
			return node(child, self)
		end,
	})
end
local shared = node("shared")
local client = node("client")
local stored = {} -- what the server puts in ReplicatedStorage
-- Stand-ins for the uploaded candy models.
local assets = new("Folder")
assets.Name = "Assets"
for name, base in { lollipop = "LollipopStick", waffle_peak = "PeakCone" } do
	local model = new("Model")
	model.Name = name
	local part = new("MeshPart")
	part.Name = base
	part.Parent = model
	model.Parent = assets
end
services.ReplicatedStorage = {
	FindFirstChild = function(_, name)
		return if name == "Assets" then assets else nil
	end,
	Shared = shared,
	children = function()
		return stored
	end,
	WaitForChild = function(_, name)
		if name == "Shared" then
			return shared
		end
		for _, child in stored do
			if child.Name == name then
				return child
			end
		end
		error("nothing named " .. name)
	end,
}
localPlayer = services.Players.LocalPlayer

local balls = {}
local kartBall = nil
local camera = new("Camera")
local arena = new("Folder")
local workspace = {
	CurrentCamera = camera,
	Raycast = function(_, origin)
		return { Normal = roblox.Vector3.yAxis, Instance = arena, Position = origin }
	end,
	children = function()
		return {}
	end,
}

local cframe = setmetatable({
	lookAlong = function(position, direction, up)
		return roblox.CFrame.lookAt(position, position + direction, up)
	end,
}, { __index = roblox.CFrame })

local enum = setmetatable({
	PreferredInput = { Touch = "touch" },
	CreateContentResult = { Success = "Success" },
}, { __index = roblox.Enum })

environment = {
	game = {
		BindToClose = function() end,
		GetService = function(_, name)
			return assert(services[name], name)
		end,
	},
	workspace = workspace,
	Instance = {
		new = function(className)
			local made = new(className)
			if className == "Part" or className == "WedgePart" then
				table.insert(balls, made)
			end
			return made
		end,
	},
	moveBall = function(dt)
		if not kartBall then
			for _, part in balls do
				if part.Name == "KartBall" then
					kartBall = part
				end
			end
		end
		if not kartBall.Anchored then
			kartBall.Position += kartBall.AssemblyLinearVelocity * roblox.Vector3.new(1, 0, 1) * dt
		end
	end,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	CFrame = cframe,
	Color3 = roblox.Color3,
	UDim = roblox.UDim,
	UDim2 = roblox.UDim2,
	NumberRange = roblox.NumberRange,
	NumberSequence = roblox.NumberSequence,
	ColorSequence = roblox.ColorSequence,
	Enum = enum,
	Font = roblox.Font,
	Content = {
		fromObject = function(object)
			return object
		end,
	},
	task = {
		spawn = function(f, ...)
			f(...)
		end,
	},
	warn = print,
	PhysicalProperties = roblox.PhysicalProperties,
	RaycastParams = {
		new = function()
			return {}
		end,
	},
	Random = {
		new = function(seed)
			local state = seed or 12345
			local random = {}
			local function roll()
				state = (state * 48271) % 2147483647
				return state / 2147483647
			end
			function random.NextNumber(_, low, high)
				return (low or 0) + roll() * ((high or 1) - (low or 0))
			end
			function random.NextInteger(_, low, high)
				return math.min(high, low + math.floor(roll() * (high - low + 1)))
			end
			return random
		end,
	},
	require = function(target)
		local folder = if target.Parent.Name == "shared" then "src/shared/" else "src/client/"
		return load(folder .. target.Name .. ".luau", target)
	end,
}

local Maps = require("../src/shared/Maps")
local Track = require("../src/shared/Track")

local serverEnv = table.clone(environment)
serverEnv.workspace = {
	FindFirstChild = function()
		return nil
	end,
}
luau.load(fs.readFile("src/server/init.server.luau"), { debugName = "server", environment = serverEnv })()

local env = table.clone(environment)
env.script = client
luau.load(fs.readFile("src/client/init.client.luau"), { debugName = "client", environment = env })()

local function find(object, predicate)
	for _, child in object.children() do
		if predicate(child) then
			return child
		end
		local found = find(child, predicate)
		if found then
			return found
		end
	end
	return nil
end

-- Buttons are found by name, in the screen that is showing when there are several.
local function visible(object): boolean
	local at = object
	while at and at.ClassName ~= "ScreenGui" do
		if at.ClassName ~= "TextButton" and at.Visible == false then
			return false
		end
		at = at.Parent
	end
	return true
end

local function press(name: string)
	local found = find(playerGui, function(child)
		return child.ClassName == "TextButton" and child.Name == name and visible(child)
	end)
	assert(found, "no button on screen named " .. name)
	found.MouseEnter:Fire()
	found.Activated:Fire()
	found.MouseLeave:Fire()
end

local DT = 1 / 60
local KartModel = load("src/client/KartModel.luau")
assert(KartModel)

local function frame()
	preSimulation:Fire(DT)
	heartbeat:Fire(DT)
	renderStep(DT)
end

for _ = 1, 30 do
	frame()
end

for _, id in Maps.order do
	press("race")
	press("map_" .. id)
	press("start")
	local count = 0
	for _, part in balls do
		local model = part.Parent
		if model and model.Name == "Track" and model.Parent then
			count += 1
		end
	end
	print(`{id}: {count} track parts`)
	-- Pausing holds the race, then it carries on.
	for _ = 1, 300 do
		frame()
	end
	for _, key in { roblox.Enum.KeyCode.P, roblox.Enum.KeyCode.P } do
		services.UserInputService.InputBegan:Fire({ KeyCode = key }, false)
		for _ = 1, 30 do
			frame()
		end
	end
	-- The client keeps the ball to itself, so follow it through the camera: it sits 18 behind and 8 above.
	local track = Track.new(Maps[id])
	local hint, finished, frames = nil, false, 0
	while not finished and frames < 60 * 400 do
		frames += 1
		frame()
		local look = camera.CFrame.LookVector
		local flat = roblox.Vector3.new(look.X, 0, look.Z).Unit
		local at = camera.CFrame.Position + flat * 18
		local index, s = Track.locate(track, at.X, at.Z, hint)
		hint = index
		local x, _, z = Track.point(track, s + 40, 0)
		local turn = flat:Cross(roblox.Vector3.new(x - at.X, 0, z - at.Z).Unit).Y
		keys.W, keys.A, keys.D = true, turn > 0.05, turn < -0.05
		keys.E = frames % 120 < 10 -- use items now and then
		-- Stand-in physics: move the ball by its velocity.
		environment.moveBall(DT)
		if frames % 30 == 0 then
			finished = find(playerGui, function(child)
				return child.ClassName == "TextLabel" and string.find(child.Text, "Pip (you)", 1, true) ~= nil
			end) ~= nil
		end
	end
	assert(finished, id .. ": race never finished")
	local results = find(playerGui, function(child)
		return child.ClassName == "TextLabel" and string.find(child.Text, "Pip (you)", 1, true) ~= nil
	end)
	print(`{id}: race finished after {math.round(frames / 60)} s of game time\n{results.Text}`)
	results.Text = ""
	press("menu")
end

-- The other screens, and a purchase with the coins just earned.
press("settings")
for _, key in { "sound", "music", "calm", "low", "fps" } do
	press(key)
end
press("back")
press("how")
press("back")
press("garage")
assert(saved.coins > 1000, "race winnings were not saved")
press("kart_cloud")
assert(saved.kart == "cloud" and saved.owned.cloud, "buying a kart did not stick")
for _ = 1, 60 do
	frame()
end
press("back")
press("race")
press("start")
for _ = 1, 400 do
	frame()
end
services.GuiService.MenuOpened:Fire() -- Esc
press("settings")
press("back")
press("resume")
for _ = 1, 30 do
	frame()
end
print(`coins {saved.coins}, driving {saved.kart}`)
print("smoke test passed")
process.exit(0)
