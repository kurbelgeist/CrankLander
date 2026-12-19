local pd <const> = playdate
local gfx <const> = pd.graphics

Title = {}

local function centered(text, y)
    local width = gfx.getFont():getTextWidth(text)
    gfx.drawText(text, (SCREEN_WIDTH - width) // 2, y)
end

local function logo(image, y, scale)
    local width = image:getSize()
    image:drawScaled((SCREEN_WIDTH - width * scale) // 2, y, scale)
end

function Title.draw(game)
    gfx.clear(gfx.kColorBlack)
    gfx.setColor(gfx.kColorWhite)
    Art.draw_stars(game.title_stars, game.frame)
    Art.draw_earth({ 344, 47, 17 })

    -- An attract-mode descent: a real lander silhouette and a quiet horizon.
    gfx.drawLine(0, 188, 76, 178)
    gfx.drawLine(76, 178, 148, 198)
    gfx.drawLine(148, 198, 256, 198)
    gfx.drawLine(256, 198, 326, 182)
    gfx.drawLine(326, 182, 400, 191)
    gfx.setLineWidth(3)
    gfx.drawLine(148, 197, 256, 197)
    gfx.setLineWidth(1)

    game.demo_lander:draw(game.frame)

    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    logo(ART.logo, 24, 2)
    centered("SIXTEEN DESCENTS", 56)
    centered("ONE WAY HOME", 74)
    centered("CRANK TO TURN   /   A TO THRUST", 94)
    if game.blink_visible then centered("PRESS A", 220) end
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

function Title.draw_complete(game)
    gfx.clear(gfx.kColorBlack)
    gfx.setColor(gfx.kColorWhite)
    Art.draw_stars(game.title_stars, game.frame)
    Art.draw_earth({ 200, 70, 33 })
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    centered(string.format("TRANSMISSION %d/%d", #LEVEL_ORDER, #LEVEL_ORDER), 8)
    logo(ART.touchdown, 116, 3)
    centered("THE QUIET IS DIFFERENT NOW.", 178)
    if game.blink_visible then centered("A  RETURN TO MISSIONS", 214) end
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end
