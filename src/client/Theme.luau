-- The front end's look: slanted black, red and white slabs, and buttons that explode when touched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Palette = require(ReplicatedStorage.Shared.Palette)

local Theme = {}

local WORDS = { "BOOM!", "KABLOOEY!", "POW!", "YIKES!", "BANG!", "OOPS!", "KAPOW!", "MY CART!" }
local SHARD_COLORS = { Palette.flash, Palette.paper, Palette.butter, Palette.night }

function Theme.slab(parent: Instance, position: UDim2, size: UDim2, color: Color3, tilt: number?): Frame
	local frame = Instance.new("Frame")
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Rotation = tilt or 0
	frame.Parent = parent
	return frame
end

function Theme.text(
	parent: Instance,
	text: string,
	position: UDim2,
	size: UDim2,
	textSize: number,
	color: Color3?
)
	local label = Instance.new("TextLabel")
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	label.TextSize = textSize
	label.TextColor3 = color or Palette.paper
	label.TextStrokeColor3 = Palette.night
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = parent
	return label
end

-- Roblox caps text at 100, so bigger words are scaled up. Grows from the label's anchor point.
function Theme.grow(label: GuiObject, factor: number): UIScale
	local scale = Instance.new("UIScale")
	scale.Scale = factor
	scale.Parent = label
	return scale
end

-- audio plays the blast; settings.calm turns the flying pieces off.
function Theme.new(audio, settings, layer: Instance)
	local theme = {}
	local random = Random.new()
	local buttons, bits = {}, {}
	local quietFor = 0
	local clock = 0

	-- An explosion centred on a screen point.
	function theme.boom(at: Vector2)
		audio.play("explosion", 0.8 + random:NextNumber() * 0.6, 0.45)
		local word = Theme.text(
			layer,
			WORDS[random:NextInteger(1, #WORDS)],
			UDim2.fromOffset(at.X - 100, at.Y - 60),
			UDim2.fromOffset(200, 50),
			44,
			Palette.butter
		)
		word.Font = Enum.Font.Bangers
		word.TextStrokeTransparency = 0
		word.Rotation = random:NextNumber(-16, 16)
		table.insert(
			bits,
			{ frame = word, x = at.X - 100, y = at.Y - 60, vx = 0, vy = -70, spin = 0, life = 0.55 }
		)
		if settings.calm then
			return
		end
		for _ = 1, 14 do
			local side = random:NextNumber(8, 26)
			local shard = Theme.slab(
				layer,
				UDim2.fromOffset(at.X, at.Y),
				UDim2.fromOffset(side, side * random:NextNumber(0.3, 1)),
				SHARD_COLORS[random:NextInteger(1, #SHARD_COLORS)]
			)
			local angle, speed = random:NextNumber(0, math.pi * 2), random:NextNumber(220, 620)
			table.insert(bits, {
				frame = shard,
				x = at.X,
				y = at.Y,
				vx = math.cos(angle) * speed,
				vy = math.sin(angle) * speed,
				spin = random:NextNumber(-720, 720),
				life = random:NextNumber(0.25, 0.5),
			})
		end
	end

	local function boomHere()
		if quietFor <= 0 then
			quietFor = 0.12
			theme.boom(UserInputService:GetMouseLocation())
		end
	end

	-- options: name, title, note, position, size, tilt, boom (explodes when pointed at or clicked).
	function theme.button(parent: Instance, options, clicked: () -> ())
		local holder = Instance.new("Frame")
		-- Placed by its middle, so it grows evenly when picked.
		local home = options.position + UDim2.fromOffset(options.size.X.Offset / 2, options.size.Y.Offset / 2)
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = home
		holder.Size = options.size
		holder.BackgroundTransparency = 1
		holder.Rotation = options.tilt or 0
		holder.Parent = parent

		-- The red slab sits a little askew, so it shows as a wedge along one edge.
		local shadow = Theme.slab(holder, UDim2.fromOffset(8, 10), UDim2.fromScale(1, 1), Palette.flash, 2)
		local grow = Theme.grow(holder, 1)

		local face = Instance.new("TextButton")
		face.Name = options.name
		face.Size = UDim2.fromScale(1, 1)
		face.BackgroundColor3 = Palette.night
		face.BorderSizePixel = 0
		face.AutoButtonColor = false
		face.Text = ""
		face.Parent = holder

		local stripe = Theme.slab(face, UDim2.fromOffset(0, 0), UDim2.new(0, 8, 1, 0), Palette.paper)
		local title = Theme.text(face, options.title, UDim2.fromOffset(18, 0), UDim2.new(1, -24, 1, 0), 30)
		title.TextXAlignment = Enum.TextXAlignment.Left
		local note = nil
		if options.note then
			title.Size = UDim2.new(1, -24, 0, 40)
			title.Position = UDim2.fromOffset(18, 4)
			note = Theme.text(face, options.note, UDim2.fromOffset(18, 42), UDim2.new(1, -24, 1, -46), 16)
			note.TextColor3 = Palette.flash
			note.TextXAlignment = Enum.TextXAlignment.Left
			note.TextYAlignment = Enum.TextYAlignment.Top
		end

		local made = {
			face = face,
			holder = holder,
			shadow = shadow,
			stripe = stripe,
			title = title,
			note = note,
			home = home,
			grow = grow,
			boom = options.boom,
			slide = 0,
			enter = 0, -- seconds of flying-in left
			hovered = false,
			chosen = false,
		}
		local function enter()
			made.hovered = true
			if made.boom then
				boomHere()
			else
				audio.play("blip", 1.5, 0.4)
			end
		end
		local function leave()
			made.hovered = false
		end
		face.MouseEnter:Connect(enter)
		face.SelectionGained:Connect(enter)
		face.MouseLeave:Connect(leave)
		face.SelectionLost:Connect(leave)
		face.Activated:Connect(function()
			if made.boom then
				quietFor = 0
				boomHere()
			else
				audio.play("blip", 2, 0.7)
			end
			clicked()
		end)
		table.insert(buttons, made)
		return made
	end

	function theme.step(dt: number)
		quietFor -= dt
		clock += dt
		-- Under three flashes a second, and none with reduced motion.
		local blink = not settings.calm and math.floor(clock * 5) % 2 == 1
		for _, button in buttons do
			button.slide += ((if button.hovered then 1 else 0) - button.slide) * (1 - math.exp(-18 * dt))
			button.enter = math.max(0, button.enter - dt)
			local away = 900 * math.min(1, button.enter / 0.45) ^ 3
			button.holder.Position = button.home + UDim2.fromOffset(away - 22 * button.slide, 0)
			button.grow.Scale = 1 + (if settings.calm then 0.04 else 0.16) * button.slide
			button.holder.ZIndex = if button.hovered then 3 else 1

			local lit = button.chosen or (button.hovered and not blink)
			local flashed = button.hovered and blink
			button.face.BackgroundColor3 = if flashed
				then Palette.paper
				elseif lit then Palette.flash
				else Palette.night
			button.shadow.BackgroundColor3 = if flashed or not lit then Palette.flash else Palette.paper
			button.stripe.BackgroundColor3 = if lit or flashed then Palette.night else Palette.paper
			button.title.TextColor3 = if flashed then Palette.night else Palette.paper
			if button.note then
				button.note.TextColor3 = if flashed
					then Palette.night
					elseif lit then Palette.paper
					else Palette.flash
			end
		end
		for i = #bits, 1, -1 do
			local bit = bits[i]
			bit.life -= dt
			if bit.life <= 0 then
				bit.frame:Destroy()
				table.remove(bits, i)
			else
				bit.x += bit.vx * dt
				bit.y += bit.vy * dt
				bit.vy += 500 * dt * math.abs(math.sign(bit.spin))
				bit.frame.Position = UDim2.fromOffset(bit.x, bit.y)
				bit.frame.Rotation += bit.spin * dt
			end
		end
	end

	return theme
end

return Theme
