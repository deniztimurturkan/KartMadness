-- One invisible ball does the rolling; the visible kart follows it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Boost = require(Shared:WaitForChild("Boost"))
local Drift = require(Shared:WaitForChild("Drift"))
local Physics = require(Shared:WaitForChild("Physics"))

local Input = require(script:WaitForChild("Input"))
local KartModel = require(script:WaitForChild("KartModel"))
local Hud = require(script:WaitForChild("Hud"))

workspace:WaitForChild("Arena")

local START = Vector3.new(0, 3, 320)
local RADIUS = Config.kart.ballRadius

local ball = Instance.new("Part")
ball.Name = "KartBall"
ball.Shape = Enum.PartType.Ball
ball.Size = Vector3.one * RADIUS * 2
ball.Transparency = 1
ball.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 100)
ball.Position = START
ball.Parent = workspace

local kart = KartModel.new()
local hud = Hud.new()
local boost = Boost.new()
local drift = Drift.new()

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.FilterDescendantsInstances = { ball, kart.model }

local yaw = 0
local cameraYaw = 0
local forwardSpeed = 0
local visualNormal = Vector3.yAxis
local hop = 0
local terrain: string? = nil -- surface under the wheels, nil when airborne
local turn = 0 -- current yaw rate, eased so drifts do not snap
local slide = 0 -- visual drift angle

local function reset()
	ball.CFrame = CFrame.new(START)
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	yaw, cameraYaw, forwardSpeed, turn, slide = 0, 0, 0, 0, 0
	boost, drift = Boost.new(), Drift.new()
end

RunService.PreSimulation:Connect(function(dt: number)
	local input = Input.read()
	if input.reset or ball.Position.Y < -30 then
		print("[kart] reset:", if input.reset then "reset button" else "fell off", ball.Position)
		reset()
		return
	end

	local hit = workspace:Raycast(ball.Position, Vector3.new(0, -(RADIUS + 1.2), 0), rayParams)
	local grounded = hit ~= nil
	local normal = if hit then hit.Normal else Vector3.yAxis
	local surfaceName = hit and hit.Instance:GetAttribute("Surface")
	local surface = Config.surfaces[surfaceName or "road"]
	terrain = if grounded then surfaceName or "road" else nil
	if hit and hit.Instance:GetAttribute("Boost") then
		Boost.apply(boost, Config.boostPad.duration, Config.boostPad.strength)
	end

	local heading = CFrame.Angles(0, yaw, 0).LookVector
	local forward = (heading - normal * heading:Dot(normal)).Unit
	local right = forward:Cross(normal).Unit

	-- Read the real velocity back so wall hits slow the kart.
	local velocity = ball.AssemblyLinearVelocity
	forwardSpeed = velocity:Dot(forward)

	local wasDrifting = drift.direction ~= 0
	local reward =
		Drift.step(drift, Config.drift, input.drift, input.steer, forwardSpeed, grounded, dt, surface.drift)
	if reward then
		Boost.apply(boost, reward.duration, reward.strength)
	end
	if wasDrifting and drift.direction == 0 then
		local why = if surface.drift == false
			then "rough ground"
			elseif input.drift then "too slow"
			else "drift key not held"
		print("[kart] drift ended:", why, "speed", math.round(forwardSpeed), "at", ball.Position)
	end
	if not wasDrifting and drift.direction ~= 0 then
		hop = 1
	end

	local target = Physics.yawRate(Config.kart, Config.drift, input.steer, forwardSpeed, drift.direction)
	turn += (target - turn) * (1 - math.exp(-10 * dt))
	yaw += turn * dt

	if grounded then
		local grip = surface.grip
		if drift.direction ~= 0 then
			grip = math.min(grip, Config.drift.grip)
		end
		local lateral = Physics.lateral(velocity:Dot(right), grip, dt)
		-- While drifting, carry the speed round the turn instead of bleeding it off sideways.
		if drift.direction ~= 0 then
			local turned = CFrame.Angles(0, yaw, 0).LookVector
			forward = (turned - normal * turned:Dot(normal)).Unit
			right = forward:Cross(normal).Unit
		end
		forwardSpeed = Physics.forward(Config.kart, surface, forwardSpeed, input.throttle, boost.strength, dt)
		-- The small push along -normal keeps the ball on the ground over crests.
		ball.AssemblyLinearVelocity = forward * forwardSpeed + right * lateral - normal * 2
	end

	Boost.step(boost, dt)
	visualNormal = visualNormal:Lerp(normal, 1 - math.exp(-10 * dt)).Unit
end)

local camera = workspace.CurrentCamera

RunService:BindToRenderStep("KartView", Enum.RenderPriority.Camera.Value, function(dt: number)
	local heading = CFrame.Angles(0, yaw, 0).LookVector
	local forward = (heading - visualNormal * heading:Dot(visualNormal)).Unit
	slide += (-drift.direction * 0.25 - slide) * (1 - math.exp(-8 * dt))
	hop = math.max(0, hop - dt * 4)

	local position = ball.Position + Vector3.yAxis * math.sin(hop * math.pi) * 0.6
	kart.model:PivotTo(CFrame.lookAlong(position, forward, visualNormal) * CFrame.Angles(0, slide, 0))

	local tier = if drift.direction ~= 0 then Drift.tier(Config.drift, drift.charge) else 0
	kart.setSparks(if drift.direction ~= 0 then tier else nil)
	kart.setTerrain(if math.abs(forwardSpeed) > 8 then terrain else nil)
	hud.update(forwardSpeed, tier)

	cameraYaw += (yaw - cameraYaw) * (1 - math.exp(-8 * dt))
	local behind = CFrame.Angles(0, cameraYaw, 0).LookVector * -18
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame =
		CFrame.lookAt(ball.Position + behind + Vector3.yAxis * 8, ball.Position + Vector3.yAxis * 2)
	local fov = if boost.strength > 0 then 82 else 70
	camera.FieldOfView += (fov - camera.FieldOfView) * (1 - math.exp(-6 * dt))
end)
