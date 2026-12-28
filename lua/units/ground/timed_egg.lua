local egg = require("lua/units/ground/egg.lua")

local liquidTerrainTypes = {
	magma = true,
	sludge = true,
	morphium = true,
	supercoolant = true,
	mud_swamp = true,
	mud = true,
	liquid = true,
}

local function ReadString(runtimeData, staticData, key, default)
	if runtimeData ~= nil and runtimeData:HasString(key) then
		return runtimeData:GetString(key)
	end

	return staticData:GetStringOrDefault(key, default)
end

local function ReadFloat(runtimeData, staticData, key, default)
	if runtimeData ~= nil and runtimeData:HasFloat(key) then
		return runtimeData:GetFloat(key)
	end

	return staticData:GetFloatOrDefault(key, default)
end

local function ReadInt(runtimeData, staticData, key, default)
	if runtimeData ~= nil and runtimeData:HasInt(key) then
		return runtimeData:GetInt(key)
	end

	return staticData:GetIntOrDefault(key, default)
end

class 'timed_egg' ( egg )

function timed_egg:__init()
	egg.__init(self, self)
end

function timed_egg:init()
	local ok, err = pcall(function()
		egg.init(self)
		self:StartConfiguration()
	end)

	if not ok then
		LogService:Log("timed_egg:init - " .. tostring(err))
	end
end

function timed_egg:OnLoad()
	local ok, err = pcall(function()
		if self.hatchTime ~= nil then
			self:StartTimerState()
		else
			self:StartConfiguration()
		end
	end)

	if not ok then
		LogService:Log("timed_egg:OnLoad - " .. tostring(err))
	end
end

function timed_egg:StartConfiguration()
	self.timerState = self:CreateStateMachine()
	self.timerState:AddState("configure", { execute="OnExecuteConfigure", interval=0.1 })
	self.timerState:AddState("timer", { execute="OnExecuteTimer", interval=0.1 })
	self.timerState:ChangeState("configure")
end

function timed_egg:StartTimerState()
	self.timerState = self:CreateStateMachine()
	self.timerState:AddState("timer", { execute="OnExecuteTimer", interval=0.1 })
	self.timerState:ChangeState("timer")
end

function timed_egg:OnExecuteConfigure(state)
	local ok, err = pcall(function()
		self:Configure(state)
	end)

	if not ok then
		LogService:Log("timed_egg:OnExecuteConfigure - " .. tostring(err))
	end
end

function timed_egg:Configure(state)
	local runtimeData = EntityService:GetOrCreateDatabase(self.entity)

	self.creatureBlueprint = ReadString(nil, self.data, "creature_blueprint", "")
	self.teamName          = ReadString(nil, self.data, "team", "")
	self.hatchTimeMin      = ReadFloat(runtimeData, self.data, "hatch_time_min", 10)
	self.hatchTimeMax      = ReadFloat(runtimeData, self.data, "hatch_time_max", 10)
	self.minLevel          = ReadInt(runtimeData, self.data, "min_level", 0)
	self.maxLevel          = ReadInt(runtimeData, self.data, "max_level", 0)
	self.unitStateSpawn    = ReadString(runtimeData, self.data, "unit_state_spawn", UNIT_AGGRESSIVE)

	if self.creatureBlueprint == "" then
		LogService:Log("timed_egg:Configure - creature_blueprint is empty")
		state:Exit()
		return
	end

	self.hatchTime = RandFloat(
		math.min(self.hatchTimeMin, self.hatchTimeMax),
		math.max(self.hatchTimeMin, self.hatchTimeMax)
	)
	self.elapsed = 0

	LogService:Log(
		"timed_egg:Configure - creature='" .. self.creatureBlueprint ..
		"' hatch=" .. tostring(self.hatchTime) ..
		" levels=" .. tostring(self.minLevel) .. ".." .. tostring(self.maxLevel)
	)

	self.timerState:ChangeState("timer")
end

function timed_egg:OnExecuteTimer(state, dt)
	local ok, err = pcall(function()
		self:AdvanceTimer(state, dt)
	end)

	if not ok then
		LogService:Log("timed_egg:OnExecuteTimer - " .. tostring(err))
	end
end

function timed_egg:AdvanceTimer(state, dt)
	self.elapsed = (self.elapsed or 0) + dt

	if self.elapsed >= self.hatchTime then
		self:Hatch()
		state:Exit()
	end
end

function timed_egg:Hatch()
	local creatureBlueprint = self:SelectCreatureBlueprint()

	if creatureBlueprint == nil then
		LogService:Log("timed_egg:Hatch - no creature blueprint found")
		return
	end

	local position = EntityService:GetPosition(self.entity)
	local terrainType = EnvironmentService:GetTerrainTypeUnderEntity(self.entity)

	LogService:Log("timed_egg:Hatch - terrain_type='" .. terrainType .. "'")

	if liquidTerrainTypes[terrainType] then
		LogService:Log("timed_egg:Hatch - rejected liquid terrain")
		EntityService:RequestDestroyPattern(self.entity, "spawn")
		return
	end

	if UnitService:IsOnNavigationFreeSpace(position) == false then
		LogService:Log("timed_egg:Hatch - invalid navigation position")
		EntityService:RequestDestroyPattern(self.entity, "spawn")
		return
	end

	local team = EntityService:GetTeam(self.entity)

	if self.teamName ~= "" then
		team = EntityService:GetTeam(self.teamName)
	end

	local creature = EntityService:SpawnEntity(creatureBlueprint, position, team)

	if creature == INVALID_ID then
		LogService:Log("timed_egg:Hatch - failed to spawn '" .. creatureBlueprint .. "'")
		return
	end

	UnitService:SetInitialState(creature, self.unitStateSpawn)
	EntityService:RequestDestroyPattern(self.entity, "spawn")

	LogService:Log(
		"timed_egg:Hatch - spawned '" .. creatureBlueprint ..
		"' entity=" .. tostring(creature) ..
		" state='" .. self.unitStateSpawn .. "'"
	)
end

function timed_egg:SelectCreatureBlueprint()
	local minLevel = math.max(0, math.min(2, self.minLevel))
	local maxLevel = math.max(minLevel, math.min(2, self.maxLevel))
	local level = RandInt(minLevel, maxLevel)
	local candidates = {}

	if level == 1 then
		table.insert(candidates, self.creatureBlueprint .. "_alpha")
	elseif level == 2 then
		table.insert(candidates, self.creatureBlueprint .. "_ultra")
		table.insert(candidates, self.creatureBlueprint .. "_alpha")
	end

	table.insert(candidates, self.creatureBlueprint)

	for _, candidate in ipairs(candidates) do
		if EntityService:IsBlueprintExist(candidate) then
			return candidate
		end
	end

	return nil
end

function timed_egg:OnHatchedEvent(evt)
	local ok, err = pcall(function()
		egg.OnHatchedEvent(self, evt)
	end)

	if not ok then
		LogService:Log("timed_egg:OnHatchedEvent - " .. tostring(err))
	end
end

return timed_egg
