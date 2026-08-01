local pd <const> = playdate
local gfx <const> = pd.graphics

class("Lander").extends()

local BODY <const> = {
    { -7, -8 }, { 7, -8 }, { 9, 2 }, { 6, 5 },
    { -6, 5 }, { -9, 2 },
}

function Lander:init()
    Lander.super.init(self)
    self:reset({ start = { 200, 40, 0 }, velocity = { 0, 0 }, fuel = 100 })
end

function Lander:reset(level)
    self.x = level.start[1]
    self.y = level.start[2]
    self.angle = level.start[3]
    self.vx = level.velocity[1]
    self.vy = level.velocity[2]
    self.fuel = level.fuel
    self.max_fuel = level.fuel
    self.thrusting = false
    self.fuel_notified = false
    self.settled = false
end

function Lander:transform(lx, ly, at_x, at_y)
    local radians = math.rad(self.angle)
    local c, s = math.cos(radians), math.sin(radians)
    return (at_x or self.x) + lx * c - ly * s,
           (at_y or self.y) + lx * s + ly * c
end

function Lander:feet(at_x, at_y)
    local lx, ly = self:transform(-LANDER_FOOT_X, LANDER_FOOT_Y, at_x, at_y)
    local rx, ry = self:transform(LANDER_FOOT_X, LANDER_FOOT_Y, at_x, at_y)
    return lx, ly, rx, ry
end

function Lander:collision_points(at_x, at_y)
    local points = {}
    for _, point in ipairs(BODY) do
        local x, y = self:transform(point[1], point[2], at_x, at_y)
        points[#points + 1] = { x, y }
    end
    local lx, ly, rx, ry = self:feet(at_x, at_y)
    points[#points + 1] = { lx, ly }
    points[#points + 1] = { rx, ry }
    return points
end

local function line(x1, y1, x2, y2)
    gfx.drawLine(math.floor(x1 + 0.5), math.floor(y1 + 0.5),
                 math.floor(x2 + 0.5), math.floor(y2 + 0.5))
end

function Lander:draw(frame)
    gfx.setColor(gfx.kColorWhite)
    gfx.setLineWidth(1)

    local transformed = {}
    for _, point in ipairs(BODY) do
        local x, y = self:transform(point[1], point[2])
        transformed[#transformed + 1] = { x, y }
    end
    for i = 1, #transformed do
        local a = transformed[i]
        local b = transformed[(i % #transformed) + 1]
        line(a[1], a[2], b[1], b[2])
    end

    -- Cabin window and antenna.
    local wx, wy = self:transform(0, -3)
    gfx.drawCircleAtPoint(math.floor(wx + 0.5), math.floor(wy + 0.5), 3)
    local ax1, ay1 = self:transform(0, -8)
    local ax2, ay2 = self:transform(0, -12)
    line(ax1, ay1, ax2, ay2)

    -- Landing legs remain readable even against patterned terrain.
    local hip_lx, hip_ly = self:transform(-6, 4)
    local hip_rx, hip_ry = self:transform(6, 4)
    local foot_lx, foot_ly, foot_rx, foot_ry = self:feet()
    line(hip_lx, hip_ly, foot_lx, foot_ly)
    line(hip_rx, hip_ry, foot_rx, foot_ry)
    local fl1x, fl1y = self:transform(-15, 11)
    local fr1x, fr1y = self:transform(15, 11)
    line(fl1x, fl1y, foot_lx, foot_ly)
    line(foot_rx, foot_ry, fr1x, fr1y)

    if self.thrusting and self.fuel > 0 then
        local flicker = 12 + (frame % 3) * 2
        local left_x, left_y = self:transform(-4, 5)
        local right_x, right_y = self:transform(4, 5)
        local tip_x, tip_y = self:transform(0, flicker)
        line(left_x, left_y, tip_x, tip_y)
        line(tip_x, tip_y, right_x, right_y)
        if frame % 2 == 0 then
            local inner_x, inner_y = self:transform(0, flicker - 5)
            gfx.fillCircleAtPoint(math.floor(inner_x), math.floor(inner_y), 1)
        end
    end
end
