-- Stock-Lua tests for the fixed-step flight model.

dofile("source/constants.lua")
dofile("source/physics.lua")

local BODY = {
    { -7, -8 }, { 7, -8 }, { 9, 2 }, { 6, 5 },
    { -6, 5 }, { -9, 2 },
}

local function lander(x, y, vx, vy, angle, fuel)
    local object = {
        x = x, y = y, vx = vx or 0, vy = vy or 0, angle = angle or 0,
        fuel = fuel or 100, max_fuel = fuel or 100, fuel_notified = false,
        thrusting = false,
    }
    function object:transform(lx, ly, at_x, at_y)
        local radians = math.rad(self.angle)
        local c, s = math.cos(radians), math.sin(radians)
        return (at_x or self.x) + lx * c - ly * s,
               (at_y or self.y) + lx * s + ly * c
    end
    function object:feet(at_x, at_y)
        local lx, ly = self:transform(-LANDER_FOOT_X, LANDER_FOOT_Y, at_x, at_y)
        local rx, ry = self:transform(LANDER_FOOT_X, LANDER_FOOT_Y, at_x, at_y)
        return lx, ly, rx, ry
    end
    function object:collision_points(at_x, at_y)
        local points = {}
        for _, point in ipairs(BODY) do
            local px, py = self:transform(point[1], point[2], at_x, at_y)
            points[#points + 1] = { px, py }
        end
        local lx, ly, rx, ry = self:feet(at_x, at_y)
        points[#points + 1] = { lx, ly }
        points[#points + 1] = { rx, ry }
        return points
    end
    return object
end

local function level(gravity)
    return {
        gravity = gravity or 20,
        fuel = 100,
        pad = { 120, 280, 200 },
        silver = 70,
        gold = 90,
        terrain = { { 0, 200 }, { 120, 200 }, { 280, 200 }, { 400, 200 } },
        obstacles = {},
    }
end

local function near(actual, expected, epsilon, label)
    assert(math.abs(actual - expected) <= epsilon,
        string.format("%s: expected %.6f, got %.6f", label, expected, actual))
end

assert(Physics._segments_cross(0, 0, 10, 10, 0, 10, 10, 0))
assert(not Physics._segments_cross(0, 0, 4, 0, 6, 0, 10, 0))

do
    local craft = lander(200, 40, 0, 0, 0, 100)
    local event = Physics.step(craft, level(20), { rotation_delta = 0, thrust = false })
    assert(event.status == "flying")
    near(craft.vy, 20 * DT, 0.0001, "gravity velocity")
    near(craft.y, 40 + 20 * DT * DT * 0.75, 0.01, "semi-implicit position")
end

do
    local craft = lander(200, 40, 0, 0, 0, 100)
    Physics.step(craft, level(20), { rotation_delta = 0, thrust = true })
    near(craft.vy, (20 - THRUST_ACCEL) * DT, 0.0001, "upright thrust")
    near(craft.fuel, 100 - FUEL_BURN * DT, 0.0001, "fuel burn")
end

-- The drawn nose and the engine force must point toward the same side.
do
    local right = lander(200, 40, 0, 0, 30, 100)
    local right_nose_x = right:transform(0, -12)
    assert(right_nose_x > right.x, "positive angle should draw the nose to the right")
    Physics.step(right, level(0), { rotation_delta = 0, thrust = true })
    assert(right.vx > 0, "right-tilted craft should accelerate right")

    local left = lander(200, 40, 0, 0, -30, 100)
    local left_nose_x = left:transform(0, -12)
    assert(left_nose_x < left.x, "negative angle should draw the nose to the left")
    Physics.step(left, level(0), { rotation_delta = 0, thrust = true })
    assert(left.vx < 0, "left-tilted craft should accelerate left")
end

do
    local craft = lander(200, 188.7, 0, 10, 0, 100)
    local event
    for _ = 1, 4 do
        event = Physics.step(craft, level(0), { rotation_delta = 0, thrust = false })
        if event.status ~= "flying" then break end
    end
    assert(event.status == "landed", "safe approach should land, got "
        .. tostring(event.status) .. " / " .. tostring(event.reason))
    assert(event.medal == "gold", "gentle centered landing should earn gold")
    near(craft.y, 189, 0.01, "lander seated on pad")
end

do
    local craft = lander(200, 188.2, 0, 45, 0, 100)
    local event = Physics.step(craft, level(0), { rotation_delta = 0, thrust = false })
    assert(event.status == "crashed" and event.reason == "hardLanding",
        "fast touchdown should crash")
end

do
    local craft = lander(60, 188.7, 0, 10, 0, 100)
    local event
    for _ = 1, 4 do
        event = Physics.step(craft, level(0), { rotation_delta = 0, thrust = false })
        if event.status ~= "flying" then break end
    end
    assert(event.status == "crashed", "touching terrain outside pad should crash")
end

do
    local craft = lander(200, 40, 300, 0, 0, 100)
    Physics.step(craft, level(0), { rotation_delta = 0, thrust = false })
    assert(math.abs(craft.vx) <= MAX_SPEED + 0.001, "speed cap should prevent tunneling")
end

print("physics tests passed")
