-- Endless runner: builds the track ahead of the player, removes it behind,
-- spawns coins, and kills the player on obstacles or when they fall in a hole.
-- Put in: ServerScriptService (as a Script)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Tweak these
local SEG_LEN = 20       -- length of one track segment (studs)
local TRACK_W = 24       -- track width
local AHEAD = 240        -- how far ahead of the player to build
local BEHIND = 60        -- how far behind to keep before deleting
local SAFE_SEGS = 5      -- empty flat segments at the start
local BASE_SPEED = 20    -- starting run speed
local MAX_SPEED = 60     -- top run speed (reached after ~4000 studs)
local SPEED_GAIN = 0.01  -- speed gained per stud travelled
local HOLE_CHANCE = 0.3
local OBSTACLE_CHANCE = 0.4
local MIN_FLAT_BETWEEN = 1   -- flat segments (20 studs each) guaranteed between hazards
local FLOOR_CHANCE = 0.5     -- chance a hazard is a flat red floor pad (instead of a solid block)
local JUMP_HEIGHT = 10       -- default is 7.2; higher = longer, floatier jump
local MAX_HP = 100
local DRAIN = 2              -- health lost per second, just from running
local OBSTACLE_DAMAGE = 30   -- health lost when you hit a red block
local HIT_COOLDOWN = 1       -- seconds of immunity after a hit
local GREEN_HEAL = 20        -- total health one green pad gives, whatever your speed
local GREEN_CHANCE_START = 0.25 -- EXTRA random pads at the start (on top of the guaranteed ones)...
local GREEN_CHANCE_END = 0.0     -- ...fading to none late in the run
local GREEN_FADE_DIST = 3000     -- studs it takes to fade from start to end
local GREEN_FORCE_HP = GREEN_HEAL * 0.75 -- a pad is guaranteed after this much drain (15 drain vs 20 heal, so grabbing every pad nets +HP)
local COIN_PICKUP_RADIUS = 5     -- must match the client
local GREEN_LEN = 10         -- length of a green pad
local GREEN_WIDTH = 9        -- width of a green pad (track is 24 wide)
local COIN_CHANCE = 0.5  -- chance a flat segment gets a row of coins
local START_Z = -8
local RESPAWN_TIME = 3   -- seconds the game-over screen shows

Players.RespawnTime = RESPAWN_TIME

-- seconds a jump stays in the air; hole width is based on this
local AIR_TIME = 2 * math.sqrt(2 * JUMP_HEIGHT / Workspace.Gravity)

-- Simple look: sky-blue haze that also hides the track popping in
Lighting.ClockTime = 14
Lighting.Ambient = Color3.fromRGB(120, 120, 130)
Lighting.FogColor = Color3.fromRGB(170, 215, 255)
Lighting.FogStart = 120
Lighting.FogEnd = 260

local gameOver = Instance.new("RemoteEvent")
gameOver.Name = "GameOver"
gameOver.Parent = ReplicatedStorage

local track, runner
local segments = {}
local nextZ = 0
local prevKind = "flat"
local sinceHazard = 99
local sinceGreenHP = 0 -- expected health drained since the last green pad
local coinList = {}
local colorToggle = false

local function makePart(size, cframe, color, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function hurt(hit)
	local player = Players:GetPlayerFromCharacter(hit.Parent)
	if not player then
		return false
	end
	local now = os.clock()
	if (player:GetAttribute("HitUntil") or 0) > now then
		return false
	end
	player:SetAttribute("HitUntil", now + HIT_COOLDOWN)
	player:SetAttribute("HP", math.max(0, (player:GetAttribute("HP") or 0) - OBSTACLE_DAMAGE))
	return true
end

-- Red hazards look plain until you hit one, then they flash bright.
local function makeHazard(part)
	part.Touched:Connect(function(hit)
		if hurt(hit) then
			part.Material = Enum.Material.Neon
			task.delay(0.4, function()
				if part.Parent then
					part.Material = Enum.Material.SmoothPlastic
				end
			end)
		end
	end)
end

-- Coins are collected by the server checking distance every frame (reliable),
-- and the client hides them the instant you get close (feels instant) and spins them.
local function addCoin(x, y, z, parent)
	local c = Instance.new("Part")
	c.Shape = Enum.PartType.Cylinder
	c.Size = Vector3.new(0.4, 2.5, 2.5)
	c.Position = Vector3.new(x, y, z)
	c.Anchored = true
	c.CanCollide = false
	c.CanTouch = false
	c.Color = Color3.fromRGB(255, 205, 40)
	c.Material = Enum.Material.Neon
	c:SetAttribute("BaseY", y)
	c.Parent = parent
	CollectionService:AddTag(c, "Coin")
	table.insert(coinList, c)
end

local function greenChance(dist)
	local t = math.clamp(dist / GREEN_FADE_DIST, 0, 1)
	return GREEN_CHANCE_START + (GREEN_CHANCE_END - GREEN_CHANCE_START) * t
end

local function currentSpeed(dist)
	return math.min(MAX_SPEED, BASE_SPEED + dist * SPEED_GAIN)
end

local function addSegment(kind, speed)
	local model = Instance.new("Model")
	local len = SEG_LEN
	local backZ = nextZ
	local green

	if kind == "hole" then
		-- gap sized so it can be jumped at the current speed (air time ~0.54s)
		len = math.floor(speed * AIR_TIME * 0.55)
		-- coins in an arc over the gap, as a hint to jump
		local x = math.random(-6, 6)
		local heights = { 5, 7, 5 }
		for i = 1, 3 do
			addCoin(x, heights[i], backZ - len * (i / 4), model)
		end
	else
		colorToggle = not colorToggle
		local color = colorToggle and Color3.fromRGB(90, 150, 90) or Color3.fromRGB(110, 170, 110)
		makePart(Vector3.new(TRACK_W, 2, len), CFrame.new(0, -1, nextZ - len / 2), color, model)

		if kind == "flat" and backZ < -SEG_LEN * SAFE_SEGS and (sinceGreenHP >= GREEN_FORCE_HP or math.random() < greenChance(-nextZ)) then
			local gz = nextZ - len / 2
			local gx = math.random(-(TRACK_W / 2 - GREEN_WIDTH / 2) * 10, (TRACK_W / 2 - GREEN_WIDTH / 2) * 10) / 10
			local pad = makePart(Vector3.new(GREEN_WIDTH, 0.2, GREEN_LEN), CFrame.new(gx, 0.1, gz), Color3.fromRGB(60, 255, 90), model)
			pad.Material = Enum.Material.Neon
			pad.CanCollide = false
			sinceGreenHP = 0
			green = {
				minZ = gz - GREEN_LEN / 2,
				maxZ = gz + GREEN_LEN / 2,
				minX = gx - GREEN_WIDTH / 2,
				maxX = gx + GREEN_WIDTH / 2,
			}
		end

		if kind == "obstacle" then
			local count = math.random(1, 2)
			for i = 1, count do
				local z = nextZ - len * (i / (count + 1))
				local red = Color3.fromRGB(220, 50, 50)
				if math.random() < FLOOR_CHANCE then
					-- flat red pad on the floor: jump over it or go around
					local w = math.random(8, 14)
					local x = math.random(-(TRACK_W / 2 - w / 2) * 10, (TRACK_W / 2 - w / 2) * 10) / 10
					local pad = makePart(Vector3.new(w, 0.4, math.random(6, 10)), CFrame.new(x, 0.2, z), red, model)
					pad.CanCollide = false
					makeHazard(pad)
				else
					-- solid block, about player height: run into it and you must steer around (or jump it)
					local w = math.random(4, 9)
					local h = math.random(4, 6)
					local x = math.random(-(TRACK_W / 2 - w / 2) * 10, (TRACK_W / 2 - w / 2) * 10) / 10
					local block = makePart(Vector3.new(w, h, 3), CFrame.new(x, h / 2, z), red, model)
					makeHazard(block)
				end
			end
		elseif math.random() < COIN_CHANCE then
			local x = math.random(-8, 8)
			for i = 1, 4 do
				addCoin(x, 2.5, backZ - len * (i / 5), model)
			end
		end
	end

	model.Parent = track
	nextZ -= len
	prevKind = kind
	sinceHazard = (kind == "flat") and (sinceHazard + 1) or 0
	sinceGreenHP += DRAIN * len / speed
	table.insert(segments, { model = model, backZ = backZ, len = len, green = green })
end

local function pickKind()
	if prevKind == "hole" or sinceHazard < MIN_FLAT_BETWEEN then
		return "flat"
	end
	local r = math.random()
	if r < HOLE_CHANCE then
		return "hole"
	elseif r < HOLE_CHANCE + OBSTACLE_CHANCE then
		return "obstacle"
	end
	return "flat"
end

local function reset(char)
	runner = char
	if track then
		track:Destroy()
	end
	track = Instance.new("Folder")
	track.Name = "Track"
	track.Parent = Workspace
	segments = {}
	nextZ = 0
	prevKind = "flat"
	sinceHazard = 99
	sinceGreenHP = 0
	coinList = {}
	for _ = 1, SAFE_SEGS do
		addSegment("flat", BASE_SPEED)
	end
	char:PivotTo(CFrame.new(0, 4, START_Z))
end

local function onPlayer(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local distance = Instance.new("IntValue")
	distance.Name = "Distance"
	distance.Parent = stats
	local best = Instance.new("IntValue")
	best.Name = "Best"
	best.Parent = stats
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = stats
	stats.Parent = player

	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid")
		char:WaitForChild("HumanoidRootPart")
		distance.Value = 0
		player:SetAttribute("MaxHP", MAX_HP)
		player:SetAttribute("HP", MAX_HP)
		player:SetAttribute("HitUntil", 0)
		hum.UseJumpPower = false
		hum.JumpHeight = JUMP_HEIGHT
		coins.Value = 0
		reset(char)

		hum.Died:Connect(function()
			if distance.Value > best.Value then
				best.Value = distance.Value
			end
			gameOver:FireClient(player, distance.Value, coins.Value, best.Value)
		end)
	end)
end

Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	onPlayer(p)
end

RunService.Heartbeat:Connect(function(dt)
	if not runner or not runner.Parent then
		return
	end
	local hum = runner:FindFirstChildOfClass("Humanoid")
	local hrp = runner:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or hum.Health <= 0 then
		return
	end

	local z = hrp.Position.Z
	local dist = math.max(0, START_Z - z)
	local speed = currentSpeed(dist)
	hum.WalkSpeed = speed

	local player = Players:GetPlayerFromCharacter(runner)
	local stat = player and player:FindFirstChild("leaderstats")
	if stat then
		stat.Distance.Value = math.floor(dist / 4)
	end

	-- coin pickup (server-authoritative, distance based)
	if stat then
		local pos = hrp.Position
		for i = #coinList, 1, -1 do
			local coin = coinList[i]
			if not coin.Parent then
				table.remove(coinList, i)
			elseif (coin.Position - pos).Magnitude <= COIN_PICKUP_RADIUS then
				table.remove(coinList, i)
				coin:Destroy()
				stat.Coins.Value += 1
			end
		end
	end

	-- health: slow drain, green pads refill it, 0 = game over
	if player then
		local hp = player:GetAttribute("HP") or MAX_HP
		hp -= DRAIN * dt
		local pos = hrp.Position
		if pos.Y < 6 then
			for _, seg in segments do
				local g = seg.green
				if g and pos.Z >= g.minZ and pos.Z <= g.maxZ and pos.X >= g.minX and pos.X <= g.maxX then
					hp += GREEN_HEAL * (speed / GREEN_LEN) * dt -- crossing the pad = GREEN_HEAL total
					break
				end
			end
		end
		hp = math.clamp(hp, 0, MAX_HP)
		player:SetAttribute("HP", hp)
		if hp <= 0 then
			hum.Health = 0
			return
		end
	end

	-- fell into a hole / off the side
	if hrp.Position.Y < -15 then
		hum.Health = 0
		return
	end

	-- build ahead
	while nextZ > z - AHEAD do
		addSegment(pickKind(), speed)
	end
	-- clean up behind
	while #segments > 0 and segments[1].backZ - segments[1].len > z + BEHIND do
		segments[1].model:Destroy()
		table.remove(segments, 1)
	end
end)
