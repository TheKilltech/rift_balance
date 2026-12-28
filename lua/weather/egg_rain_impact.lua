local debug_log = require("lua/utils/debug_log.lua")
local log = debug_log.Get("egg_rain", debug_log.levels.WARN)

class 'egg_rain_impact' ( LuaEntityObject )

local liquidTerrainTypes = {
	magma        = true,
	sludge       = true,
	morphium     = true,
	supercoolant = true,
	mud_swamp    = true,
	mud          = true,
	liquid       = true,
}

function egg_rain_impact:__init()
	LuaEntityObject.__init(self, self)
end

function egg_rain_impact:init()
	local ok, err = pcall(function()
		self:OnInit()
	end)

	if not ok then
		log.error("egg_rain_impact:init - %s", err)
	end
end

function egg_rain_impact:OnInit()
	if not is_server then
		return
	end

	local params         = _G.g_egg_rain_params    or {}
	local eggBp          = params.egg_blueprint    or self.data:GetStringOrDefault("egg_blueprint", "units/ground/timed_egg_stickrid")
	local hatchTimeMin   = params.hatch_time_min   or self.data:GetFloatOrDefault("hatch_time_min", 60)
	local hatchTimeMax   = params.hatch_time_max   or self.data:GetFloatOrDefault("hatch_time_max", 90)
	local minLevel       = params.min_level        or self.data:GetIntOrDefault("min_level", 0)
	local maxLevel       = params.max_level        or self.data:GetIntOrDefault("max_level", 2)
	local unitStateSpawn = params.unit_state_spawn or self.data:GetStringOrDefault("unit_state_spawn", UNIT_AGGRESSIVE)

	local pos           = EntityService:GetPosition(self.entity)
	local terrainHeight = EnvironmentService:GetTerrainHeight(pos)
	local terrainType   = EnvironmentService:GetTerrainTypeUnderEntity(self.entity)
	pos.y = math.max(terrainHeight + 0.1, pos.y)

	log.debug("egg_rain_impact:OnInit - terrain_type='%s'", terrainType)

	if liquidTerrainTypes[terrainType] then
		log.info("egg_rain_impact:OnInit - rejected liquid terrain")
		return
	end

	if UnitService:IsOnNavigationFreeSpace(pos) == false then
		log.info("egg_rain_impact:OnInit - invalid navigation position")
		return
	end

	log.debug("egg_rain_impact:OnInit - egg bp='%s' exists=%s pos=%.2f,%.2f,%.2f",eggBp, tostring(EntityService:IsBlueprintExist(eggBp)), pos.x, pos.y, pos.z)
	
	local team = EntityService:GetTeam("no_team")
	local egg  = EntityService:SpawnEntity(eggBp, pos, team)
	
	if egg == INVALID_ID then
		log.error("egg_rain_impact:OnInit - failed to spawn '%s'", eggBp)
	else
		local runtimeData = EntityService:GetOrCreateDatabase(egg)
		runtimeData:SetFloat("hatch_time_min", hatchTimeMin)
		runtimeData:SetFloat("hatch_time_max", hatchTimeMax)
		runtimeData:SetInt("min_level", minLevel)
		runtimeData:SetInt("max_level", maxLevel)
		runtimeData:SetString("unit_state_spawn", unitStateSpawn)

		log.debug("egg_rain_impact:OnInit - configured timed egg %s", tostring(egg))
	end
end

function egg_rain_impact:OnLoad()
end

return egg_rain_impact
