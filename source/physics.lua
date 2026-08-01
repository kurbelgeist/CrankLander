-- Deterministic fixed-step lander physics and terrain collision.

Physics = {}

local DT_SUB <const> = DT / SUBSTEPS

local function orientation(ax, ay, bx, by, cx, cy)
    return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
end

local function on_segment(ax, ay, bx, by, px, py)
    return px >= math.min(ax, bx) - 0.001 and px <= math.max(ax, bx) + 0.001
       and py >= math.min(ay, by) - 0.001 and py <= math.max(ay, by) + 0.001
end

local function segments_cross(ax, ay, bx, by, cx, cy, dx, dy)
    local o1 = orientation(ax, ay, bx, by, cx, cy)
    local o2 = orientation(ax, ay, bx, by, dx, dy)
    local o3 = orientation(cx, cy, dx, dy, ax, ay)
    local o4 = orientation(cx, cy, dx, dy, bx, by)
    if ((o1 > 0 and o2 < 0) or (o1 < 0 and o2 > 0))
       and ((o3 > 0 and o4 < 0) or (o3 < 0 and o4 > 0)) then
        return true
    end
    if math.abs(o1) < 0.001 and on_segment(ax, ay, bx, by, cx, cy) then return true end
    if math.abs(o2) < 0.001 and on_segment(ax, ay, bx, by, dx, dy) then return true end
    if math.abs(o3) < 0.001 and on_segment(cx, cy, dx, dy, ax, ay) then return true end
    if math.abs(o4) < 0.001 and on_segment(cx, cy, dx, dy, bx, by) then return true end
    return false
end

local function each_segment(level, callback)
    for i = 1, #level.terrain - 1 do
        local a, b = level.terrain[i], level.terrain[i + 1]
        local result = callback(a[1], a[2], b[1], b[2], "terrain")
        if result then return result end
    end
    for _, segment in ipairs(level.obstacles) do
        local result = callback(segment[1], segment[2], segment[3], segment[4], "obstacle")
        if result then return result end
    end
    return false
end

local function collision_hit(lander, level, old_x, old_y)
    local before = lander:collision_points(old_x, old_y)
    local after = lander:collision_points()
    return each_segment(level, function(x1, y1, x2, y2, kind)
        for i = 1, #after do
            if segments_cross(before[i][1], before[i][2], after[i][1], after[i][2],
                              x1, y1, x2, y2) then
                return kind
            end
        end
        -- Current body perimeter catches slow resting intersections.
        for i = 1, 6 do
            local a, b = after[i], after[(i % 6) + 1]
            if segments_cross(a[1], a[2], b[1], b[2], x1, y1, x2, y2) then
                return kind
            end
        end
        return false
    end)
end

local function normalized_angle(angle)
    angle = ((angle + 180) % 360) - 180
    return angle
end

local function landing_score(lander, level, left_x, right_x)
    local pad = level.pad
    local centre = (left_x + right_x) / 2
    local pad_centre = (pad[1] + pad[2]) / 2
    local half_room = math.max(1, (pad[2] - pad[1] - LANDER_FOOT_X * 2) / 2)
    local accuracy = math.max(0, 1 - math.abs(centre - pad_centre) / half_room)
    local fuel = math.max(0, lander.fuel / lander.max_fuel)
    local vertical = math.max(0, 1 - math.abs(lander.vy) / SAFE_VERTICAL_SPEED)
    local horizontal = math.max(0, 1 - math.abs(lander.vx) / SAFE_HORIZONTAL_SPEED)
    local attitude = math.max(0, 1 - math.abs(normalized_angle(lander.angle)) / SAFE_ANGLE)
    return math.floor((fuel * 40 + vertical * 25 + horizontal * 15
        + attitude * 10 + accuracy * 10) + 0.5), accuracy
end

local function attempt_landing(lander, level, old_x, old_y)
    local left_x, left_y, right_x, right_y = lander:feet()
    local _, old_left_y, _, old_right_y = lander:feet(old_x, old_y)
    local pad = level.pad
    local both_inside = left_x >= pad[1] and right_x <= pad[2]
    local crossed = math.max(left_y, right_y) >= pad[3] - 0.001
        and math.max(old_left_y, old_right_y) <= pad[3] + 2
    if not both_inside or not crossed then return nil end

    local angle = math.abs(normalized_angle(lander.angle))
    local safe = lander.vy >= 0 and lander.vy <= SAFE_VERTICAL_SPEED
        and math.abs(lander.vx) <= SAFE_HORIZONTAL_SPEED
        and angle <= SAFE_ANGLE
    if not safe then
        return {
            status = "crashed", reason = "hardLanding", x = lander.x, y = lander.y,
            vx = lander.vx, vy = lander.vy, angle = angle,
        }
    end

    local score, accuracy = landing_score(lander, level, left_x, right_x)
    -- Seat the lowest foot exactly on the pad and freeze the craft upright.
    lander.y = lander.y - (math.max(left_y, right_y) - pad[3])
    lander.vx, lander.vy, lander.angle = 0, 0, 0
    lander.thrusting = false
    lander.settled = true
    local medal = score >= level.gold and "gold"
        or (score >= level.silver and "silver" or "bronze")
    return {
        status = "landed", score = score, medal = medal,
        fuel = lander.fuel, accuracy = accuracy,
    }
end

--- @param lander Lander
--- @param level table generated level definition
--- @param input table {rotation_delta=number, thrust=boolean}
--- @return table event, with status flying|fuelEmpty|landed|crashed
function Physics.step(lander, level, input)
    lander.angle = normalized_angle(lander.angle + (input.rotation_delta or 0))
    lander.thrusting = input.thrust and lander.fuel > 0
    local fuel_became_empty = false

    for _ = 1, SUBSTEPS do
        local old_x, old_y = lander.x, lander.y
        local radians = math.rad(lander.angle)
        if lander.thrusting then
            lander.vx = lander.vx + math.sin(radians) * THRUST_ACCEL * DT_SUB
            lander.vy = lander.vy - math.cos(radians) * THRUST_ACCEL * DT_SUB
            lander.fuel = math.max(0, lander.fuel - FUEL_BURN * DT_SUB)
            if lander.fuel == 0 then
                lander.thrusting = false
                if not lander.fuel_notified then
                    lander.fuel_notified = true
                    fuel_became_empty = true
                end
            end
        end
        lander.vy = lander.vy + level.gravity * DT_SUB

        local speed2 = lander.vx * lander.vx + lander.vy * lander.vy
        if speed2 > MAX_SPEED * MAX_SPEED then
            local scale = MAX_SPEED / math.sqrt(speed2)
            lander.vx = lander.vx * scale
            lander.vy = lander.vy * scale
        end
        lander.x = lander.x + lander.vx * DT_SUB
        lander.y = lander.y + lander.vy * DT_SUB

        local landing = attempt_landing(lander, level, old_x, old_y)
        if landing then return landing end

        local hit = collision_hit(lander, level, old_x, old_y)
        if hit then
            return {
                status = "crashed", reason = hit, x = lander.x, y = lander.y,
                vx = lander.vx, vy = lander.vy, angle = math.abs(lander.angle),
            }
        end
        if lander.x < -18 or lander.x > SCREEN_WIDTH + 18
            or lander.y < -28 or lander.y > SCREEN_HEIGHT + 18 then
            return {
                status = "crashed", reason = "lost", x = lander.x, y = lander.y,
                vx = lander.vx, vy = lander.vy, angle = math.abs(lander.angle),
            }
        end
    end

    if fuel_became_empty then return { status = "fuelEmpty" } end
    return { status = "flying" }
end

-- Exposed only for the stock-Lua unit tests.
Physics._segments_cross = segments_cross
