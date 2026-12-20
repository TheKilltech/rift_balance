local building = require("lua/buildings/building.lua")
require("lua/utils/table_utils.lua")

class 'liquid_pump' ( building )

local PUMP_BLUEPRINTS = {
	"buildings/resources/liquid_pump",
	"buildings/resources/liquid_pump_new",
	"buildings/resources/liquid_pump_new_lvl_2",
	"buildings/resources/liquid_pump_new_lvl_3"
}

local OVERLAP_MODIFIER = "pump_overlap"

function liquid_pump:__init()
	building.__init(self, self)
end

function liquid_pump:CallSafely(callbackName, callback)
	local ok, err = pcall(callback)
	if not ok then
		LogService:Log("liquid_pump " .. callbackName .. " error: " .. tostring(err))
	end
end

function liquid_pump:OnInit()
	self:CallSafely("OnInit", function()
		self:RegisterHandler(self.entity, "StartUpgradingEvent", "OnUpgradingStart")
		self:RegisterHandler(event_sink, "LuaGlobalEvent", "OnLuaGlobalEvent")

		self:InitVariables()
		self:UpdateOverlapPenalty()
		self:NotifyOverlapChanged()
	end)
end

function liquid_pump:OnLoad()
	self:CallSafely("OnLoad", function()
		building.OnLoad(self)
		self:InitVariables()
		self:UpdateOverlapPenalty()
		self:NotifyOverlapChanged()
	end)
end

function liquid_pump:InitVariables()
	self.operationRadius = self.data:GetFloatOrDefault("range", 20)
end

function liquid_pump:OnLuaGlobalEvent(event)
	self:CallSafely("OnLuaGlobalEvent", function()
		if event:GetEvent() == "PumpOverlapChanged" then
			self:UpdateOverlapPenalty()
		end
	end)
end

function liquid_pump:OnActivate()
	self:CallSafely("OnActivate", function()
		self:UpdateOverlapPenalty()
		self:NotifyOverlapChanged()
	end)
end

function liquid_pump:OnDeactivate()
	self:CallSafely("OnDeactivate", function()
		self:SetOverlapModifier(1)
		self:NotifyOverlapChanged()
	end)
end

function liquid_pump:OnBuildingEnd()
	self:CallSafely("OnBuildingEnd", function()
		building.OnBuildingEnd(self)
		self:UpdateOverlapPenalty()
		self:NotifyOverlapChanged()
	end)
end

function liquid_pump:OnDestroy()
	self:CallSafely("OnDestroy", function()
		self:SetOverlapModifier(1)
		self:NotifyOverlapChanged()
	end)
end

function liquid_pump:OnSell()
	self:CallSafely("OnSell", function()
		self:SetOverlapModifier(1)
		self:NotifyOverlapChanged()
	end)
end

function liquid_pump:OnRelease()
	self:CallSafely("OnRelease", function()
		self:SetOverlapModifier(1)
		self:NotifyOverlapChanged()
		building.OnRelease(self)
	end)
end

function liquid_pump:OnUpgradingStart()
	self:CallSafely("OnUpgradingStart", function()
		self:SetOverlapModifier(1)
		self:NotifyOverlapChanged()
	end)
end

function liquid_pump:NotifyOverlapChanged()
	self.data:SetInt("pump_overlap_entity", self.entity)
	QueueEvent("LuaGlobalEvent", event_sink, "PumpOverlapChanged", self.data)
end

function liquid_pump:UpdateOverlapPenalty()
	local radius = self.operationRadius or 20
	if radius <= 0 or not self:IsWorking() then
		self:SetOverlapModifier(1)
		return
	end

	local position     = EntityService:GetPosition(self.entity)
	local efficiency   = 1
	local overlapCount = 0

	for blueprint in Iter(PUMP_BLUEPRINTS) do
		local entities = FindService:FindEntitiesByBlueprintInRadius(self.entity, blueprint, radius * 2)
		for entity in Iter(entities) do
			if rawequal(entity, self.entity) then
				goto continue
			end
			if not BuildingService:IsBuildingFinished(entity) then
				goto continue
			end

			local database = EntityService:GetDatabase(entity)
			if database:GetFloatOrDefault("is_working", 0) <= 0 then
				goto continue
			end

			local distance = Distance(position, EntityService:GetPosition(entity))
			local ratio    = self:CircleOverlapRatio(distance, radius)
			if ratio > 0 then
				efficiency   = efficiency * (1 - ratio)
				overlapCount = overlapCount + 1
			end

			::continue::
		end
	end

	-- Reduce the compounded penalty as the number of overlaps grows.
	efficiency = math.pow(efficiency, 2/(1 + overlapCount))
	self:SetOverlapModifier(math.max(efficiency, 0.1))
end

function liquid_pump:IsWorking()
	if self.working == true then
		return true
	end
	return self.data:GetFloatOrDefault("is_working", 0) > 0
end

function liquid_pump:CircleOverlapRatio(distance, radius)
	if distance >= radius*2 then return 0 end
	if distance <= 0        then return 1 end

	local overlap = 2*radius*radius * math.acos(distance / (radius*2))
	overlap = overlap - distance/2 * math.sqrt(4*radius*radius - distance*distance)
	return overlap / (math.pi*radius*radius)
end

function liquid_pump:SetOverlapModifier(modifier)
	self.overlapModifier = modifier
	BuildingService:SetResourceConverterEfficientyModificator(self.entity, modifier, OVERLAP_MODIFIER)
	self:UpdateBuildingInfo()
end

function liquid_pump:UpdateBuildingInfo()
	if not self.data then return end

	local modifier = self.overlapModifier or 1
	if modifier >= 1 then
		self.data:SetString("stat_categories", "local_group")
		self.data:SetString("local_group.rows", "")
		return
	end

	local yieldChange = string.format("%+.0f", (modifier - 1) * 100) .. "%"
	self.data:SetString("local_group.rows.row1.name", "gui/hud/pump_overlap")
	self.data:SetString("local_group.rows.row1.icon", "gui/hud/building_icons/liquid_pump")
	self.data:SetString("local_group.rows.row1.value", "Yield " .. yieldChange)
	self.data:SetString("stat_categories", "local_group")
	self.data:SetString("local_group.rows", "row1")
end

return liquid_pump
