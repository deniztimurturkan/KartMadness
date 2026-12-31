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

	local boxes, shields, live, coins = {}, {}, {}, {}
	local time = 0
	local view = {}

	-- Keeps one part per banana or gumball still in play, matched by its id.
	local function sync(list, make, height: number, seen)
		for _, object in list do
			local made = live[object.id]
			if not made then
				made = make()
				live[object.id] = made
			end
			made.Position = Vector3.new(object.x, object.y + height, object.z)
			seen[object.id] = true
		end
	end

	-- state: { boxes = { x, y, z }, taken, bananas, balls, shields } from the server.
	-- karts: the visible kart positions, player first, in the same order as shields.
	function view.update(state, karts: { Vector3 }, dt: number)
		time += dt
		for index, box in state.boxes do
			local cube = boxes[index]
			if not cube then
				cube = part(model, Vector3.one * 3.6, Palette.butter)
				cube.Material = Enum.Material.Neon
				boxes[index] = cube
			end
			cube.Transparency = if state.taken[index] then 1 else 0.25
			-- Tumbles end over end and round, while floating up and down.
			cube.CFrame = CFrame.new(box.x, box.y + 4 + math.sin(time * 2.5 + index) * 1.4, box.z)
				* CFrame.Angles(0, time * 2.2 + index, 0)
				* CFrame.Angles(time * 1.7 + index, 0, 0)
		end

		for index, spot in state.coins do
			local coin = coins[index]
			if not coin then
				coin = part(model, Vector3.new(0.6, 3.2, 3.2), Palette.butter, Enum.PartType.Cylinder)
				coin.Material = Enum.Material.Neon
				coins[index] = coin
			end
			coin.Transparency = if state.gone[index] then 1 else 0
			coin.CFrame = CFrame.new(spot.x, spot.y + 2.6 + math.sin(time * 3 + index) * 0.5, spot.z)
				* CFrame.Angles(0, time * 3 + index, 0)
		end

		local seen = {}
		sync(state.bananas, function()
			return part(model, Vector3.new(3, 1.4, 3), Palette.butter, Enum.PartType.Ball)
		end, 0.8, seen)
		sync(state.balls, function()
			return part(model, Vector3.one * 3.4, Palette.bubblegum, Enum.PartType.Ball)
		end, 2, seen)
		for id, made in live do
			if not seen[id] then
				made:Destroy()
				live[id] = nil
			end
		end

		for index, position in karts do
			local bubble = shields[index]
			if not bubble then
				bubble = part(model, Vector3.one * 9, Palette.aqua, Enum.PartType.Ball)
				bubble.Material = Enum.Material.Glass
				shields[index] = bubble
			end
			bubble.Transparency = if state.shields[index] then 0.55 else 1
			bubble.Position = position + Vector3.yAxis
		end
	end

	function view.destroy()
		model:Destroy()
	end

	return view
end

return ItemView
