local pd <const> = playdate
local gfx <const> = pd.graphics

Art = {}
ART = {}

local function bake_text(text)
    local font = gfx.getSystemFont()
    local image = gfx.image.new(font:getTextWidth(text), font:getHeight())
    gfx.pushContext(image)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.drawText(text, 0, 0)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
    gfx.popContext()
    return image
end

function Art.build()
    ART.logo = bake_text("CRANKLANDER")
    ART.touchdown = bake_text("TOUCHDOWN")
end

function Art.stars(seed, count)
    local state = seed
    local stars = {}
    for _ = 1, count or 34 do
        state = (state * 1103515245 + 12345) % 2147483647
        local x = state % SCREEN_WIDTH
        state = (state * 1103515245 + 12345) % 2147483647
        local y = 28 + state % 115
        stars[#stars + 1] = { x, y, state % 9 == 0 }
    end
    return stars
end

function Art.draw_stars(stars, frame)
    gfx.setColor(gfx.kColorWhite)
    for i, star in ipairs(stars) do
        if not star[3] or (frame + i * 7) % 48 > 6 then
            gfx.fillRect(star[1], star[2], 1, 1)
        end
    end
end

function Art.draw_earth(spec)
    local x, y, radius = spec[1], spec[2], spec[3]
    if radius <= 5 then return end
    -- Several levels sit the disc high enough that the HUD's black plate would
    -- slice it into a broken arc; push it clear rather than crop it.
    y = math.max(y, HUD_HEIGHT + radius + 2)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawCircleAtPoint(x, y, radius)
    gfx.drawArc(x, y, radius - 3, 70, 250)
    gfx.drawLine(x - radius + 3, y + 2, x + radius - 3, y + 2)
end

function Art.draw_distant_ridge(seed)
    gfx.setColor(gfx.kColorWhite)
    local base = 157 + seed % 8
    local previous_x, previous_y = 0, base
    for x = 40, 400, 40 do
        local y = base - ((seed + x * 17) % 19)
        gfx.drawLine(previous_x, previous_y, x, y)
        previous_x, previous_y = x, y
    end
end

function Art.draw_terrain(level, frame)
    -- A thin distant ridge adds depth without obscuring collision geometry.
    Art.draw_distant_ridge(level.stars)

    local polygon = {}
    for _, point in ipairs(level.terrain) do
        polygon[#polygon + 1] = point[1]
        polygon[#polygon + 1] = point[2]
    end
    polygon[#polygon + 1] = SCREEN_WIDTH
    polygon[#polygon + 1] = SCREEN_HEIGHT
    polygon[#polygon + 1] = 0
    polygon[#polygon + 1] = SCREEN_HEIGHT
    gfx.setPattern({ 0xaa, 0x55, 0xaa, 0x55, 0xaa, 0x55, 0xaa, 0x55 })
    gfx.fillPolygon(table.unpack(polygon))

    gfx.setColor(gfx.kColorWhite)
    gfx.setLineWidth(1)
    for i = 1, #level.terrain - 1 do
        local a, b = level.terrain[i], level.terrain[i + 1]
        gfx.drawLine(a[1], a[2], b[1], b[2])
    end
    for _, segment in ipairs(level.obstacles) do
        gfx.setLineWidth(2)
        gfx.drawLine(segment[1], segment[2], segment[3], segment[4])
        gfx.setLineWidth(1)
    end

    local pad = level.pad
    gfx.setLineWidth(3)
    gfx.drawLine(pad[1], pad[3] - 1, pad[2], pad[3] - 1)
    gfx.setLineWidth(1)
    gfx.drawLine(pad[1], pad[3] - 6, pad[1], pad[3])
    gfx.drawLine(pad[2], pad[3] - 6, pad[2], pad[3])
    if frame % 30 < 20 then
        gfx.fillCircleAtPoint(pad[1], pad[3] - 8, 2)
        gfx.fillCircleAtPoint(pad[2], pad[3] - 8, 2)
    end
end

function Art.draw_particles(particles)
    gfx.setColor(gfx.kColorWhite)
    for _, particle in ipairs(particles) do
        if particle.ttl % 3 ~= 0 then
            if particle.size > 1 then
                gfx.fillCircleAtPoint(math.floor(particle.x), math.floor(particle.y), particle.size)
            else
                gfx.fillRect(math.floor(particle.x), math.floor(particle.y), 1, 1)
            end
        end
    end
end

