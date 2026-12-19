local pd <const> = playdate

class("Progress").extends()

local MEDAL_RANK <const> = { none = 0, bronze = 1, silver = 2, gold = 3 }

-- the medal a score earns on a level, by that level's (recalibrated) thresholds
function Progress.medal_for(level, score)
    if score >= level.gold then return "gold" end
    if score >= level.silver then return "silver" end
    return score > 0 and "bronze" or "none"
end

local function defaults()
    return { version = SAVE_VERSION, unlockedMission = 1, missions = {} }
end

function Progress:init()
    Progress.super.init(self)
    local stored = pd.datastore.read(SAVE_KEY)
    self.data = defaults()
    if type(stored) == "table" then
        self.data.unlockedMission = math.max(1,
            math.min(#LEVEL_ORDER, tonumber(stored.unlockedMission) or 1))
        if type(stored.missions) == "table" then
            for id, record in pairs(stored.missions) do
                if LEVELS[id] and type(record) == "table" then
                    local entry = {
                        bestScore = math.max(0, math.min(100, tonumber(record.bestScore) or 0)),
                        bestMedal = MEDAL_RANK[record.bestMedal] and record.bestMedal or "none",
                        bestFuel = math.max(0, tonumber(record.bestFuel) or 0),
                    }
                    -- v1.1 recalibrated the medals: a best score earns at least
                    -- what it earns under today's thresholds (never less than saved)
                    local now = Progress.medal_for(LEVELS[id], entry.bestScore)
                    if MEDAL_RANK[now] > MEDAL_RANK[entry.bestMedal] then entry.bestMedal = now end
                    self.data.missions[id] = entry
                    -- a mission flown opens the next one (v1.1 added missions after 12)
                    local idx = LEVELS[id].index
                    if idx < #LEVEL_ORDER and idx + 1 > self.data.unlockedMission then
                        self.data.unlockedMission = idx + 1
                    end
                end
            end
        end
    end
end

function Progress:save()
    pd.datastore.write(self.data, SAVE_KEY)
end

function Progress:is_unlocked(index)
    return index <= self.data.unlockedMission
end

function Progress:record(id)
    return self.data.missions[id]
end

function Progress:record_landing(level, result)
    local current = self.data.missions[level.id]
        or { bestScore = 0, bestMedal = "none", bestFuel = 0 }
    local is_best = result.score > current.bestScore
    if is_best then current.bestScore = result.score end
    if result.fuel > current.bestFuel then current.bestFuel = result.fuel end
    if MEDAL_RANK[result.medal] > MEDAL_RANK[current.bestMedal] then
        current.bestMedal = result.medal
    end
    self.data.missions[level.id] = current
    if level.index >= self.data.unlockedMission and level.index < #LEVEL_ORDER then
        self.data.unlockedMission = level.index + 1
    end
    self:save()
    return is_best
end

function Progress:clear()
    self.data = defaults()
    self:save()
end

