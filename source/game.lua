local pd <const> = playdate
local gfx <const> = pd.graphics

class("Game").extends()

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

function Game:init()
    Game.super.init(self)
    Art.build()
    Sfx.init()
    self.progress = Progress()
    self.lander = Lander()
    self.demo_lander = Lander()
    self.demo_lander.x, self.demo_lander.y = 200, 125
    self.title_stars = Art.stars(1969, 42)
    self.frame = 0
    self.blink_visible = true
    self.selected = self.progress.data.unlockedMission
    self.select_crank = 0
    self.particles = {}
    self.radio_text, self.radio_t = nil, 0
    self.wait_for_a_release = false
    self:_install_menu()

    if DEBUG_START_MISSION then
        self:_load_level(clamp(DEBUG_START_MISSION, 1, #LEVEL_ORDER))
        self.state = STATE_BRIEF
    else
        self.state = STATE_TITLE
    end
end

function Game:_install_menu()
    local menu = pd.getSystemMenu()
    menu:addMenuItem("Restart mission", function()
        if self.level then
            Sfx.engine(false)
            self:_load_level(self.level.index)
            self.state = STATE_BRIEF
        end
    end)
    menu:addMenuItem("Mission log", function()
        Sfx.engine(false)
        self:_enter_select()
    end)
    menu:addMenuItem("Erase progress", function()
        Sfx.engine(false)
        if self.state ~= STATE_RESET_CONFIRM then self.state_before_reset = self.state end
        self.state = STATE_RESET_CONFIRM
    end)
end

function Game:_enter_select()
    self.state = STATE_SELECT
    self.selected = clamp(self.selected or self.progress.data.unlockedMission,
        1, self.progress.data.unlockedMission)
    self.select_crank = 0
    pd.getCrankChange()
end

function Game:_load_level(index)
    self.level = Levels.by_index(index)
    self.lander:reset(self.level)
    self.level_stars = Art.stars(self.level.stars, 34)
    self.particles = {}
    self.elapsed_frames = 0
    self.radio_text, self.radio_t = nil, 0
    self.result, self.result_timer = nil, 0
    self.wait_for_a_release = true
end

function Game:_begin_level()
    self.lander:reset(self.level)
    self.particles = {}
    self.elapsed_frames = 0
    self.radio_text = self.level.index == 1 and "KEEP BOTH FEET BETWEEN THE LIGHTS" or "DESCENT CLEARED"
    self.radio_t = 100
    self.state = STATE_PLAYING
    self.wait_for_a_release = true
    pd.getCrankChange() -- turning on the brief must not spin the lander on frame one
    Sfx.play("radio")
end

function Game:_move_selection(delta)
    if delta == 0 then return end
    local previous = self.selected
    self.selected = clamp(self.selected + delta, 1, self.progress.data.unlockedMission)
    if self.selected ~= previous then Sfx.play("select") end
end

function Game:_update_select()
    self.select_crank += pd.getCrankChange()
    local delta = 0
    if self.select_crank >= 45 then delta, self.select_crank = 1, 0 end
    if self.select_crank <= -45 then delta, self.select_crank = -1, 0 end
    if pd.buttonJustPressed(pd.kButtonLeft) then delta = -1 end
    if pd.buttonJustPressed(pd.kButtonRight) then delta = 1 end
    if pd.buttonJustPressed(pd.kButtonUp) then delta = -4 end
    if pd.buttonJustPressed(pd.kButtonDown) then delta = 4 end
    self:_move_selection(delta)
    if pd.buttonJustPressed(pd.kButtonA) then
        self:_load_level(self.selected)
        self.state = STATE_BRIEF
        Sfx.play("radio")
    elseif pd.buttonJustPressed(pd.kButtonB) then
        self.state = STATE_TITLE
    end
    Screens.draw_select(self)
end

function Game:_update_brief()
    if pd.buttonJustPressed(pd.kButtonA) then
        self:_begin_level()
    elseif pd.buttonJustPressed(pd.kButtonB) then
        self:_enter_select()
    end
    Screens.draw_brief(self)
end

function Game:_add_exhaust()
    if self.frame % 3 ~= 0 or #self.particles >= 28 then return end
    local x, y = self.lander:transform(0, 10)
    local radians = math.rad(self.lander.angle)
    self.particles[#self.particles + 1] = {
        x = x, y = y,
        vx = -math.sin(radians) * 20 + ((self.frame % 5) - 2),
        vy = math.cos(radians) * 24,
        ttl = 14, size = 1,
    }
end

function Game:_burst(kind)
    local count = kind == "crash" and 26 or 14
    for i = 1, count do
        local angle = (i / count) * math.pi * 2
        local speed = kind == "crash" and (35 + (i % 6) * 9) or (15 + (i % 4) * 5)
        self.particles[#self.particles + 1] = {
            x = self.lander.x, y = self.lander.y + 7,
            vx = math.cos(angle) * speed,
            vy = math.sin(angle) * speed - (kind == "crash" and 16 or 5),
            ttl = kind == "crash" and 48 or 32,
            size = kind == "crash" and (i % 3 == 0 and 2 or 1) or 1,
        }
    end
end

function Game:_update_particles()
    for i = #self.particles, 1, -1 do
        local particle = self.particles[i]
        particle.x += particle.vx * DT
        particle.y += particle.vy * DT
        particle.vy += 16 * DT
        particle.vx *= 0.98
        particle.ttl -= 1
        if particle.ttl <= 0 then table.remove(self.particles, i) end
    end
end

function Game:_update_playing()
    self.elapsed_frames += 1
    if self.wait_for_a_release and not pd.buttonIsPressed(pd.kButtonA) then
        self.wait_for_a_release = false
    end

    local rotation = pd.getCrankChange() * CRANK_ROTATION_GEAR
    if pd.buttonIsPressed(pd.kButtonLeft) then
        rotation -= DPAD_ROTATE_RATE * DT
    elseif pd.buttonIsPressed(pd.kButtonRight) then
        rotation += DPAD_ROTATE_RATE * DT
    end
    local thrust = not self.wait_for_a_release and pd.buttonIsPressed(pd.kButtonA)
    local event = Physics.step(self.lander, self.level, {
        rotation_delta = rotation,
        thrust = thrust,
    })
    Sfx.engine(self.lander.thrusting)
    if self.lander.thrusting then self:_add_exhaust() end
    self:_update_particles()

    if self.radio_t > 0 then self.radio_t -= 1 end
    if event.status == "fuelEmpty" then
        self.radio_text, self.radio_t = "FUEL DEPLETED", 90
        Sfx.play("empty")
    elseif event.status == "landed" then
        Sfx.engine(false)
        self.radio_t = 0
        event.is_best = self.progress:record_landing(self.level, event)
        self.result = event
        self.result_timer = 0
        self.state = STATE_LANDED
        self:_burst("land")
        Sfx.play("land")
    elseif event.status == "crashed" then
        Sfx.engine(false)
        self.radio_t = 0
        self.result = event
        self.result_timer = 0
        self.state = STATE_CRASHED
        self:_burst("crash")
        Sfx.play("crash")
    end

    self:_draw_world(false)
    Hud.draw(self)
end

function Game:_retry()
    self:_load_level(self.level.index)
    self.state = STATE_BRIEF
    Sfx.play("radio")
end

function Game:_update_landed()
    if not self.result then
        self:_load_level(self.level and self.level.index or self.selected)
        self.state = STATE_BRIEF
        Screens.draw_brief(self)
        return
    end
    self.result_timer += 1
    self:_update_particles()
    if self.result_timer <= 20 then
        -- Hold on the world so the touchdown burst is actually seen.
        self:_draw_world(true)
        Hud.draw(self)
        return
    end
    if self.result_timer > 20 then
        if pd.buttonJustPressed(pd.kButtonB) then
            self:_retry()
            return
        elseif pd.buttonJustPressed(pd.kButtonA) then
            if self.level.index >= #LEVEL_ORDER then
                self.state = STATE_COMPLETE
                return
            else
                self.selected = self.level.index + 1
                self:_load_level(self.selected)
                self.state = STATE_BRIEF
                Sfx.play("radio")
                return
            end
        end
    end
    Screens.draw_landed(self)
end

function Game:_update_crashed()
    if not self.result then
        self:_load_level(self.level and self.level.index or self.selected)
        self.state = STATE_BRIEF
        Screens.draw_brief(self)
        return
    end
    self.result_timer += 1
    self:_update_particles()
    if self.result_timer <= 20 then
        -- Hold on the world so the explosion and the shake are actually seen.
        self:_draw_world(true)
        Hud.draw(self)
        return
    end
    if pd.buttonJustPressed(pd.kButtonA) then
        self:_retry()
        return
    elseif pd.buttonJustPressed(pd.kButtonB) then
        self:_enter_select()
        return
    end
    Screens.draw_crashed(self)
end

function Game:_update_reset_confirm()
    if pd.buttonJustPressed(pd.kButtonA) then
        self.progress:clear()
        -- the mission flown before is locked again: "Restart mission" must not load it
        self.level = nil
        self.selected = 1
        self:_enter_select()
        Sfx.play("radio")
    elseif pd.buttonJustPressed(pd.kButtonB) then
        self.state = self.state_before_reset or STATE_TITLE
        self.wait_for_a_release = true
    end
    Screens.draw_reset_confirm(self)
end

function Game:_draw_world(shaking)
    local offset_x, offset_y = 0, 0
    if shaking and self.result_timer < 22 then
        local trauma = (22 - self.result_timer) / 22
        offset_x = math.sin(self.result_timer * 2.1) * trauma * 5
        offset_y = math.sin(self.result_timer * 2.9) * trauma * 3
    end
    gfx.setDrawOffset(offset_x, offset_y)
    gfx.clear(gfx.kColorBlack)
    gfx.setColor(gfx.kColorWhite)
    Art.draw_stars(self.level_stars, self.frame)
    Art.draw_earth(self.level.earth)
    Art.draw_terrain(self.level, self.frame)
    Art.draw_particles(self.particles)
    if self.state ~= STATE_CRASHED or self.result_timer < 5 then
        self.lander:draw(self.frame)
    end
    gfx.setDrawOffset(0, 0)
end

function Game:update()
    self.frame += 1
    self.blink_visible = (self.frame % 50) < 36
    self:_debug_showcase()

    -- the crank is only read in select and flight; drain it everywhere else so
    -- a turn on a card never lands on the next screen
    if self.state ~= STATE_SELECT and self.state ~= STATE_PLAYING then pd.getCrankChange() end

    if self.state == STATE_TITLE then
        local t = self.frame * 0.02
        self.demo_lander.x = 200 + math.sin(t * 0.55) * 52
        self.demo_lander.y = 137 + math.sin(t * 0.31) * 5
        self.demo_lander.angle = math.sin(t * 0.72) * 11
        self.demo_lander.thrusting = self.frame % 70 < 24
        if pd.buttonJustPressed(pd.kButtonA) then
            self:_enter_select()
            Sfx.play("radio")
        end
        Title.draw(self)
    elseif self.state == STATE_SELECT then
        self:_update_select()
    elseif self.state == STATE_BRIEF then
        self:_update_brief()
    elseif self.state == STATE_PLAYING then
        self:_update_playing()
    elseif self.state == STATE_LANDED then
        self:_update_landed()
    elseif self.state == STATE_CRASHED then
        self:_update_crashed()
    elseif self.state == STATE_COMPLETE then
        if pd.buttonJustPressed(pd.kButtonA) then self:_enter_select() end
        Title.draw_complete(self)
    elseif self.state == STATE_RESET_CONFIRM then
        self:_update_reset_confirm()
    end
end

function Game:_debug_showcase()
    if not DEBUG_SHOWCASE or not pd.isSimulator then return end
    if self.frame == 55 then
        self:_enter_select()
    elseif self.frame == 110 then
        self:_load_level(1)
        self.state = STATE_BRIEF
    elseif self.frame == 165 then
        self:_begin_level()
    elseif self.frame == 220 then
        self.result = { status = "landed", score = 91, medal = "gold",
            fuel = 73.4, is_best = true }
        self.result_timer = 30
        self.state = STATE_LANDED
    elseif self.frame == 275 then
        self.result = { status = "crashed", reason = "hardLanding",
            vx = 23, vy = 41, angle = 14 }
        self.result_timer = 10
        self.state = STATE_CRASHED
    elseif self.frame == 330 then
        self.state_before_reset = STATE_SELECT
        self.state = STATE_RESET_CONFIRM
    elseif self.frame == 385 then
        self.state = STATE_COMPLETE
    end
end

function Game:debug_key(key)
    if not DEBUG_KEYS or not pd.isSimulator then return end
    if key == "1" then
        Sfx.engine(false)
        self.state = STATE_TITLE
    elseif key == "2" then
        Sfx.engine(false)
        self:_enter_select()
    elseif key == "3" then
        Sfx.engine(false)
        if not self.level then self:_load_level(self.selected) end
        self.state = STATE_BRIEF
    elseif key == "4" then
        if not self.level then self:_load_level(self.selected) end
        self:_begin_level()
    elseif key == "[" and self.level then
        self:_load_level(math.max(1, self.level.index - 1))
        self.state = STATE_BRIEF
    elseif key == "]" and self.level then
        self:_load_level(math.min(#LEVEL_ORDER, self.level.index + 1))
        self.state = STATE_BRIEF
    elseif (key == "5" or key == "l") and self.level then
        self.result = { status = "landed", score = 91, medal = "gold",
            fuel = self.lander.fuel, is_best = false }
        self.result_timer = 30
        self.state = STATE_LANDED
    elseif (key == "6" or key == "c") and self.level then
        self.result = { status = "crashed", reason = "terrain",
            vx = self.lander.vx, vy = self.lander.vy, angle = self.lander.angle }
        self.result_timer = 8
        self.state = STATE_CRASHED
        self:_burst("crash")
    elseif (key == "9" or key == "s") and DEBUG_CAPTURE_DIR then
        pd.simulator.writeToFile(gfx.getDisplayImage(),
            DEBUG_CAPTURE_DIR .. "simulator-" .. self.state .. ".png")
    end
end
