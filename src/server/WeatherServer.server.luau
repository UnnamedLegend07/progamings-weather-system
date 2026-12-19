print("[Weather] Server controller v3 loaded")

local TweenService      = game:GetService("TweenService")
local Lighting          = game:GetService("Lighting")
local SoundService      = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- ══════════════════════════════════════════════════════════════
--  CONFIG — everything here
-- ══════════════════════════════════════════════════════════════
local Config = {

	-- ── Weather selection ─────────────────────────────────────
	WeatherCheckInterval = 2,       -- seconds between each random weather roll

	-- Relative weights — higher = more likely to occur
	-- Set a weight to 0 to fully disable that weather type
	WeatherWeights = {
		Clear        = 50,
		PartlyCloudy = 30,
		Overcast     = 10,
		Rain         = 5,
		Thunderstorm = 5,
	},

	-- ── Transition durations (seconds) ────────────────────────
	CloudGatherDuration  = 15,      -- sky starts to cloud over
	OvercastFormDuration = 15,      -- clouds fully thicken
	ClearingDuration     = 30,      -- clouds fade back to clear

	-- ── Per-weather durations ─────────────────────────────────
	ClearDuration        = 120,
	PartlyCloudyDuration = 120,
	OvercastDuration     = 60,
	RainDuration         = 60,

	-- ── Thunderstorm phase durations ──────────────────────────
	LightRainDuration    = 30,      -- light rain before storm escalates
	EscalateDuration     = 15,      -- transition into heavy storm
	ThunderstormDuration = 60,      -- full storm
	StormEaseDuration    = 30,      -- heavy rain winds down

	-- ── Rain settings ─────────────────────────────────────────
	LightRainRate   = 600,
	LightRainVolume = 0.2,
	HeavyRainRate   = 1200,
	HeavyRainVolume = 0.5,

	-- ── Lightning settings ────────────────────────────────────
	LightningMinGap      = 4,       -- min seconds between strikes
	LightningMaxGap      = 12,      -- max seconds between strikes
	CloseLightningChance = 3,       -- 1 in X chance of a close strike

	CloseFlashBrightness = 0.4,
	FarFlashBrightness   = 0.25,

	-- Zone within which lightning bolts are randomly placed
	-- Set these to match the playable area of your map
	StrikeZone = {
		MinX    = -150,
		MaxX    =  150,
		MinZ    = -150,
		MaxZ    =  150,
		TopY    =  200,   -- top attachment height (in the sky)
		BottomY =  0,     -- bottom attachment height (ground level)
	},

	Rain = {
		Color           = Color3.fromRGB(180, 180, 200),
		Direction       = Vector3.new(0, -1, 0),
		Transparency    = 0.5,
		LightInfluence  = 1,
		LightEmission   = 0,
		StraightTexture = "rbxassetid://1822883048",
		TopDownTexture  = "rbxassetid://1822856633",
		SplashTexture   = "rbxassetid://1822856633",

		-- Light rain settings
		LightSpeedRatio     = 0.6,
		LightIntensityRatio = 0.4,
		LightVolume         = 0.2,

		-- Heavy rain settings
		HeavySpeedRatio     = 1.0,
		HeavyIntensityRatio = 1.0,
		HeavyVolume         = 0.5,
	},
}
-- ══════════════════════════════════════════════════════════════

-- ── Remote setup ──────────────────────────────────────────────
local WeatherRemote = ReplicatedStorage:FindFirstChild("Pro2021gamingWeatherRemote")
if not WeatherRemote then
	WeatherRemote = Instance.new("RemoteEvent")
	WeatherRemote.Name = "Pro2021gamingWeatherRemote"
	WeatherRemote.Parent = ReplicatedStorage
end

-- ── References ────────────────────────────────────────────────
local function SafeGet(parent, name, what)
	local obj = parent:WaitForChild(name, 10)
	if not obj then
		warn("[Weather] Could not find " .. what .. " ('" .. name .. "' in " .. parent:GetFullName() .. "). Lightning/flashes that need it are disabled. Weather will still run.")
	end
	return obj
end

local ThunderCloseGroup = SafeGet(SoundService, "__ThunderCloseGroup", "close thunder sounds")
local ThunderFarGroup   = SafeGet(SoundService, "__ThunderFarGroup", "far thunder sounds")
local LightningFlash    = SafeGet(Lighting, "__LightningFlash", "lightning flash effect")

-- Lightning bolt visuals (optional - system runs without them)
local ColorLightning = SafeGet(workspace, "ColorLightning", "lightning bolt model (color)")
local Lightning      = SafeGet(workspace, "Lightning", "lightning bolt model")
local ColorBeam      = ColorLightning and ColorLightning:FindFirstChild("Beam")
local LightningBeam  = Lightning and Lightning:FindFirstChild("Beam")

-- Attachments for repositioning bolts
local CLTop    = ColorLightning and ColorLightning:FindFirstChild("AttachmentTop")
local CLBottom = ColorLightning and ColorLightning:FindFirstChild("AttachmentBottom")
local LTop     = Lightning and Lightning:FindFirstChild("AttachmentTop")
local LBottom  = Lightning and Lightning:FindFirstChild("AttachmentBottom")

local LightningReady = ColorBeam and LightningBeam and CLTop and CLBottom and LTop and LBottom
if not LightningReady then
	warn("[Weather] Lightning BOLTS disabled - 'ColorLightning'/'Lightning' models with Beam + AttachmentTop/AttachmentBottom children are missing from Workspace.")
end

-- ── Sync state ────────────────────────────────────────────────
local currentRainState = "off"

local function SendRainConfig(player)
	if player then
		WeatherRemote:FireClient(player, "RainConfig", Config.Rain)
	else
		WeatherRemote:FireAllClients("RainConfig", Config.Rain)
	end
end

local function SetRain(intensity)
	currentRainState = intensity
	WeatherRemote:FireAllClients("Rain", intensity)
end

WeatherRemote.OnServerEvent:Connect(function(player)
	if player:GetAttribute("__WeatherSynced") then return end
	player:SetAttribute("__WeatherSynced", true)
	SendRainConfig(player)
	WeatherRemote:FireClient(player, "Rain", currentRainState)
end)

-- ── Helpers ───────────────────────────────────────────────────
local function Tween(instance, props, duration)
	local info = TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	local t = TweenService:Create(instance, info, props)
	t:Play()
	return t
end

local function PlayRandomSound(folder)
	if not folder then return end
	local sounds = folder:GetChildren()
	if #sounds == 0 then return end
	sounds[math.random(1, #sounds)]:Play()
end

local function RepositionBolts()
	if not LightningReady then return end
	local z = Config.StrikeZone
	local x = math.random(z.MinX * 10, z.MaxX * 10) / 10
	local zPos = math.random(z.MinZ * 10, z.MaxZ * 10) / 10

	CLTop.WorldPosition    = Vector3.new(x, z.TopY,    zPos)
	CLBottom.WorldPosition = Vector3.new(x, z.BottomY, zPos)
	LTop.WorldPosition     = Vector3.new(x, z.TopY,    zPos)
	LBottom.WorldPosition  = Vector3.new(x, z.BottomY, zPos)
end

local function ShowBolts(visible)
	if not LightningReady then return end
	ColorBeam.Enabled     = visible
	LightningBeam.Enabled = visible
end

-- ── Weighted weather picker ────────────────────────────────────
local function PickWeather()
	local total = 0
	for _, w in pairs(Config.WeatherWeights) do
		total = total + w
	end
	local roll = math.random(1, total)
	local cumulative = 0
	for weather, weight in pairs(Config.WeatherWeights) do
		cumulative = cumulative + weight
		if roll <= cumulative then
			return weather
		end
	end
	return "Clear"
end

-- ── Sky states (handed off to the Lightning day/night script) ─
local function SetWeatherVisuals(state, duration)
	Lighting:SetAttribute("WeatherTransition", duration or 15)
	Lighting:SetAttribute("WeatherState", state)
end

local function ApplyClearSky(instant)
	SetWeatherVisuals("Clear", instant and 0 or Config.ClearingDuration)
end

local function ApplyPartlyCloudy(duration)
	SetWeatherVisuals("PartlyCloudy", duration)
end

local function ApplyOvercast(duration)
	SetWeatherVisuals("Overcast", duration)
end

local function ApplyStormClouds(duration)
	SetWeatherVisuals("Storm", duration)
end

local function ApplyThunderstormClouds(duration)
	SetWeatherVisuals("Thunderstorm", duration)
end

-- ── Lightning ─────────────────────────────────────────────────
local lightningActive = false
local stormActive     = false

local function DoLightningStrike()
	if lightningActive then return end
	lightningActive = true

	if not LightningFlash and not LightningReady then
		lightningActive = false
		return
	end

	if LightningReady then
		RepositionBolts()
	end

	local isClose = math.random(1, Config.CloseLightningChance) == 1

	if isClose then
		if LightningFlash then
			LightningFlash.Brightness = Config.CloseFlashBrightness
			LightningFlash.Contrast   = 0.1
		end
		ShowBolts(true)
		task.wait(0.06)
		if LightningFlash then
			LightningFlash.Brightness = Config.CloseFlashBrightness * 0.35
		end
		task.wait(0.04)
		if LightningFlash then
			LightningFlash.Brightness = Config.CloseFlashBrightness * 0.9
		end
		task.wait(0.05)
		ShowBolts(false)
		if LightningFlash then
			Tween(LightningFlash, { Brightness = 0, Contrast = 0 }, 0.4)
		end

		task.wait(math.random(3, 8) / 10)
		PlayRandomSound(ThunderCloseGroup)
	else
		if LightningFlash then
			LightningFlash.Brightness = Config.FarFlashBrightness
			LightningFlash.Contrast   = 0.05
		end
		task.wait(0.07)
		if LightningFlash then
			LightningFlash.Brightness = Config.FarFlashBrightness * 0.3
		end
		task.wait(0.05)
		if LightningFlash then
			Tween(LightningFlash, { Brightness = 0, Contrast = 0 }, 0.5)
		end

		task.wait(math.random(25, 45) / 10)
		PlayRandomSound(ThunderFarGroup)
	end

	task.wait(1.5)
	lightningActive = false
end

local function LightningLoop()
	while stormActive do
		task.wait(math.random(Config.LightningMinGap, Config.LightningMaxGap))
		if stormActive then
			DoLightningStrike()
		end
	end
end

-- ── Weather events ────────────────────────────────────────────
local function DoClear()
	print("[Weather] Clear skies")
	ApplyClearSky(false)
	task.wait(Config.ClearDuration)
end

local function DoPartlyCloudy()
	print("[Weather] Partly cloudy")
	ApplyPartlyCloudy(Config.CloudGatherDuration)
	task.wait(Config.PartlyCloudyDuration)
	ApplyClearSky(false)
	task.wait(Config.ClearingDuration)
end

local function DoOvercast()
	print("[Weather] Overcast")
	ApplyPartlyCloudy(Config.CloudGatherDuration)
	task.wait(Config.CloudGatherDuration)
	ApplyOvercast(Config.OvercastFormDuration)
	task.wait(Config.OvercastDuration)
	ApplyClearSky(false)
	task.wait(Config.ClearingDuration)
end

local function DoRain()
	print("[Weather] Rain")
	ApplyPartlyCloudy(Config.CloudGatherDuration)
	task.wait(Config.CloudGatherDuration)
	ApplyStormClouds(Config.OvercastFormDuration)
	task.wait(Config.OvercastFormDuration)

	SetRain("light")
	task.wait(Config.RainDuration)
	SetRain("off")

	ApplyClearSky(false)
	task.wait(Config.ClearingDuration)
end

local function DoThunderstorm()
	print("[Weather] Thunderstorm")
	ApplyPartlyCloudy(Config.CloudGatherDuration)
	task.wait(Config.CloudGatherDuration)
	ApplyStormClouds(Config.OvercastFormDuration)
	task.wait(Config.OvercastFormDuration)

	-- Light rain phase
	SetRain("light")
	task.wait(Config.LightRainDuration)

	-- Escalate to full storm
	print("[Weather] Storm escalating...")
	ApplyThunderstormClouds(Config.EscalateDuration)
	SetRain("heavy")

	-- Lightning begins
	stormActive = true
	task.spawn(LightningLoop)
	task.wait(Config.ThunderstormDuration)
	stormActive = false

	-- Ease off
	print("[Weather] Storm easing...")
	ApplyStormClouds(Config.StormEaseDuration)
	SetRain("light")
	task.wait(Config.StormEaseDuration)

	SetRain("off")

	ApplyClearSky(false)
	task.wait(Config.ClearingDuration)
end

local WeatherEvents = {
	Clear        = DoClear,
	PartlyCloudy = DoPartlyCloudy,
	Overcast     = DoOvercast,
	Rain         = DoRain,
	Thunderstorm = DoThunderstorm,
}

-- ── Startup ───────────────────────────────────────────────────
SetRain("off")
if LightningFlash then
	LightningFlash.Brightness = 0
	LightningFlash.Contrast   = 0
end
ShowBolts(false)
ApplyClearSky(true)

-- ── Main loop ─────────────────────────────────────────────────
while true do
	local chosen = PickWeather()
	print("[Weather] Rolling: " .. chosen)
	WeatherEvents[chosen]()
	task.wait(Config.WeatherCheckInterval)
end