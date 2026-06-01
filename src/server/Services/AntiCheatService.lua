-- ANTI CHEAT SERVICE (Lightweight)
-- Detects Speed Hack
-- Diintegrasikan dengan FishingReplicationService (ThrowFloater)
-- dan FishingRewardService (RequestFishBite)

local Players    = game:GetService("Players")
local RS         = game:GetService("ReplicatedStorage")

local Knit   = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))
local SpatialRules = require(RS:WaitForChild("Modules"):WaitForChild("SpatialRules"))
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))

-- ─────────────────────────────────────────────────────────────────────────────
-- KONFIGURASI
-- ─────────────────────────────────────────────────────────────────────────────
local SAMPLE_INTERVAL       = 1.0   -- detik antar snapshot posisi
local MAX_GROUND_SPEED      = 60    -- studs/detik maks tanpa kendaraan (WalkSpeed 22, sprint ~32, buffer lag)
local MAX_VEHICLE_SPEED_BUF = 1.5   -- multiplier buffer di atas MaxSpeed seat (lag tolerance)
local MAX_VEHICLE_SPEED_CAP = 250   -- hard-cap kecepatan kendaraan (studs/s)
local STRIKE_LIMIT          = 3     -- jumlah pelanggaran sebelum player di-flag
local UNFLAG_CLEAN_SEC      = 300   -- detik bersih sebelum flag otomatis dicabut (5 menit)
local FLY_HEIGHT_THRESHOLD  = 80    -- studs di atas ground dianggap fly hack
local FLY_TICK_LIMIT        = 5     -- jumlah sampling berturut-turut di ketinggian sebelum strike
local LOG_STRIKES           = false -- cetak warn di server output

-- ─────────────────────────────────────────────────────────────────────────────
-- SERVICE
-- ─────────────────────────────────────────────────────────────────────────────
local AntiCheatService = Knit.CreateService({
	Name    = "AntiCheatService",
	Client  = {},
	_trove  = Janitor.new(),
})

-- State per-player
-- { lastPos, lastSampleTime, strikes, isFlagged, lastStrikeTime }
local playerData = {}

local function getData(player)
	if not playerData[player] then
		playerData[player] = {
			lastPos        = nil,
			lastSampleTime = nil,
			strikes        = 0,
			isFlagged      = false,
			lastStrikeTime = nil,
			flyTicks       = 0,
		}
	end
	return playerData[player]
end

-- ─────────────────────────────────────────────────────────────────────────────
-- HELPERS
-- ─────────────────────────────────────────────────────────────────────────────

-- Cek apakah karakter duduk di VehicleSeat (perahu, dll)
local function isInVehicle(player)
	local char = player.Character
	if not char then return false end
	local hum = char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.SeatPart ~= nil
end

-- Dapatkan batas kecepatan kendaraan dari seat MaxSpeed + buffer
local function getVehicleSpeedLimit(player)
	local char = player.Character
	if not char then return MAX_VEHICLE_SPEED_CAP end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or not hum.SeatPart then return MAX_VEHICLE_SPEED_CAP end
	local seat = hum.SeatPart
	if seat:IsA("VehicleSeat") then
		local maxSpeed = seat.MaxSpeed or 100
		return math.min(maxSpeed * MAX_VEHICLE_SPEED_BUF, MAX_VEHICLE_SPEED_CAP)
	end
	return MAX_VEHICLE_SPEED_CAP
end

-- Cek apakah player terlalu tinggi di atas ground (fly hack)
local function getHeightAboveGround(hrp)
	local rayOrigin = hrp.Position
	local rayDirection = Vector3.new(0, -500, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { hrp.Parent }
	params.IgnoreWater = false -- Treat water surface as ground to avoid deep sea swimming false positives
	local result = workspace:Raycast(rayOrigin, rayDirection, params)
	if result then
		return SpatialRules.GetDistance(rayOrigin, result.Position)
	end
	return 999 -- no ground found, treat as very high
end

-- Tambah strike; flag jika sudah mencapai batas
local function addStrike(player, reason)
	local data = getData(player)
	data.strikes        = data.strikes + 1
	data.lastStrikeTime = os.clock()

	if LOG_STRIKES then
		warn(string.format(
			"[ANTI-CHEAT] Strike %d/%d — %s (%d) | %s",
			data.strikes, STRIKE_LIMIT,
			player.Name, player.UserId,
			reason
		))
	end

	if data.strikes >= STRIKE_LIMIT and not data.isFlagged then
		data.isFlagged = true
		warn(string.format(
			"[ANTI-CHEAT] *** PLAYER FLAGGED *** %s (UserId: %d) — %s",
			player.Name, player.UserId, reason
		))
		
		-- Memberikan hukuman berupa peringatan pop-up ke layar pemain
		pcall(function()
			NotificationServer:Send(player, {
				Message = "⚠️ Peringatan: Sistem mendeteksi aktivitas mencurigakan (Speed/Fly Hack) pada karakter Anda. Bermainlah dengan jujur!",
				Type = "error",
				Duration = 10,
				Icon = "⚠️"
			})
		end)
	end
end

-- Auto-reset flag jika player sudah bersih cukup lama
local function tryUnflag(player, now)
	local data = playerData[player]
	if not data or not data.isFlagged then return end
	if data.lastStrikeTime and (now - data.lastStrikeTime) >= UNFLAG_CLEAN_SEC then
		data.isFlagged      = false
		data.strikes        = 0
		data.lastStrikeTime = nil
	end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- PUBLIC API (dipanggil oleh service lain)
-- ─────────────────────────────────────────────────────────────────────────────

-- Kembalikan true jika player sedang di-flag (blokir aksi fishing)
function AntiCheatService:IsPlayerFlagged(player)
	-- Sanksi blokir memancing dihapus sesuai permintaan
	-- Selalu mengembalikan false agar cheater tidak diblokir fitur memancingnya
	return false
end

-- Reset snapshoot posisi player (misalnya dipanggil sehabis teleportasi / spawn kapal)
function AntiCheatService:ResetPositionTrack(player)
	local data = playerData[player]
	if data then
		data.lastPos = nil
		data.lastSampleTime = nil
		data.flyTicks = 0
	end
end

-- ─────────────────────────────────────────────────────────────────────────────
-- LIFECYCLE
-- ─────────────────────────────────────────────────────────────────────────────

function AntiCheatService:KnitInit() end

function AntiCheatService:KnitStart()
	local playerConnections = {}
	local function setupPlayer(player)
		playerConnections[player] = player.CharacterAdded:Connect(function()
			self:ResetPositionTrack(player)
		end)
	end

	-- Bersihkan data saat player keluar
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		playerData[player] = nil
		local conn = playerConnections[player]
		if conn then
			conn:Disconnect()
			playerConnections[player] = nil
		end
	end))

	self._trove:Add(Players.PlayerAdded:Connect(setupPlayer))
	for _, p in ipairs(Players:GetPlayers()) do
		setupPlayer(p)
	end

	-- Loop sampling posisi (speed check)
	local running = true
	self._trove:Add(function() running = false end)

	task.spawn(function()
		while running do
			task.wait(SAMPLE_INTERVAL)
			if not running then break end

			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				tryUnflag(player, now)

				local char = player.Character
				if not char then continue end
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if not hrp then continue end

				local data    = getData(player)
				local currPos = hrp.Position

				-- Speed check: berlaku untuk SEMUA pemain, threshold berbeda jika di kendaraan
				if data.lastPos and data.lastSampleTime then
					local dt = now - data.lastSampleTime
					if dt > 0 then
						-- Gunakan horizontal-only speed check (XZ plane) untuk menghindari false positive saat jatuh/terjun bebas
						local speed = SpatialRules.GetHorizontalDistance(currPos, data.lastPos) / dt
						
						if speed > MAX_VEHICLE_SPEED_CAP then
							-- Terdeteksi pergerakan super instant (teleportasi sah atau lag spike parah)
							-- Kita reset lastPos tanpa menambah strike
							data.lastPos        = currPos
							data.lastSampleTime = now
							continue
						end

						local inVehicle = isInVehicle(player)
						local speedLimit = inVehicle and getVehicleSpeedLimit(player) or MAX_GROUND_SPEED
						if speed > speedLimit then
							local tag = inVehicle and "vehicle_speed_hack" or "speed_hack"
							addStrike(player, string.format("%s (%.0f/%.0f studs/s)", tag, speed, speedLimit))
						end
					end
				end

				-- Fly hack check: deteksi ketinggian berlebihan di atas ground
				if not isInVehicle(player) then
					local humanoid = char:FindFirstChildOfClass("Humanoid")
					local isSwimming = false
					if humanoid then
						isSwimming = (humanoid:GetState() == Enum.HumanoidStateType.Swimming) or (humanoid.FloorMaterial == Enum.Material.Water)
					end

					if isSwimming then
						data.flyTicks = 0
					else
						local height = getHeightAboveGround(hrp)
						if height > FLY_HEIGHT_THRESHOLD then
							data.flyTicks = (data.flyTicks or 0) + 1
							if data.flyTicks >= FLY_TICK_LIMIT then
								addStrike(player, string.format("fly_hack (%.0f studs above ground)", height))
								data.flyTicks = 0
							end
						else
							data.flyTicks = 0
						end
					end
				end

				data.lastPos        = currPos
				data.lastSampleTime = now
			end
		end
	end)

	-- print("[ANTI-CHEAT SERVICE] Started")
end

function AntiCheatService:Destroy()
	self._trove:Destroy()
end

return AntiCheatService
