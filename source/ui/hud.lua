local pd <const> = playdate
local gfx <const> = pd.graphics

Hud = {}

local function right(text, x, y)
    gfx.drawText(text, x - gfx.getFont():getTextWidth(text), y)
end

local function signed(value)
    local rounded = math.floor(math.abs(value) + 0.5)
    return (value >= 0 and "+" or "-") .. rounded
end

local function telemetry(label, value, limit, x)
    gfx.drawText(label .. " " .. signed(value), x, 2)
    if math.abs(value) > limit then
        gfx.fillRect(x + 55, 7, 5, 5)
    end
end

-- Radio chatter sits just under the telemetry strip, on its own black plate so
-- it stays readable over stars, the Earth, and terrain alike.
local function radio(game)
    if not game.radio_text or game.radio_t <= 0 then return end
    local font = gfx.getFont()
    local width = font:getTextWidth(game.radio_text)
    local x = (SCREEN_WIDTH - width) // 2
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRect(x - 4, 23, width + 8, font:getHeight() + 4)
    gfx.setColor(gfx.kColorWhite)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.drawText(game.radio_text, x, 25)
end

function Hud.draw(game)
    local lander = game.lander
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRect(0, 0, SCREEN_WIDTH, HUD_HEIGHT)
    gfx.setColor(gfx.kColorWhite)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)

    gfx.drawText("FUEL", 5, 2)
    gfx.drawRect(41, 5, 82, 9)
    local fuel_width = math.floor(78 * math.max(0, lander.fuel / lander.max_fuel))
    if fuel_width > 0 then gfx.fillRect(43, 7, fuel_width, 5) end

    local angle = ((lander.angle + 180) % 360) - 180
    telemetry("X", lander.vx, SAFE_HORIZONTAL_SPEED, 136)
    telemetry("Y", lander.vy, SAFE_VERTICAL_SPEED, 207)
    telemetry("T", angle, SAFE_ANGLE, 278)
    right(string.format("M%02d", game.level.index), 395, 2)
    radio(game)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end
