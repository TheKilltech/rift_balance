local debug_log = {}

debug_log.enabled = true
debug_log.levels = {
	TRACE    = 1,
	DEBUG    = 2,
	INFO     = 3,
	WARNING  = 4,
	WARN     = 4,
	ERROR    = 5,
	CRITICAL = 6,
}
debug_log.default_level = debug_log.levels.WARN

-- Optional category minimum levels. A local level passed to Get and a category
-- level are ORed: either can enable a severity. This keeps local setup primary
-- while allowing category-wide settings. A missing category uses default_level.
debug_log.categories = {
	egg_rain   = debug_log.levels.WARN,
	timed_egg  = debug_log.levels.WARN,
}

local noop = function() end

function debug_log.IsEnabled(category, level, localLevel)
	local categoryLevel = debug_log.categories[category] or debug_log.default_level

	if not debug_log.enabled then
		return false
	end

	local localEnabled = localLevel ~= nil and level >= localLevel
	local categoryEnabled = level >= categoryLevel

	return localEnabled or categoryEnabled
end

function debug_log.Get(category, localLevel)
	local logger = {}

	local function Create(level)
		if not debug_log.IsEnabled(category, level, localLevel) then
			return noop
		end

		return function(format, ...)
			LogService:Log(string.format(format, ...))
		end
	end

	logger.trace    = Create(debug_log.levels.TRACE)
	logger.debug    = Create(debug_log.levels.DEBUG)
	logger.info     = Create(debug_log.levels.INFO)
	logger.warning  = Create(debug_log.levels.WARNING)
	logger.error    = Create(debug_log.levels.ERROR)
	logger.critical = Create(debug_log.levels.CRITICAL)
	logger.isEnabled = function(level)
		return debug_log.IsEnabled(category, level, localLevel)
	end

	return logger
end

return debug_log
