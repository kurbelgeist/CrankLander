-- Deterministic campaign playability test using the production flight model.
--
-- The pilot is intentionally limited to 120 degrees/second rotation and binary
-- thrust, like ordinary Playdate input. Each mission passes only if at least
-- one conservative approach profile reaches its pad without skipping collision.

dofile("source/constants.lua")
dofile("source/levels.lua")
dofile("source/physics.lua")

local BODY <const> = {
    { -7, -8 }, { 7, -8 }, { 9, 2 }, { 6, 5 },
    { -6, 5 }, { -9, 2 },
}

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function normalized_angle(angle)
    return ((angle + 180) % 360) - 180
end

local function new_lander(level)
    local craft = {
        x = level.start[1], y = level.start[2], angle = level.start[3],
        vx = level.velocity[1], vy = level.velocity[2],
        fuel = level.fuel, max_fuel = level.fuel,
        fuel_notified = false, thrusting = false,
    }
    function craft:transform(lx, ly, at_x, at_y)
        local radians = math.rad(self.angle)
        local c, s = math.cos(radians), math.sin(radians)
        return (at_x or self.x) + lx * c - ly * s,
               (at_y or self.y) + lx * s + ly * c
    end
    function craft:feet(at_x, at_y)
        local lx, ly = self:transform(-LANDER_FOOT_X, LANDER_FOOT_Y, at_x, at_y)
        local rx, ry = self:transform(LANDER_FOOT_X, LANDER_FOOT_Y, at_x, at_y)
        return lx, ly, rx, ry
    end
    function craft:collision_points(at_x, at_y)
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
    return craft
end

local PROFILES <const> = {
    { cruise_y = 64, speed = 38, approach = 118, angle = 34 },
    { cruise_y = 78, speed = 42, approach = 108, angle = 36 },
    { cruise_y = 92, speed = 46, approach = 98, angle = 38 },
    { cruise_y = 108, speed = 50, approach = 88, angle = 40 },
}

local TRAJECTORIES <const> = {
    { duration = 7.0, power = 1.0 },
    { duration = 8.0, power = 1.0 },
    { duration = 8.5, power = 1.5 },
    { duration = 9.5, power = 2.0 },
    { duration = 10.5, power = 2.0 },
}

local function trajectory_input(craft, level, profile, frame, pulse)
    local duration = profile.duration
    local s = clamp(frame * DT / duration, 0, 1)
    local s2, s3 = s * s, s * s * s
    local start_x, start_y = level.start[1], level.start[2]
    local start_vx = level.velocity[1]
    local target_x = (level.pad[1] + level.pad[2]) / 2
    local target_y = level.pad[3] - LANDER_FOOT_Y + 1.5

    local x = (2 * s3 - 3 * s2 + 1) * start_x
        + (s3 - 2 * s2 + s) * duration * start_vx
        + (-2 * s3 + 3 * s2) * target_x
    local vx = ((6 * s2 - 6 * s) * start_x
        + (3 * s2 - 4 * s + 1) * duration * start_vx
        + (-6 * s2 + 6 * s) * target_x) / duration
    local ax = ((12 * s - 6) * start_x
        + (6 * s - 4) * duration * start_vx
        + (-12 * s + 6) * target_x) / (duration * duration)

    local power = profile.power
    local u = s ^ power
    local du = power * (math.max(s, 0.0001) ^ (power - 1)) / duration
    local ddu = power * (power - 1)
        * (math.max(s, 0.0001) ^ (power - 2)) / (duration * duration)
    local q = 3 * u * u - 2 * u * u * u
    local dq = (6 * u - 6 * u * u) * du
    local ddq = (6 - 12 * u) * du * du + (6 * u - 6 * u * u) * ddu
    local y = start_y + (target_y - start_y) * q
    local vy = (target_y - start_y) * dq
    local ay = (target_y - start_y) * ddq

    local command_ax = ax + (x - craft.x) * 1.15 + (vx - craft.vx) * 1.9
    local command_ay = ay + (y - craft.y) * 1.15 + (vy - craft.vy) * 1.9
    local up = level.gravity - command_ay
    local target_angle = math.deg(math.atan(command_ax, math.max(1, up)))
    target_angle = clamp(target_angle, -48, 48)
    local altitude = target_y - craft.y
    local feet_inside = craft.x >= level.pad[1] + LANDER_FOOT_X + 1
        and craft.x <= level.pad[2] - LANDER_FOOT_X - 1
    if altitude < 42 and feet_inside
        and math.abs(craft.vx) < SAFE_HORIZONTAL_SPEED * 0.65 then
        target_angle = 0
    end

    local error = normalized_angle(target_angle - craft.angle)
    local rotation_delta = clamp(error,
        -DPAD_ROTATE_RATE * DT * (4 / 3), DPAD_ROTATE_RATE * DT * (4 / 3))
    local thrust_need = math.sqrt(command_ax * command_ax + up * up)
    local duty = clamp(thrust_need / THRUST_ACCEL, 0, 1)
    pulse = pulse + duty
    local thrust = false
    if pulse >= 1 then
        pulse = pulse - 1
        thrust = true
    end
    return { rotation_delta = rotation_delta, thrust = thrust }, pulse
end

local function attempt_trajectory(level, profile)
    local craft = new_lander(level)
    local pulse = 0
    for frame = 1, REFRESH_RATE * 18 do
        local input
        input, pulse = trajectory_input(craft, level, profile, frame, pulse)
        local event = Physics.step(craft, level, input)
        if event.status == "landed" then
            return event, frame, level.fuel - craft.fuel
        elseif event.status == "crashed" then
            return nil, string.format("%s vx%.1f vy%.1f a%.1f x%.0f y%.0f f%.1f",
                event.reason, event.vx or craft.vx, event.vy or craft.vy,
                event.angle or craft.angle, craft.x, craft.y, craft.fuel), frame
        end
    end
    return nil, string.format("timeout x%.0f y%.0f vx%.1f vy%.1f a%.1f f%.1f",
        craft.x, craft.y, craft.vx, craft.vy, craft.angle, craft.fuel),
        REFRESH_RATE * 18
end

local function pilot(craft, level, profile, pulse, captured)
    local pad_x = (level.pad[1] + level.pad[2]) / 2
    -- Aim just through the contact plane so the discrete controller crosses it.
    local landing_y = level.pad[3] - LANDER_FOOT_Y + 1.5
    local dx = pad_x - craft.x
    local distance = math.abs(dx)
    local approaching = distance < profile.approach
    local altitude = landing_y - craft.y
    local pad_room = level.pad[2] - level.pad[1] - LANDER_FOOT_X * 2
    local capture_radius = math.max(2, pad_room * 0.22)
    local capture_speed = math.max(0.7, math.min(3, capture_radius * 0.25))
    if distance <= capture_radius and math.abs(craft.vx) <= capture_speed then
        captured = true
    end
    local descending = captured

    local desired_vx
    if distance < 24 then
        desired_vx = clamp(dx * 0.42, -10, 10)
    elseif approaching then
        desired_vx = clamp(dx * 0.20, -24, 24)
    else
        desired_vx = clamp(dx * 0.16, -profile.speed, profile.speed)
    end

    local target_y = descending and landing_y or profile.cruise_y
    local desired_vy
    if descending then
        local descent_cap = altitude < 24 and 7 or (altitude < 52 and 13 or 24)
        desired_vy = clamp(altitude * 0.30, -14, descent_cap)
    else
        desired_vy = clamp((target_y - craft.y) * 0.52, -18, 18)
    end

    local horizontal_accel = clamp((desired_vx - craft.vx) * 1.35,
        -THRUST_ACCEL * 0.62, THRUST_ACCEL * 0.62)
    local target_angle = math.deg(math.asin(horizontal_accel / THRUST_ACCEL))
    target_angle = clamp(target_angle, -profile.angle, profile.angle)
    if descending and altitude < 34 then
        target_angle = 0
    end

    local angle_error = normalized_angle(target_angle - craft.angle)
    local rotation_delta = clamp(angle_error,
        -DPAD_ROTATE_RATE * DT * (4 / 3), DPAD_ROTATE_RATE * DT * (4 / 3))
    local next_angle = normalized_angle(craft.angle + rotation_delta)
    local vertical_authority = THRUST_ACCEL * math.cos(math.rad(next_angle))
    local desired_accel = clamp((desired_vy - craft.vy) * 1.7, -32, 32)
    local duty = clamp((level.gravity - desired_accel) /
        math.max(1, vertical_authority), 0, 1)

    pulse = pulse + duty
    local thrust = false
    if pulse >= 1 then
        pulse = pulse - 1
        thrust = true
    end
    return { rotation_delta = rotation_delta, thrust = thrust }, pulse, captured
end

local function attempt(level, profile)
    local craft = new_lander(level)
    local pulse, captured = 0, false
    for frame = 1, REFRESH_RATE * 30 do
        local input
        input, pulse, captured = pilot(craft, level, profile, pulse, captured)
        local event = Physics.step(craft, level, input)
        if event.status == "landed" then
            return event, frame, level.fuel - craft.fuel
        elseif event.status == "crashed" then
            return nil, string.format("%s vx%.1f vy%.1f a%.1f x%.0f y%.0f f%.1f",
                event.reason, event.vx or craft.vx, event.vy or craft.vy,
                event.angle or craft.angle, craft.x, craft.y, craft.fuel), frame
        end
    end
    return nil, string.format("timeout x%.0f y%.0f vx%.1f vy%.1f a%.1f f%.1f",
        craft.x, craft.y, craft.vx, craft.vy, craft.angle, craft.fuel),
        REFRESH_RATE * 30
end

for index = 1, #LEVEL_ORDER do
    local level = Levels.by_index(index)
    local landed, details, failures = nil, nil, {}
    for profile_index, profile in ipairs(TRAJECTORIES) do
        local event, frames, fuel = attempt_trajectory(level, profile)
        if event then
            landed = event
            details = string.format("%.2fs, %.1f fuel used, %s (T%d)",
                frames / REFRESH_RATE, fuel, event.medal, profile_index)
            break
        else
            failures[#failures + 1] = string.format("T%d %s@%s",
                profile_index, tostring(frames), tostring(fuel))
        end
    end
    for profile_index, profile in ipairs(PROFILES) do
        if landed then break end
        local event, frames, fuel = attempt(level, profile)
        if event then
            landed = event
            details = string.format("%.2fs, %.1f fuel used, %s",
                frames / REFRESH_RATE, fuel, event.medal)
            break
        else
            failures[#failures + 1] = string.format("P%d %s@%s",
                profile_index, tostring(frames), tostring(fuel))
        end
    end
    assert(landed, string.format("mission %02d %s has no validated route",
        index, level.name) .. ": " .. table.concat(failures, ", "))
    print(string.format("%02d %-18s %s", index, level.name, details))
end

-- Medal reachability (v1.1, after a player rightly reported that gold looked
-- impossible): every mission's best measured route (tests/medal_routes.lua,
-- found by search) is replayed and must still earn gold; silver sits 12
-- below gold. A physics or level change that puts gold out of reach fails here.
dofile("tests/medal_routes.lua")
local function clampv(v, a, b) return math.max(a, math.min(b, v)) end
local function frugal(level, p)
	local craft = new_lander(level)
	local padx = (level.pad[1] + level.pad[2]) / 2
	local landing_y = level.pad[3] - LANDER_FOOT_Y + 1.5
	local pulse = 0
	local rate = DPAD_ROTATE_RATE * DT * (4 / 3) * p.rot
	for frame = 1, REFRESH_RATE * 40 do
		local dx = padx - craft.x
		local alt = landing_y - craft.y
		-- time left to fall if we coast: rough
		local tfall = math.max(0.6, (-craft.vy + math.sqrt(math.max(0, craft.vy ^ 2 + 2 * level.gravity * math.max(alt, 1)))) / level.gravity)
		local want_vx = clampv(dx / (tfall * p.lead), -p.vmax, p.vmax)
		local err = want_vx - craft.vx
		local target = 0
		local thrust = false
		local pad_room = (level.pad[2] - level.pad[1]) / 2 - LANDER_FOOT_X - 1
		-- braking need: decel to v0 over the remaining altitude
		local a_net = THRUST_ACCEL - level.gravity
		local need = (craft.vy ^ 2 - p.v0 ^ 2) / (2 * math.max(alt - p.margin, 0.5))
		local braking = craft.vy > p.v0 and need >= a_net * p.brake
		-- terrain clearance: keep above cruise floor while far away
		local low = math.abs(dx) > p.near and craft.y > p.floor
		if braking or low then
			target = 0
			if math.abs(err) > 3 and alt > 30 then target = clampv(math.deg(math.asin(clampv(err * p.kx / THRUST_ACCEL, -0.6, 0.6))), -p.tilt, p.tilt) end
			thrust = true
		elseif math.abs(err) > p.dead and alt > p.hmin then
			target = clampv(err > 0 and p.tilt or -p.tilt, -p.tilt, p.tilt)
			local e = normalized_angle(target - craft.angle)
			thrust = math.abs(e) < 6
		else
			target = 0
		end
		if alt < 30 then target = 0 end
		local e = normalized_angle(target - craft.angle)
		local input = { rotation_delta = clampv(e, -rate, rate), thrust = thrust }
		local ev = Physics.step(craft, level, input)
		if ev.status == "landed" then return ev end
		if ev.status == "crashed" then return nil end
	end
	return nil
end

for index = 1, #LEVEL_ORDER do
    local level = Levels.by_index(index)
    local route = MEDAL_ROUTES[index]
    assert(route, string.format("mission %02d has no medal route", index))
    local event
    if route.kind == "traj" then event = attempt_trajectory(level, route.p)
    else event = frugal(level, route.p) end
    assert(event and event.status == "landed",
        string.format("mission %02d: the medal route no longer lands", index))
    assert(event.medal == "gold", string.format("mission %02d: best route scores %d, gold needs %d",
        index, event.score, level.gold))
    assert(level.gold - level.silver == 12, string.format("mission %02d: silver should sit 12 below gold", index))
    print(string.format("%02d %-18s gold %d reachable (route %d), silver %d", index, level.name, level.gold, event.score, level.silver))
end

print("campaign playability tests passed")
