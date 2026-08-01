local pd <const> = playdate

class("Progress").extends()

local MEDAL_RANK <const> = { none = 0, bronze = 1, silver = 2, gold = 3 }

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
                    self.data.missions[id] = {
                        bestScore = math.max(0, math.min(100, tonumber(record.bestScore) or 0)),
                        bestMedal = MEDAL_RANK[record.bestMedal] and record.bestMedal or "none",
                        bestFuel = math.max(0, tonumber(record.bestFuel) or 0),
                    }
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

