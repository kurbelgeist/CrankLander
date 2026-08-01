local pd <const> = playdate
local snd <const> = pd.sound

Sfx = {}

local voices = {}
local engine_on = false

function Sfx.init()
    voices.engine = snd.synth.new(snd.kWaveNoise)
    voices.engine:setADSR(0.01, 0.03, 0.7, 0.04)

    voices.radio = snd.synth.new(snd.kWaveSquare)
    voices.radio:setADSR(0, 0.03, 0, 0.04)
    voices.land = snd.synth.new(snd.kWaveSine)
    voices.land:setADSR(0, 0.12, 0.35, 0.3)
    voices.crash = snd.synth.new(snd.kWaveNoise)
    voices.crash:setADSR(0, 0.18, 0, 0.25)
    voices.tick = snd.synth.new(snd.kWaveTriangle)
    voices.tick:setADSR(0, 0.02, 0, 0.03)
end

function Sfx.engine(active)
    if active and not engine_on then
        voices.engine:playNote(82, 0.16)
        engine_on = true
    elseif not active and engine_on then
        voices.engine:stop()
        engine_on = false
    end
end

function Sfx.play(name)
    if name == "radio" then
        voices.radio:playNote(920, 0.2, 0.05)
    elseif name == "select" then
        voices.tick:playNote(540, 0.2, 0.04)
    elseif name == "land" then
        voices.land:playNote(520, 0.35, 0.18)
        voices.radio:playNote(780, 0.18, 0.16)
    elseif name == "crash" then
        voices.crash:playNote(90, 0.45, 0.35)
    elseif name == "empty" then
        voices.radio:playNote(180, 0.25, 0.12)
    end
end

