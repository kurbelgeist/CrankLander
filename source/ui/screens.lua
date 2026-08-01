local pd <const> = playdate
local gfx <const> = pd.graphics

Screens = {}

-- The mission grid is tight enough to need a single glyph; the results panel
-- has room for the whole word.
local MEDAL_LETTER <const> = { gold = "G", silver = "S", bronze = "B", none = "-" }
local MEDAL_WORD <const> = {
    gold = "GOLD", silver = "SILVER", bronze = "BRONZE", none = "NONE",
}

local function centered(text, y)
    local width = gfx.getFont():getTextWidth(text)
    gfx.drawText(text, (SCREEN_WIDTH - width) // 2, y)
end

local function box_text(text, x, y, width, selected)
    if selected then
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRoundRect(x, y, width, 43, 3)
        gfx.setImageDrawMode(gfx.kDrawModeFillBlack)
    else
        gfx.setColor(gfx.kColorWhite)
        gfx.drawRoundRect(x, y, width, 43, 3)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    end
    gfx.drawText(text, x + 6, y + 5)
end

local function begin_screen(label)
    gfx.clear(gfx.kColorBlack)
    gfx.setColor(gfx.kColorWhite)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.drawText(label, 10, 8)
    gfx.drawLine(10, 29, 390, 29)
end

local function footer(left, right_text)
    gfx.drawLine(10, 210, 390, 210)
    gfx.drawText(left, 10, 217)
    local width = gfx.getFont():getTextWidth(right_text)
    gfx.drawText(right_text, 390 - width, 217)
end

local function stat(label, value, center_x)
    local label_width = gfx.getFont():getTextWidth(label)
    local value_width = gfx.getFont():getTextWidth(value)
    gfx.drawText(label, center_x - label_width // 2, 116)
    gfx.drawText(value, center_x - value_width // 2, 140)
end

function Screens.draw_select(game)
    gfx.clear(gfx.kColorBlack)
    gfx.setColor(gfx.kColorWhite)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.drawText("MISSION LOG", 10, 7)
    gfx.drawLine(10, 25, 390, 25)

    for index = 1, #LEVEL_ORDER do
        local col = (index - 1) % 4
        local row = (index - 1) // 4
        local x, y = 10 + col * 97, 35 + row * 52
        local level = Levels.by_index(index)
        local unlocked = game.progress:is_unlocked(index)
        local record = game.progress:record(level.id)
        local medal = record and record.bestMedal or "none"
        local label = string.format("%02d     %s", index, MEDAL_LETTER[medal])
        box_text(label, x, y, 88, game.selected == index)
        if not unlocked then
            gfx.drawLine(x + 8, y + 35, x + 80, y + 8)
        else
            local record_score = record and record.bestScore or 0
            gfx.drawText(string.format("%03d", record_score), x + 6, y + 22)
        end
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    end

    local level = Levels.by_index(game.selected)
    gfx.drawLine(10, 187, 390, 187)
    centered(game.progress:is_unlocked(game.selected) and level.name or "SIGNAL LOCKED", 192)
    footer("CRANK  CHOOSE", "A  OPEN     B  BACK")
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

function Screens.draw_brief(game)
    begin_screen(string.format("MISSION %02d / 12", game.level.index))
    centered(game.level.name, 47)
    centered(game.level.brief, 74)
    gfx.drawLine(45, 101, 355, 101)
    if game.level.index == 1 then
        stat("CRANK", "ROTATE", 82)
        stat("A", "THRUST", 200)
        stat("PAD", "LAND", 318)
        centered("TOUCH DOWN SLOW + UPRIGHT", 172)
    else
        stat("X SPEED", "18 MAX", 82)
        stat("Y SPEED", "32 MAX", 200)
        stat("TILT", "8 MAX", 318)
    end
    footer("A  BEGIN", "B  MISSION LOG")
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

function Screens.draw_landed(game)
    local result = game.result
    begin_screen(string.format("MISSION %02d / 12", game.level.index))
    centered("TOUCHDOWN", 49)
    centered("MISSION CONTROL HAS YOUR SIGNAL", 76)
    gfx.drawLine(45, 101, 355, 101)
    stat("SCORE", string.format("%03d", result.score), 82)
    stat("MEDAL", MEDAL_WORD[result.medal] or "NONE", 200)
    stat("FUEL", string.format("%.1f", result.fuel), 318)
    centered(result.is_best and "NEW PERSONAL BEST" or "DESCENT RECORDED", 176)
    footer(game.level.index < 12 and "A  NEXT" or "A  COMPLETE", "B  RETRY")
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

function Screens.draw_crashed(game)
    begin_screen(string.format("MISSION %02d / 12", game.level.index))
    centered("SIGNAL LOST", 49)
    local reason = game.result.reason == "hardLanding" and "IMPACT OUTSIDE SAFE ENVELOPE"
        or (game.result.reason == "lost" and "LANDER LEFT THE FLIGHT CORRIDOR"
        or "TERRAIN CONTACT")
    centered(reason, 76)
    gfx.drawLine(45, 101, 355, 101)
    stat("X SPEED", tostring(math.floor(math.abs(game.result.vx) + 0.5)), 82)
    stat("Y SPEED", tostring(math.floor(math.abs(game.result.vy) + 0.5)), 200)
    stat("TILT", tostring(math.floor(math.abs(game.result.angle) + 0.5)), 318)
    centered("KEEP BOTH FEET BETWEEN THE LIGHTS", 176)
    footer("A  RETRY", "B  MISSION LOG")
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

function Screens.draw_reset_confirm(game)
    begin_screen("MISSION LOG")
    centered("ERASE ALL PROGRESS?", 57)
    centered("ALL MEDALS AND UNLOCKS", 105)
    centered("WILL BE LOST", 130)
    footer("A  ERASE", "B  KEEP")
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end
