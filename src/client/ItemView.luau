-- Shows the item boxes, bananas, gumballs and shield bubbles the rules keep track of.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Palette = require(ReplicatedStorage.Shared.Palette)

local ItemView = {}

local function part(parent: Instance, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Color = color
	p.Parent = parent
	return p
end

function ItemView.new()
	local model = Instance.new("Model")
	model.Name = "Items"
	model.Parent = workspace

	local boxes, shields, live = {}, {}, {}
	local time = 0
	local view = {}

	-- Keeps one part per banana or gumball still in play.
	local function sync(list, make, height: number)
		for _, object in list do
			local made = live[object]
			if not made then
				made = make()
				live[object] = made
			end
			made.Position = Vector3.new(object.x, object.y + height, object.z)
		end
	end

	-- karts: the visible kart positions, in the same order as records.
	function view.update(state, records, karts: { Vector3 }, dt: number)
		time += dt
		for index, box in state.boxes do
			local cube = boxes[index]
			if not cube then
				cube = part(model, Vector3.one * 3.6, Palette.butter)
				cube.Material = Enum.Material.Neon
				cube.Transparency = 0.25
				boxes[index] = cube
			end
			cube.Transparency = if box.wait > 0 then 1 else 0.25
			cube.CFrame = CFrame.new(box.x, box.y + 3 + math.sin(time * 3 + index) * 0.4, box.z)
				* CFrame.Angles(0.6, time * 2 + index, 0.6)
		end

		sync(state.bananas, function()
			return part(model, Vector3.new(3, 1.4, 3), Palette.butter, Enum.PartType.Ball)
		end, 0.8)
		sync(state.balls, function()
			return part(model, Vector3.one * 3.4, Palette.bubblegum, Enum.PartType.Ball)
		end, 2)
		for object, made in live do
			if not table.find(state.bananas, object) and not table.find(state.balls, object) then
				made:Destroy()
				live[object] = nil
			end
		end

		for index, record in records do
			local bubble = shields[index]
			if not bubble then
				bubble = part(model, Vector3.one * 9, Palette.aqua, Enum.PartType.Ball)
				bubble.Material = Enum.Material.Glass
				shields[index] = bubble
			end
			bubble.Transparency = if record.shield > 0 then 0.55 else 1
			bubble.Position = karts[index] + Vector3.yAxis
		end
	end

	function view.destroy()
		model:Destroy()
	end

	return view
end

return ItemView
