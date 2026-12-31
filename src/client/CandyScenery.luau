-- Turns the shapes in Shared.Candy into meshes. Each shape is built once and then copied.
-- Needs "Allow Mesh / Image APIs" (Experience Settings > Security).
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Candy = require(ReplicatedStorage.Shared.Candy)
local Track = require(ReplicatedStorage.Shared.Track)

local CandyScenery = {}

local function color3(rgb): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- Returns a template part and where its middle sits relative to the shape's origin.
local function template(data)
	local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	for _, v in data.v do
		for axis = 1, 3 do
			low[axis], high[axis] = math.min(low[axis], v[axis]), math.max(high[axis], v[axis])
		end
	end
	local centre = Vector3.new((low[1] + high[1]) / 2, (low[2] + high[2]) / 2, (low[3] + high[3]) / 2)

	-- Roblox allows very little editable mesh memory on a player's device, so each one is
	-- turned into finished content and thrown away before the next is started.
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		error("Roblox is out of mesh memory")
	end
	local vertices, normals, colors = {}, {}, {}
	for i, v in data.v do
		vertices[i] = mesh:AddVertex(Vector3.new(v[1], v[2], v[3]) - centre)
		local n = data.n[i]
		normals[i] = mesh:AddNormal(Vector3.new(n[1], n[2], n[3]))
	end
	for _, f in data.f do
		local face = mesh:AddTriangle(vertices[f[1]], vertices[f[2]], vertices[f[3]])
		mesh:SetFaceNormals(face, { normals[f[1]], normals[f[2]], normals[f[3]] })
		local paint = f[4]
		if not colors[paint] then
			colors[paint] = mesh:AddColor(color3(paint), 1)
		end
		mesh:SetFaceColors(face, { colors[paint], colors[paint], colors[paint] })
	end

	local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	mesh:Destroy()
	if result ~= Enum.CreateContentResult.Success then
		error("Roblox could not store a mesh: " .. tostring(result))
	end
	local part = AssetService:CreateMeshPartAsync(content)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Color = Color3.new(1, 1, 1) -- show the mesh's own colours
	part.Material = Enum.Material.SmoothPlastic
	return { part = part, centre = centre }
end

-- Builds every mesh up front (this waits on Roblox). Returns nil and why if meshes are not allowed.
function CandyScenery.prepare(map)
	local ready = { kinds = {}, ground = {} }
	local ok, message = pcall(function()
		for kind in Candy.kinds do
			ready.kinds[kind] = template(Candy.build(kind))
		end
		local track = Track.new(map)
		for _, data in Candy.ground(Track, track, map.width / 2 + map.shoulder, -5) do
			table.insert(ready.ground, template(data))
		end
	end)
	if not ok then
		return nil, message
	end
	return ready
end

function CandyScenery.place(ready, model: Instance, track, outer: number, floor: number)
	for _, ground in ready.ground do
		local part = ground.part:Clone()
		part.Size = ground.part.Size
		part.CFrame = CFrame.new(ground.centre)
		part.CastShadow = false
		part.Parent = model
	end
	for _, item in Candy.layout(Track, track, outer, floor) do
		local source = ready.kinds[item.kind]
		local scale = if item.kind == "rail" then Vector3.new(1, 1, item.scale) else Vector3.one * item.scale
		local part = source.part:Clone()
		part.Size = source.part.Size * scale
		part.CFrame = CFrame.new(item.x, item.y, item.z)
			* CFrame.Angles(0, item.yaw, 0)
			* CFrame.new(source.centre * scale)
		if item.tint then
			part.Color = color3(item.tint)
		end
		part.CastShadow = item.kind ~= "rail" and item.kind ~= "flag"
		part.Parent = model
	end
end

return CandyScenery
