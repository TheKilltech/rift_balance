local debug_log = require("lua/utils/debug_log.lua")
local log = debug_log.Get("egg_rain", debug_log.levels.WARNING)

class 'egg_rain' ( LuaGraphNode )

function egg_rain:__init()
	LuaGraphNode.__init(self, self)
end

function egg_rain:init()
	self.fsm = self:CreateStateMachine()
	self.fsm:AddState("wait", { from="*", enter="OnEnterWait", exit="OnExitWait" })
end

function egg_rain:Activated()
	local ok, err = pcall(function()
		self:StartEggRain()
	end)

	if not ok then
		log.error("egg_rain:Activated - %s", err)
	end
end

function egg_rain:StartEggRain()
	local weatherBlueprint  = self.data:GetString("blueprint")
	local type              = self.data:GetStringOrDefault("type", "in_place")
	local warningBlueprint  = self.data:GetStringOrDefault("warning_bp", "")
	local duration          = self.data:GetInt("duration")
	local durationMax       = self.data:GetIntOrDefault("duration_max", 90)
	local spawnTime         = self.data:GetFloat("spawn_time")
	local delay             = self.data:GetFloatOrDefault("delay", 0.0)
	local radius            = self.data:GetInt("radius")
	local meteorsInOneSpawn = self.data:GetInt("meteors_in_one_spawn")

	_G.g_egg_rain_params = {
		egg_blueprint      = self.data:GetStringOrDefault("egg_blueprint", "units/ground/timed_egg_stickrid"),
		hatch_time_min     = self.data:GetFloatOrDefault("hatch_time_min", 30),
		hatch_time_max     = self.data:GetFloatOrDefault("hatch_time_max", 45),
		min_level          = self.data:GetIntOrDefault("min_level", 0),
		max_level          = self.data:GetIntOrDefault("max_level", 2),
		unit_state_spawn   = self.data:GetStringOrDefault("unit_state_spawn", UNIT_AGGRESSIVE),
	}

	self.timer = math.random(duration, durationMax)

	MeteorService:SpawnMeteorShower(
		CameraService:GetLeadingPlayerCamera(),
		weatherBlueprint,
		self.timer,
		spawnTime,
		radius,
		meteorsInOneSpawn,
		delay,
		warningBlueprint,
		type
	)

	self.fsm:ChangeState("wait")
end

function egg_rain:OnEnterWait(state)
	local ok, err = pcall(function()
		state:SetDurationLimit(self.timer)
	end)

	if not ok then
		log.error("egg_rain:OnEnterWait - %s", err)
	end
end

function egg_rain:OnExitWait(state)
	local ok, err = pcall(function()
		self:SetFinished()
	end)

	if not ok then
		log.error("egg_rain:OnExitWait - %s", err)
	end
end

return egg_rain
