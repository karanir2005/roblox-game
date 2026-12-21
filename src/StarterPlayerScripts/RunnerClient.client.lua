-- Auto-runs forward, A/D (or left/right, or mobile thumbstick) steers, Space jumps.
-- Also shows the game-over screen.
-- Put in: StarterPlayer > StarterPlayerScripts (as a LocalScript)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- Steering: read keys directly, so we don't depend on Roblox's PlayerModule
-- (waiting for it blocked this whole script). If the module does show up later,
-- it also adds touch/gamepad steering.
local controls
task.spawn(function()
	local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 30)
	if module then
		local ok, result = pcall(function()
			return require(module):GetControls()
		end)
		if ok then
			controls = result
		end
	end
end)

local function getSteer()
	local x = 0
	if UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left) then
		x -= 1
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right) then
		x += 1
	end
	if x == 0 and controls then
		x = controls:GetMoveVector().X
	end
	return x
end

-- Game-over screen
local gui = Instance.new("ScreenGui")
gui.Name = "RunnerGui"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Health bar (the server drains it slowly; green pads refill it)
pcall(function()
	game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

local barBack = Instance.new("Frame")
barBack.AnchorPoint = Vector2.new(0.5, 0)
barBack.Position = UDim2.new(0.5, 0, 0, 16)
barBack.Size = UDim2.new(0.6, 0, 0, 26)
local barLimit = Instance.new("UISizeConstraint")
barLimit.MinSize = Vector2.new(180, 26)
barLimit.MaxSize = Vector2.new(320, 26)
barLimit.Parent = barBack
barBack.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
barBack.BackgroundTransparency = 0.2
barBack.Parent = gui
Instance.new("UICorner", barBack).CornerRadius = UDim.new(0, 8)
local barScale = Instance.new("UIScale")
barScale.Parent = barBack

local barFill = Instance.new("Frame")
barFill.Size = UDim2.fromScale(1, 1)
barFill.BackgroundColor3 = Color3.fromRGB(70, 220, 90)
barFill.Parent = barBack
Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 8)

local barText = Instance.new("TextLabel")
barText.BackgroundTransparency = 1
barText.Size = UDim2.fromScale(1, 1)
barText.Font = Enum.Font.GothamBold
barText.TextSize = 16
barText.TextColor3 = Color3.new(1, 1, 1)
barText.ZIndex = 2
barText.Parent = barBack

local function updateHP()
	local maxHp = player:GetAttribute("MaxHP") or 100
	local hp = player:GetAttribute("HP") or maxHp
	local f = math.clamp(hp / maxHp, 0, 1)
	barFill.Size = UDim2.fromScale(f, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(235, 70, 70):Lerp(Color3.fromRGB(70, 220, 90), f)
	barText.Text = tostring(math.ceil(hp))
end
player:GetAttributeChangedSignal("HP"):Connect(updateHP)
updateHP()

local frame = Instance.new("Frame")
frame.Visible = false
frame.AnchorPoint = Vector2.new(0.5, 0.5)
frame.Position = UDim2.fromScale(0.5, 0.45)
frame.Size = UDim2.new(0.85, 0, 0, 210)
local frameLimit = Instance.new("UISizeConstraint")
frameLimit.MaxSize = Vector2.new(340, 210)
frameLimit.Parent = frame
frame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
frame.BackgroundTransparency = 0.2
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
local frameScale = Instance.new("UIScale")
frameScale.Parent = frame

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Size = UDim2.new(1, 0, 0, 70)
title.Font = Enum.Font.GothamBold
title.TextSize = 44
title.TextColor3 = Color3.fromRGB(235, 70, 70)
title.Text = "GAME OVER"
title.Parent = frame

local info = Instance.new("TextLabel")
info.BackgroundTransparency = 1
info.Position = UDim2.fromOffset(0, 70)
info.Size = UDim2.new(1, 0, 0, 100)
info.Font = Enum.Font.Gotham
info.TextSize = 24
info.TextColor3 = Color3.new(1, 1, 1)
info.Parent = frame

local hint = Instance.new("TextLabel")
hint.BackgroundTransparency = 1
hint.Position = UDim2.new(0, 0, 1, -36)
hint.Size = UDim2.new(1, 0, 0, 30)
hint.Font = Enum.Font.Gotham
hint.TextSize = 16
hint.TextColor3 = Color3.fromRGB(170, 170, 170)
hint.Text = "Respawning..."
hint.Parent = frame

ReplicatedStorage:WaitForChild("GameOver").OnClientEvent:Connect(function(distance, coins, best)
	info.Text = ("Distance: %d m\nCoins: %d\nBest: %d m"):format(distance, coins, best)
	frame.Visible = true
end)

player.CharacterAdded:Connect(function()
	frame.Visible = false
end)

-- Controls + camera
local BASE_DIST = 16 -- camera distance on a normal screen; raise to zoom out
local function currentParts()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return hum, hrp
end

-- Always run forward (-Z), steer sideways with the normal controls.
-- Called twice per frame (before render, and right before physics) so the
-- default controls can't cancel the forward push.
local function pushForward()
	local hum, hrp = currentParts()
	if hum and hrp and hum.Health > 0 then
		hum:Move(Vector3.new(getSteer(), 0, -1), false)
	end
end

-- Coins: spin + bob them, and hide them the moment you reach one
-- (the server does the real, authoritative pickup and counting).
local PICKUP_RADIUS = 5 -- keep in sync with the server
local collected = setmetatable({}, { __mode = "k" })

RunService.RenderStepped:Connect(function()
	local _, hrp = currentParts()
	local t = os.clock()
	for _, coin in CollectionService:GetTagged("Coin") do
		if not collected[coin] then
			local base = coin:GetAttribute("BaseY") or coin.Position.Y
			local pos = coin.Position
			if hrp and (Vector3.new(pos.X, base, pos.Z) - hrp.Position).Magnitude <= PICKUP_RADIUS then
				collected[coin] = true
				coin.Transparency = 1
			else
				coin.CFrame = CFrame.new(pos.X, base + math.sin(t * 3 + pos.Z) * 0.3, pos.Z) * CFrame.Angles(0, t * 4, 0)
			end
		end
	end
end)

RunService:BindToRenderStep("RunnerControl", Enum.RenderPriority.Character.Value + 1, function()
	-- scale the UI with the window height so it looks right on any device
	local uiScale = math.clamp(camera.ViewportSize.Y / 700, 0.7, 1.6)
	barScale.Scale = uiScale
	frameScale.Scale = uiScale

	local hum, hrp = currentParts()
	if not hum or not hrp then
		return
	end

	camera.CameraType = Enum.CameraType.Scriptable
	local p = hrp.Position
	local camX = p.X * 0.6

	-- Fixed, natural zoom (same object size on every screen, like a normal Roblox
	-- game). A wider window just shows more to the sides. Only when the window is
	-- too narrow to fit the whole track (phone held upright) does it pull back.
	camera.FieldOfView = 70
	local size = camera.ViewportSize
	local aspect = math.max(size.X, 1) / math.max(size.Y, 1)
	local halfW = math.tan(math.rad(camera.FieldOfView) / 2) * aspect -- horizontal half-width per stud of distance
	local dist = math.clamp(math.max(BASE_DIST, 15 / halfW), BASE_DIST, 44)
	camera.CFrame = CFrame.lookAt(
		Vector3.new(camX, dist * 0.6, p.Z + dist * 0.8),
		Vector3.new(camX, 2, p.Z - dist * 0.9)
	)

	pushForward()
end)

RunService.Stepped:Connect(pushForward)

print("RunnerClient running")
