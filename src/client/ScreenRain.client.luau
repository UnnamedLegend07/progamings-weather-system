local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rain = require(ReplicatedStorage:WaitForChild("Rain"))
local WeatherRemote = ReplicatedStorage:WaitForChild("Pro2021gamingWeatherRemote")

-- Ignore non-solid parts (like jungle leaves/foliage) and invisible parts
Rain:SetCollisionMode(Rain.CollisionMode.Function, function(part)
	return part.CanCollide and part.Transparency < 1
end)

local RainConfig = nil
local isRaining = false

local FADE_IN = TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
local FADE_OUT = TweenInfo.new(5, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
local SHIFT = TweenInfo.new(6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)

local function ApplyRainConfig(cfg)
	if not cfg then return end
	RainConfig = cfg

	Rain:SetColor(cfg.Color)
	Rain:SetDirection(cfg.Direction)
	Rain:SetTransparency(cfg.Transparency)
	Rain:SetLightInfluence(cfg.LightInfluence)
	Rain:SetLightEmission(cfg.LightEmission)
	Rain:SetStraightTexture(cfg.StraightTexture)
	Rain:SetTopDownTexture(cfg.TopDownTexture)
	Rain:SetSplashTexture(cfg.SplashTexture)
end

local function SetRainIntensity(intensity)
	if not RainConfig then return end

	if intensity == "off" then
		if isRaining then
			isRaining = false
			Rain:Disable(FADE_OUT)
		end
	elseif intensity == "light" then
		local t = isRaining and SHIFT or FADE_IN
		Rain:SetSpeedRatio(RainConfig.LightSpeedRatio, t)
		Rain:SetIntensityRatio(RainConfig.LightIntensityRatio, t)
		Rain:SetVolume(RainConfig.LightVolume, t)
		if not isRaining then
			isRaining = true
			Rain:Enable(FADE_IN)
		end
	elseif intensity == "heavy" then
		local t = isRaining and SHIFT or FADE_IN
		Rain:SetSpeedRatio(RainConfig.HeavySpeedRatio, t)
		Rain:SetIntensityRatio(RainConfig.HeavyIntensityRatio, t)
		Rain:SetVolume(RainConfig.HeavyVolume, t)
		if not isRaining then
			isRaining = true
			Rain:Enable(FADE_IN)
		end
	end
end

WeatherRemote.OnClientEvent:Connect(function(command, a)
	if command == "RainConfig" then
		ApplyRainConfig(a)
	elseif command == "Rain" then
		SetRainIntensity(a)
	end
end)

WeatherRemote:FireServer("Ready")

print("[Weather] Client weather sync active")