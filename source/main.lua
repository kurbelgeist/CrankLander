import "CoreLibs/object"
import "CoreLibs/graphics"
import "CoreLibs/timer"

import "constants"
import "levels"
import "lander"
import "physics"
import "model/progress"
import "sfx"
import "art"
import "ui/title"
import "ui/hud"
import "ui/screens"
import "game"

local pd <const> = playdate

pd.display.setRefreshRate(REFRESH_RATE)

local game = Game()

function pd.update()
    game:update()
    pd.timer.updateTimers()
end

-- The engine loop is a free-running synth, so it has to be silenced by hand
-- whenever the system takes the foreground.
local function silence()
    Sfx.engine(false)
end

pd.gameWillPause = silence
pd.deviceWillSleep = silence
pd.gameWillTerminate = silence

-- cranking inside the system menu must not turn the lander on resume
function pd.gameWillResume() pd.getCrankChange() end
pd.deviceDidUnlock = pd.gameWillResume   -- unlocking does not go through resume

function pd.keyPressed(key)
    game:debug_key(key)
end

