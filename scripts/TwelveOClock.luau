-- Twelve O'Clock 1.1.0 | slow, controlled wheelies up to near vertical | VISE 0.9.x, game build 1.0.2.1
-- Pull the stick back and give it gas from walking pace. Stick = how high. Gas = feather it up or down.
-- Letting off the gas sinks the front slowly. Let go of the stick and the gas and it drops on its own weight. Left trigger = rear brake, lowers it. Stick forward = drop it.
-- Horn and steer = quick swerve. The menu can put that on the handbrake (RB / R1) instead.
-- On a controller, hold the D-pad FIRST, then tap LB / L1. The other way round belongs to other mods, such as Leonida.
-- Crew: riders who follow and wheelie with you. Hold D-pad right, tap LB / L1 on a bike to call them, or use the settings.
-- Settings: F12, or hold D-pad down, tap LB / L1 on a bike. They're saved between sessions.
-- Copyright (c) 2026 ywsav. All rights reserved. https://github.com/ywsav/twelve-oclock
-- Don't run it with another wheelie mod, such as Better Wheels. Saving this file reloads it in game.

---------------------------------------------------------------- settings
-- The settings menu starts from these and changes them for you. Edit them here only to change the defaults.
local TOP_ANGLE = 78        -- degrees at full stick. 90 is straight up, 82 is the most it allows
local LIFT_SPEED = 75       -- how fast the front comes up, degrees a second
local HANG = 11             -- how fast it sinks with no gas while the stick is held back, degrees a second
local NATURAL = true        -- let go of stick and gas and it falls on its own weight. false = it sinks slowly
local WEIGHT = 240          -- how hard that fall starts from high up. Below 45 degrees it's the game's own gravity
local TURN = 55             -- steering while up, degrees a second. 0 = the game's own
local SWERVE = 98           -- horn and steer: quick swerve, degrees a second. 0 = off
local SWERVE_BUTTON = 1     -- 1 = the horn, 2 = the handbrake, which also drops the wheelie if you don't steer
local LEAN = 10             -- degrees it leans into a turn while up
local CALM_POWER = true     -- softer acceleration while up, so it stays slow
local FADE_MPH = 45         -- help starts fading here, and is gone 20 mph later

-- Not in the menu
local MENU_KEY = "F12"                    -- opens the settings
-- On a controller, on a bike: hold this, then tap LB / L1. LB first and then the D-pad does nothing here.
local MENU_PAD = "DPAD_DOWN"              -- opens the settings
local CREW_PAD = "DPAD_RIGHT"             -- calls the crew or sends them home
local LOW_ANGLE = 28        -- degrees at a light pull
local FEATHER = 9           -- degrees light gas sits below full gas, with the stick held still
local START_MPH = 1.5       -- slowest speed you can start one
local STREET_BIKES = 0.90   -- strength on motorcycles that aren't dirt bikes
local QUADS = 1.0           -- quads and bicycles: it only holds a wheelie you already started
local BICYCLES = 0.6
local KEY = "CTRL"          -- keyboard: W + this key. The pad needs nothing
local LOG_RIDES = false    -- true = writes each wheelie to vise.log when it ends. Turn it on for a bug report

---------------------------------------------------------------- setup
local native, input = vise.native, vise.input
local crewFound, Crew = pcall(require, "TwelveCrew") -- lib/TwelveCrew.luau
if not crewFound or type(Crew) ~= "table" then Crew = nil end
local DIRT = {}
for _, name in ipairs({ "sanchez", "manchez", "enduro" }) do DIRT[string.lower(vise.mm3_64(name))] = true end
local clamp, sqrt, abs = math.clamp, math.sqrt, math.abs
local function num(x) return type(x) == "number" and x == x and abs(x) < math.huge end
local function smooth(x) local u = clamp(x, 0, 1); return u * u * (3 - 2 * u) end

-- What the menu changes. Percentages are of the values above, so 100 is always the mod as it was tuned.
local BASE = { lift = LIFT_SPEED, hang = HANG, weight = WEIGHT, turn = TURN, swerve = SWERVE, low = LOW_ANGLE }
local STANDARD = { on = true, height = clamp(TOP_ANGLE, 50, 82), lift = 100, turn = 100, swerve = 100, lean = LEAN,
    natural = NATURAL, weight = 100, hang = 100, calm = CALM_POWER, fade = FADE_MPH, button = SWERVE_BUTTON, street = true, quads = true, bmx = true,
    crew = false, partner = true, partnerFar = false, partnerSeat = 1, crewMap = true, gang = 1, ride = 1, riders = 3, crewStyle = 2 }
local RANGE = { height = { 50, 82 }, lift = { 50, 150 }, turn = { 0, 150 }, swerve = { 0, 150 }, lean = { 0, 20 },
    weight = { 50, 200 }, hang = { 50, 200 }, fade = { 25, 60 }, button = { 1, 2 },
    gang = { 1, Crew and #Crew.GANGS or 1 }, ride = { 1, Crew and #Crew.BIKES or 1 }, riders = { 0, 6 }, crewStyle = { 1, 3 }, partnerSeat = { 1, 2 } }
local STRENGTH = { -- the one-step setting. Everything it doesn't name stays as you have it
    { height = 60, lift = 75, turn = 75, swerve = 70 },
    { height = STANDARD.height, lift = 100, turn = 100, swerve = 100 },
    { height = 82, lift = 130, turn = 125, swerve = 125 },
}
local dial = table.clone(STANDARD)
do
    local ok, saved = pcall(vise.storage.get, "settings")
    if ok and type(saved) == "table" then
        for k, v in pairs(STANDARD) do
            local mine = saved[k]
            if type(mine) == type(v) and (type(v) == "boolean" or num(mine)) then
                dial[k] = RANGE[k] and math.floor(clamp(mine, RANGE[k][1], RANGE[k][2])) or mine
            end
        end
    end
end
dial.crew = false -- nobody loads until they're called
dial.duo = false -- just your partner, after you pick how they ride
local END_MPH
local function apply()
    TOP_ANGLE, LOW_ANGLE = dial.height, math.min(BASE.low, dial.height - 15)
    LIFT_SPEED, HANG, WEIGHT = BASE.lift * dial.lift / 100, BASE.hang * dial.hang / 100, BASE.weight * dial.weight / 100
    TURN, SWERVE, LEAN = BASE.turn * dial.turn / 100, BASE.swerve * dial.swerve / 100, dial.lean
    NATURAL, CALM_POWER, FADE_MPH, END_MPH = dial.natural, dial.calm, dial.fade, dial.fade + 20
end
apply()

local seat = nil                                      -- any bike, whether or not the settings leave it alone
local bike, kind, strength, nextLook = nil, nil, 0, 0 -- what the player is riding, looked up four times a second
local up = nil                                        -- the wheelie in progress
local fault = false

---------------------------------------------------------------- the game
local function lookUp()
    bike, seat = nil, nil
    local ped = native.call("PLAYER::PLAYER_PED_ID", "->h")
    if not native.handle_valid(ped) then return end
    local v = native.call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    if not native.handle_valid(v) or native.call("ENTITY::DOES_ENTITY_EXIST", "h->b", v) ~= true
        or native.call("VEHICLE::GET_DRIVER_OF_VEHICLE", "h->h", v) ~= ped
        or native.call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", ped, true) ~= false then return end
    local model = native.call("ENTITY::GET_ENTITY_MODEL", "h->u64", v)
    if type(model) ~= "string" then return end
    if DIRT[string.lower(model)] then kind, strength = "dirt", 1
    elseif native.call("VEHICLE::IS_THIS_MODEL_A_BICYCLE", "u64->b", model) == true then kind, strength = "bicycle", BICYCLES
    elseif native.call("VEHICLE::IS_THIS_MODEL_A_QUADBIKE", "u64->b", model) == true then kind, strength = "quad", QUADS
    elseif native.call("VEHICLE::IS_THIS_MODEL_A_BIKE", "u64->b", model) == true then kind, strength = "street", STREET_BIKES
    else return end
    seat = v
    if strength <= 0 or kind == "street" and not dial.street or kind == "quad" and not dial.quads
        or kind == "bicycle" and not dial.bmx then return end
    if kind ~= "bicycle" and native.call("VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING", "h->b", v) ~= true then return end
    if native.call("ENTITY::IS_ENTITY_IN_WATER", "h->b", v) ~= false then return end
    bike = v
end

local function action(id) -- the game's own controls, for pads VISE can't see
    local v = native.call("PAD::GET_CONTROL_NORMAL", "i32,u32->f32", 0, id)
    return num(v) and clamp(v, -1, 1) or 0
end

-- stick back (1) to forward (-1), gas, brake, steer right (1) to left (-1), drop it
local function controls(): (number, number, number, number, boolean)
    if input.is_down(KEY) and input.is_down("W") then
        local steer = (input.is_down("D") and 1 or 0) - (input.is_down("A") and 1 or 0)
        return 0.85, 0.6, input.is_down("S") and 0.5 or 0, steer, input.is_down("SPACE")
    end
    if input.pad_connected() then
        return -input.pad_axis("LY"), input.pad_axis("RT"), input.pad_axis("LT"), input.pad_axis("LX"),
            input.pad_is_down("RB") or input.is_down("SPACE")
    end
    local lean = action(0x8A81C00C)                         -- INPUT_VEH_MOVE_UD
    if lean == 0 then lean = action(0x16D73E1D) end         -- INPUT_VEH_MOVE_DOWN_ONLY
    return lean, action(0x5B9FD4E2), action(0x6E1F639B), action(0xF1E2852C),
        native.call("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, 0x65D24C98) == true
end

-- Sets how fast the bike is rotating, in map axes, radians a second. Measured in game: this one takes. Pushes
-- (APPLY_FORCE_TO_ENTITY) are mostly swallowed or land on the wrong axis.
local function rotate(v, x, y, z)
    native.call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", v, x, y, z)
end

-- How far its right side is above level (0 = upright, below 0 = leaning right), and which way the wheels point.
-- The heading comes from the axle: near straight up, the front swings sideways with every bit of lean, and going by
-- it steered the bike the wrong way when the stick was thrown from one side to the other.
local function sideOf(v)
    local ax, ay, az = native.call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, 0, 0, 0)
    local bx, by, bz = native.call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, 10, 0, 0)
    if not (num(ax) and num(ay) and num(az) and num(bx) and num(by) and num(bz)) then return end
    local rx, ry = (bx - ax) / 10, (by - ay) / 10
    local size = sqrt(rx * rx + ry * ry)
    if size < 0.2 then return clamp((bz - az) / 10, -1, 1) end -- on its side
    return clamp((bz - az) / 10, -1, 1), -ry / size, rx / size
end

---------------------------------------------------------------- one wheelie
local function finish(why)
    local w = up
    up = nil
    if not w or not LOG_RIDES or w.time < 0.5 then return end
    vise.log(string.format("Twelve O'Clock | %s | %.1f s | top %.0f deg | %.0f-%.0f mph | ended: %s",
        w.kind, w.time, w.top, w.slow, w.fast, why))
    -- time:angle/aim/mph/gas/stick/rate/set/steer/turn/tilt, a few times a second
    for i = 1, #w.notes, 4 do -- the log cuts long lines
        vise.log("Twelve O'Clock | ride " .. table.concat(w.notes, " ", i, math.min(i + 3, #w.notes)))
    end
end

local function ride()
    local lean, gas, brake, steer, drop = controls()
    if not (num(lean) and num(gas) and num(brake) and num(steer)) then return finish("no controls") end
    -- The horn is read from the game, so it's whatever button the player has it on. R1 is then left alone.
    local swerving = drop
    if dial.button == 1 then
        drop = false
        swerving = up ~= nil and native.call("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, 0x63A0D258) == true -- INPUT_VEH_HORN
    end
    if not up and (lean < 0.22 or drop or brake > 0.3) then return end
    -- Past the balance point a bike left alone goes over backwards, so a drop is pushed down first, then let go.
    if up and lean < (abs(steer) > 0.6 and -0.6 or -0.25) and not up.drop then up.drop = "stick forward" end

    local v = bike
    if native.call("ENTITY::DOES_ENTITY_EXIST", "h->b", v) ~= true then bike = nil; return finish("bike gone") end
    local x, y, z = native.call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", v)
    local vx, vy, vz = native.call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", v, 0)
    local now = native.call("MISC::GET_GAME_TIMER", "->i32")
    if not (num(x) and num(y) and num(z) and num(vx) and num(vy) and num(vz) and num(now)) then return finish("no data") end
    local flat = sqrt(x * x + y * y)
    local speed = sqrt(vx * vx + vy * vy)
    local mph = speed / 0.44704
    local air = native.call("ENTITY::IS_ENTITY_IN_AIR", "h->b", v) == true

    if not up then
        if flat < 0.5 or air or mph < START_MPH or mph > FADE_MPH or x * vx + y * vy < 0.7 * flat * speed then return end
        local pitch = math.deg(math.atan2(z, flat))
        local tilt = native.call("ENTITY::GET_ENTITY_UPRIGHT_VALUE", "h->f32", v)
        if not num(tilt) or tilt < 0.85 * flat then return end -- leaning over or on its side
        if kind == "bicycle" or kind == "quad" then
            if pitch < 9 or native.call("VEHICLE::IS_VEHICLE_ON_ALL_WHEELS", "h->b", v) ~= false then return end
        elseif gas < 0.06 or pitch < -12 or pitch > 40 then return end
        local _, hx, hy = sideOf(v)
        if not hx then return end
        up = { kind = kind, last = now, hx = hx, hy = hy, pitch = pitch, raw = 0, rate = 0, aim = pitch, base = pitch,
            trim = 0, turn = 0, time = 0, top = pitch, slow = mph, fast = mph, speed = speed, airTime = 0, tilt = nil, roll = 0, fall = 0, free = false, bend = 0, ask = 0, swerve = false, brakeTime = 0,  set = 0, noteAt = 0, notes = {} }
        return
    end

    local w = up
    local step = (now - w.last) * 0.001
    if step == 0 then return end
    if step < 0 or step > 0.15 then return finish("time skip") end
    w.last = now
    w.time += step
    -- With the stick to one side it swerves, and can flick back across until the button is let go.
    -- On the handbrake, holding it a moment without steering drops the wheelie.
    if not swerving then w.swerve, w.brakeTime = false, 0
    elseif SWERVE > 0 and abs(steer) > 0.35 and w.brakeTime < 0.15 and z > 0.3 then w.swerve = true
    elseif drop and not w.swerve then
        w.brakeTime += step
        if w.brakeTime >= 0.15 and not w.drop then w.drop = "handbrake" end
    end

    -- Keep the way the bike points, so the angle still reads right close to straight up and past it.
    local spin = 0
    local tilt, nx, ny = sideOf(v)
    if not tilt then return finish("no data") end
    if nx and nx * w.hx + ny * w.hy > 0 then
        spin = math.deg(math.asin(clamp(w.hx * ny - w.hy * nx, -1, 1))) / step
        w.hx, w.hy = nx, ny
    end
    local pitch = math.deg(math.atan2(z, x * w.hx + y * w.hy))
    local raw = (pitch - w.pitch) / step
    w.pitch = pitch
    if abs(raw) > 420 or abs(spin) > 420 then return finish("crash") end
    if pitch > 104 then return finish("looped out") end
    local ease = 1 - math.exp(-step / 0.040)
    w.rate += (raw - w.rate) * ease
    w.turn += (spin - w.turn) * ease
    w.top, w.slow, w.fast = math.max(w.top, pitch), math.min(w.slow, mph), math.max(w.fast, mph)

    if mph >= END_MPH and (pitch < 40 or mph > END_MPH + 15) then return finish("too fast") end
    if air then -- small hops are fine, real jumps go back to the game
        w.airTime += step
        if w.airTime > 0.25 then return finish("jump") end
    else
        w.airTime = 0
    end
    local pull = clamp((lean - 0.12) / 0.80, 0, 1)
    local rise = pitch - w.base
    if w.drop and pitch < math.max(35, w.base + 12) then return finish(w.drop) end
    if w.time > 0.35 and rise < 7 and (pull == 0 or gas < 0.05 and w.kind ~= "bicycle") then return finish("front down") end
    if w.time > 0.35 and rise < -10 then return finish("nose dip") end

    -- Where the front should be. The stick sets it, the gas feathers it, and it only ever moves smoothly.
    local moving = smooth((mph - 0.4) / 1.4)                -- nearly stopped: let it down
    local want
    if pull > 0 then want = LOW_ANGLE + (TOP_ANGLE - LOW_ANGLE) * pull else want = w.base end
    local sink = 45
    if w.kind ~= "bicycle" then
        if gas < 0.05 then want, sink = w.base, HANG
        else
            want += FEATHER * (clamp((gas - 0.05) / 0.55, 0, 1) - 1)
            if pull == 0 then sink = 28 end
        end
    elseif pull == 0 then sink = 28 end
    -- A stick pushed to the side isn't pulled back any more. That's steering, not letting it down: keep the height.
    if abs(steer) > 0.4 and w.time > 0.35 then
        w.keep = w.keep or w.aim
        if gas < 0.05 and not w.swerve and w.kind ~= "bicycle" then w.keep = math.max(w.base, w.keep - 5 * step) end
        want = math.max(want, w.keep)
    else
        w.keep = nil
    end
    if brake > 0.05 then want, sink = w.base, math.max(sink, 20 + 70 * brake) end
    if w.drop then want, sink = w.base, 170 end
    -- Hands off: stick centred and no gas. It falls like any bike would.
    w.free = NATURAL and pull == 0 and gas < 0.05 and abs(steer) < 0.4 and not w.swerve and not w.drop and w.kind ~= "bicycle"
    if w.free then w.fall = math.min(w.fall + WEIGHT * math.max(0.35, math.cos(math.rad(pitch))) * step, 150)
    else w.fall = 0 end
    if moving < 1 then want = w.base + (want - w.base) * moving end
    -- The faster it goes the lower it's held, so it's never high up when the help ends.
    local top = 82 - 60 * smooth((mph - FADE_MPH) / (0.8 * (END_MPH - FADE_MPH)))
    want = clamp(want, w.base, math.max(w.base, top))
    -- The aim never runs far from the bike, so nothing is stored up behind a bump.
    w.aim = clamp(w.aim + clamp(want - w.aim, -sink * step, LIFT_SPEED * step), pitch - 16, pitch + 22)

    -- Hold it there: carry the front's weight (less of it the higher it is), then correct.
    local hold = (1 - smooth((mph - FADE_MPH) / (END_MPH - FADE_MPH))) * strength
    if pitch > 40 then hold = 1 end
    local fade = hold
    local high = smooth((rise - 9) / 12)
    if w.tilt then w.roll += ((w.tilt - tilt) / step - w.roll) * ease end
    w.tilt = tilt
    if pitch < 60 and abs(tilt) > 0.75 then return finish("fell over") end
    if w.free then
        w.aim = pitch
        w.trim *= math.exp(-step / 0.1)
    end
    -- Below the balance point the game's own gravity takes it, untouched. Above it, start it falling first,
    -- or it would hang there or go over backwards.
    if not air and hold > 0 and not (w.free and pitch < 45) then
        -- Front: how fast it should be moving, then whatever it takes on this bike to really move that fast.
        local go = clamp((w.aim - pitch) * 3.6, w.drop and -150 or -80, LIFT_SPEED)
        if w.free then go = -w.fall end
        if pitch + math.max(0, w.rate) * 0.12 > 85 then go = math.min(go, -35) end
        w.trim = clamp(w.trim + (go - w.rate) * 5 * step, -110, 110)
        w.set = clamp(go * 1.5 + w.trim, -200, 190)
        local ready = smooth(w.time / 0.09) * hold
        local front = w.rate + (w.set - w.rate) * ready
        -- Steering and balance take over as the front comes up. Stick centred: it settles straight and level.
        local s = abs(steer) < 0.15 and 0 or (steer - 0.15 * math.sign(steer)) / 0.85
        if mph < 2 then s = 0 end
        local yaw, roll = w.turn, w.roll
        if TURN > 0 then
            local mix = high * hold
            -- Same idea as the front: add whatever this bike needs to really turn that fast.
            -- Fine near the centre of the stick, full at the edge.
            s *= 0.65 + 0.35 * abs(s)
            local fast = smooth((mph - 18) / 25)
            local ask, lean = -s * TURN * (1 - 0.25 * fast), LEAN * (1 - 0.3 * fast)
            if w.swerve then ask, lean = -s * SWERVE * (1 - 0.2 * fast), LEAN + 14 - 6 * fast end
            -- Plain steering builds gently into the turn, a swerve bites at once. The stick crossing over starts afresh.
            if s * w.ask > 0 then w.ask, w.bend = 0, 0 end
            if s == 0 then w.ask = 0 end
            w.ask = w.swerve and ask or w.ask + (ask - w.ask) * (1 - math.exp(-step / 0.42))
            ask = w.ask
            if s ~= 0 then w.bend = clamp(w.bend + (ask - w.turn) * (w.swerve and 16 or 4) * step * mix, w.swerve and -140 or -60, w.swerve and 140 or 60)
            else w.bend *= math.exp(-step / 0.12) end
            yaw += ((s ~= 0 and ask * (w.swerve and 1.8 or 1.15) + w.bend or w.turn * 0.5) - yaw) * mix
            local level = clamp(5 * (tilt + math.sin(math.rad(lean)) * s), w.swerve and -2.4 or -1.5, w.swerve and 2.4 or 1.5)
            roll += (level - roll) * mix
        end
        local most = w.swerve and 270 or 170
        yaw, roll = clamp(yaw, -most, most), clamp(roll, w.swerve and -2.4 or -1.5, w.swerve and 2.4 or 1.5)
        local f = math.rad(front)
        rotate(v, w.hy * f + w.hx * roll, -w.hx * f + w.hy * roll, math.rad(yaw))
    end

    -- A swerve has to move the bike, not just point it. At speed the tyres barely let it turn, so the way it's
    -- travelling is swung round too, as hard as a bike could take, and never far from where it points.
    local moved = false
    if w.swerve and not air and mph > 4 and hold > 0 then
        local side = w.hx * vy - w.hy * vx                  -- left of where it points
        local ahead = w.hx * vx + w.hy * vy
        if ahead > 0.5 * speed then
            local slip = math.atan2(side, ahead)
            local most = math.rad(SWERVE) * step
            local rate = clamp(math.rad(w.ask), -17 / speed, 17 / speed)
            local a
            if slip * rate <= 0 then a = rate * step - clamp(slip, -most, most) * 0.6 -- the bike's ahead of it: catch up
            else a = rate * step * clamp((0.45 - abs(slip)) / 0.2, 0, 1) end
            a *= high
            vx, vy = vx * math.cos(a) - vy * math.sin(a), vx * math.sin(a) + vy * math.cos(a)
            moved = true
        end
    end
    -- Softer acceleration while up, above jogging pace. Never slows the bike, only limits how fast it gains.
    if CALM_POWER and w.kind ~= "bicycle" and mph > 9 and not air then
        local most = w.speed + (1.0 + 3.4 * gas * gas) * step
        if speed > most and high > 0 then
            local k = 1 - math.min(1 - most / speed, 0.03) * high * fade
            vx, vy, speed, moved = vx * k, vy * k, speed * k, true
        end
    end
    if moved then native.call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", v, vx, vy, vz) end
    w.speed = speed

    if LOG_RIDES and w.time >= w.noteAt and #w.notes < 52 then
        w.noteAt = w.time + 0.3
        table.insert(w.notes, string.format("%.1f:%.0f/%.0f/%.0f/%.1f/%.1f/%.0f/%.0f/%.1f/%.0f/%.2f%s", w.time, pitch, w.aim, mph, gas, lean, w.rate, w.set, steer, w.turn, tilt, w.swerve and "S" or ""))
    end
end

---------------------------------------------------------------- the settings menu
-- Drawn by VISE's own UI kit, in the look of the game's Settings. Without the kit the mod runs on what's saved.
local kitFound, UI = pcall(require, "ui_kit")
if not kitFound or type(UI) ~= "table" or not UI.page then UI = nil end
local page, linger, crewRow, padKeys = nil, 0, nil, nil
local function callCrew()
    if not Crew then return end
    dial.crew = not dial.crew
    dial.duo = false
    Crew.left = nil
    if dial.crew then Crew.again() end
    if not UI then return end
    if not dial.crew then UI.notify("Your crew is heading home.")
    elseif not dial.on then UI.notify("Turn Twelve O'Clock on first, then call the crew."); dial.crew = false
    else UI.notify("Your crew is on the way. Ride off and they'll pull up right behind you.") end
end
if UI then
    local tabs = {}
    local function strengthNow()
        for i, set in ipairs(STRENGTH) do
            local same = true
            for k, v in pairs(set) do same = same and dial[k] == v end
            if same then return i end
        end
        return 4
    end
    local function refresh()
        for _, tab in ipairs(tabs) do
            for k, v in pairs(dial) do tab:set_value(k, v) end
            tab:set_value("strength", strengthNow())
        end
    end
    local function change(id) return function(v) dial[id] = v; apply(); refresh() end end
    local function slider(label, id, step, format, desc)
        return UI.slider(label, { id = id, min = RANGE[id][1], max = RANGE[id][2], step = step, value = dial[id],
            format = format, desc = desc .. "\n\n**Standard:** " .. string.format(format, STANDARD[id]) }, change(id))
    end
    local function toggle(label, id, desc) return UI.toggle(label, dial[id], change(id), { id = id, desc = desc }) end

    page = UI.page({
        title = "Twelve O'Clock",
        tabs = {
            { name = "Wheelie", rows = {
                toggle("Twelve O'Clock", "on", "Turns the whole mod on or off."),
                UI.choice("Strength", { "Light", "Standard", "Strong", "Custom" }, strengthNow(), function(_, i)
                    -- Custom is what it says once you've moved something yourself. It can't be picked.
                    if i == 4 then i = strengthNow() == 1 and 3 or 1 end
                    for k, v in pairs(STRENGTH[i]) do dial[k] = v end
                    apply(); refresh()
                end, { id = "strength", desc = "How much help you get, in one step. It sets the height, lift, steering and swerve together.\n\n**Standard** is how the mod was tuned." }),
                UI.header("Lift"),
                slider("Top Height", "height", 1, "%d\u{B0}", "How high the front goes with the stick all the way back. 90 is straight up."),
                slider("Lift Speed", "lift", 5, "%d", "How fast the front comes up, in percent."),
                UI.header("Coming Down"),
                toggle("Natural Drop", "natural", "Let go of the stick and the gas and it falls on its own weight. Off, it sinks slowly instead."),
                slider("Drop Weight", "weight", 10, "%d", "How hard it starts to fall from high up, in percent. Lower down it's always the game's own gravity. Needs Natural Drop."),
                slider("Sink Off the Gas", "hang", 10, "%d", "How fast the front sinks when you're off the gas with the stick still back, in percent. Lower is floatier."),
            } },
            { name = "Steering", rows = {
                UI.header("Turning"),
                slider("Turning", "turn", 5, "%d", "How sharply you can steer with the front up, in percent. 0 leaves it to the game."),
                slider("Swerve", "swerve", 5, "%d", "How sharp the swerve is when you hold the swerve button and steer, in percent. 0 turns it off."),
                UI.choice("Swerve Button", { "Horn", "Handbrake" }, dial.button, function(_, n) change("button")(n) end, { id = "button",
                    desc = "Hold it and steer to swerve.\n\n**Horn** leaves {RB} free for everything else.\n\n**Handbrake** is {RB}. Without steering, it drops the wheelie." }),
                slider("Lean", "lean", 1, "%d\u{B0}", "How far the bike leans into a turn while it's up."),
                UI.header("Speed"),
                toggle("Soft Power", "calm", "Eases the acceleration while the front is up, so it's easier to stay slow."),
                slider("Help Fades From (mph)", "fade", 5, "%d", "Above this speed the help fades out. 20 mph later it's all the game's own handling."),
            } },
            { name = "Bikes", rows = {
                UI.header("Use It On"),
                UI.info("Dirt bikes", "Always"),
                toggle("Other Motorcycles", "street", "Sport bikes, choppers, scooters and the rest."),
                toggle("Quads", "quads", "Holds and steers a wheelie you start yourself."),
                toggle("Bicycles", "bmx", "Holds and steers a wheelie you start yourself."),
            } },
        },
        hints = { { "extra", "Restore Defaults" } },
        on_key = function(_, what)
            if what ~= "extra" then return end
            for k, v in pairs(STANDARD) do dial[k] = v end
            apply(); refresh()
        end,
        on_close = function() pcall(vise.storage.set, "settings", table.clone(dial)) end,
    })
    if Crew then
        local function pick(label, id, list, desc)
            local names = {}
            for i, one in ipairs(list) do names[i] = one[1] end
            return UI.choice(label, names, dial[id], function(_, i) change(id)(i) end, { id = id, desc = desc })
        end
        -- Works while you ride, with the crew or without: they climb on behind you, or get a bike of their own.
        local function partnerRides(_, i)
            change("partnerSeat")(i)
            Crew.again()
            if not dial.on or not dial.partner then UI.notify(dial.on and "Turn Bring Your Partner on first." or "Turn Twelve O'Clock on first.") return end
            if not dial.crew then dial.duo = true end
            if i == 1 then UI.notify("Ride off and they'll pull up next to you on their own bike.") end
        end
        crewRow = UI.action("Call the Crew", function() callCrew(); page:close() end, { id = "crewCall",
                desc = "They pull up behind you as you ride off, stay with you and wheelie along. Press it again to send them home.\n\nNobody loads until you call them. On a controller, on a bike: hold **D-pad right**, then tap {LB}." })
        page:add_tab({ name = "Crew", rows = {
            crewRow,
            pick("Crew", "gang", Crew.GANGS, "Who rides with you, by the game's own gangs.\n\n**Street Riders** are everyday dirt bikers. **Mixed** is one from each."),
            pick("Bikes", "ride", Crew.BIKES, "What they ride. **Same as Mine** matches the bike you're on when they join."),
            toggle("Bring Your Partner", "partner", "If Jason or Lucia is with you or close by, they ride next to you on the same bike as yours. They don't count towards **Riders**.\n\nOnly when the story has them free. During missions, or when they're away or busy in the story, they stay put and only the crew comes."),
            UI.choice("Your Partner Rides", { "Their Own Bike", "On the Back" }, dial.partnerSeat, partnerRides, { id = "partnerSeat", desc = "Change it any time, with or without the crew.\n\n**Their Own Bike** matches yours, and you can switch between Jason and Lucia while you ride. The crew stays with you.\n\n**On the Back** has them sit behind you, if your bike has a seat for them." }),
            toggle("Partner From Anywhere", "partnerFar", "**Experimental**, so save first. Brings Jason or Lucia over from wherever they are on the map, and sends them back afterwards. Only for **Their Own Bike**."),
            toggle("Show Them on the Map", "crewMap", "A dot on the map for each rider."),
            slider("Riders", "riders", 1, "%d", "How many, not counting your partner. More riders cost more frames, so start low if the game is already struggling. At 0 it's just the two of you."),
            pick("Their Wheelies", "crewStyle", Crew.STYLES, "How often they wheelie on their own, and how many join in when you do."),
        } })
    end
    for _, tab in ipairs(page.tabs) do table.insert(tabs, tab.list) end
    if crewRow then crewRow = tabs[#tabs]:get("crewCall") end -- the kit keeps its own copy

    local function openPage()
        if page.is_open then page:close() return end
        -- The page covers the screen, so not at speed.
        if seat and native.call("ENTITY::GET_ENTITY_SPEED", "h->f32", seat) > 4.5 then
            UI.notify("Slow down to open the Twelve O'Clock settings.")
            return
        end
        page:open()
    end
    UI.open_with(openPage, { key = MENU_KEY })
    -- True on the tick LB goes down with the D-pad already held. All of it is asked every tick, to know what came first.
    padKeys = function()
        local tapped = UI.input.combo("twelve LB", nil, { "LB" })
        local menu = UI.input.combo("twelve menu", nil, { "LB", MENU_PAD })
        local crew = UI.input.combo("twelve crew", nil, { "LB", CREW_PAD })
        if not tapped or not (seat or page.is_open) then return end
        if menu then openPage()
        elseif crew and seat and not page.is_open then callCrew() end
    end
end

---------------------------------------------------------------- every frame
-- While the settings are open the bike and your gun do nothing. The kit switches off the controls on foot. These are the ones on a bike.
local LOCKED = {
    0xF4330038, 0xD7CAFCEF, 0x27AD4433, 0xEE2804D0,             -- VEH_ATTACK, VEH_AIM, VEH_PASSENGER_ATTACK, VEH_PASSENGER_AIM
    0x07CE1E61, 0x0283C582, 0xF84FA74F, 0xB2F377E8,             -- ATTACK, ATTACK2, AIM, MELEE_ATTACK
    0x889A626F, 0x0C97BAC7, 0xD0842EDF, 0xF78D7337, 0xAC4BD4F1, -- changing weapons
    0x65D24C98, 0x63A0D258, 0xFEFAB9B4,                         -- handbrake, horn, getting off
}
local DRIVING = { 0x5B9FD4E2, 0x6E1F639B, 0xF1E2852C, 0x8A81C00C } -- gas, brake, steering, leaning: only while it's open
local locked, closedFor = 0, 0
local function lockControls(dt)
    if page.is_open then
        locked, closedFor = 0.25, 0
        for _, id in ipairs(DRIVING) do pcall(native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, id, false) end
    elseif locked > 0 then
        -- Until the button that closed it is let go, and never longer than a second.
        closedFor += dt
        if closedFor > 1 then locked = 0 return end
        local still = input.is_down("SPACE") or input.is_down("F")
        for _, b in ipairs({ "A", "B", "X", "Y", "LB", "RB" }) do still = still or input.pad_connected() and input.pad_is_down(b) end
        if not still then locked -= dt end
    end
    if locked <= 0 then return end
    for _, id in ipairs(LOCKED) do pcall(native.call, "PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, id, false) end
end

vise.on_tick(function(dt)
    if fault or not native.available() then return end
    nextLook -= num(dt) and dt or 0.016
    if nextLook <= 0 then
        nextLook = 0.25
        local before = bike
        local ok, err = pcall(lookUp)
        if not ok then
            fault, bike, up = true, nil, nil
            vise.log("Twelve O'Clock | off after an error: " .. tostring(err))
            return
        end
        if up and bike ~= before then finish("off the bike") end
    end
    if Crew and (dial.crew or dial.duo or Crew.busy()) then
        Crew.say = UI and UI.notify
        if Crew.left then Crew.left, dial.crew, dial.duo = nil, false, false end -- you walked off: they're gone until you call again
        local ok, err = pcall(Crew.tick, num(dt) and dt or 0.016, dial, seat, up and up.pitch - up.base or 0, up ~= nil and up.swerve)
        if Crew.done then Crew.done, dial.duo = nil, false end
        if not ok then
            vise.log("Twelve O'Clock | crew off after an error: " .. tostring(err))
            pcall(Crew.clear, true)
            Crew = nil
        end
    end
    if crewRow then crewRow.label = dial.crew and "Send the Crew Home" or "Call the Crew" end
    if UI then
        -- The kit only runs on a bike, when its key goes down, and until its buttons are let go again.
        if page.is_open or input.is_down(MENU_KEY) then linger = 1 end
        if seat or linger > 0 then
            linger -= num(dt) and dt or 0.016
            local ok, err = pcall(function() padKeys(); UI.tick(dt) end)
            if not ok then
                UI = nil
                vise.log("Twelve O'Clock | settings menu off after an error: " .. tostring(err))
            end
        end
        lockControls(num(dt) and dt or 0.016)
        if page.is_open then
            if up then finish("settings") end
            return
        end
    end
    if not bike or not dial.on then return end -- on foot or in a car: nothing else runs
    local ok, err = pcall(ride)
    if not ok then
        fault, up = true, nil
        vise.log("Twelve O'Clock | off after an error: " .. tostring(err))
    end
end)
if Crew and vise.on_unload then pcall(vise.on_unload, function() pcall(Crew.clear, true) end) end
vise.log("Twelve O'Clock 1.1.0 | ready" .. (UI and "" or " | no settings menu, VISE's ui_kit wasn't found"))
