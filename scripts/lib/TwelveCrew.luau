-- Twelve O'Clock: the crew. Riders who roll up behind you, follow, and wheelie along.
-- Copyright (c) 2026 ywsav. All rights reserved. https://github.com/ywsav/twelve-oclock
-- One rider is made at a time, behind you, on ground you just rode over. Everything is handed back when the crew is off.
local native = vise.native
local clamp, sqrt, abs, rad, deg = math.clamp, math.sqrt, math.abs, math.rad, math.deg
local NONE = string.rep("\0", 16)
local function num(x) return type(x) == "number" and x == x and abs(x) < 1e7 end
local function rnd(a, b) return a + (b - a) * math.random() end
local function log(s) vise.log("Twelve O'Clock | crew: " .. s) end

---------------------------------------------------------------- who and what
local M = {}
-- Named after the game's own gangs. Models are tried in turn; one that isn't in the build is skipped.
M.GANGS = {
    { "Street Riders", { "a_m_y_aa_motocrosscity_casual_mixed_mid_00", "a_m_x_aa_motocrossrace_sport_mixed_mid_00", "a_f_y_aa_motocrosscity_casual_mixed_mid_00", "a_m_y_aa_streetwear_casual_mixed_mid_00" } },
    { "San4San", { "g_m_m_san4san_00", "g_m_m_san4san_grd_00", "g_f_m_san4san_00" } },
    { "PTT Youngin$", { "0x304BA43AF11FFCD4", "0xCD6D751BA0862BF7", "0x7BF0A84891A9A1CD" } }, -- vise-validate: model-hash
    { "M7", { "g_m_m_m7mara_00", "g_m_m_m7mara_01", "g_f_m_m7mara_00" } },
    { "Guardia Brothers", { "g_m_m_guardia_00", "g_m_m_guardia_grd_00", "g_f_m_guardia_00" } },
    { "La Polilla Negra", { "g_m_m_polillanegra_00", "g_m_m_polillanegra_01", "g_f_m_polillanegra_00" } },
    { "Final Chapter", { "g_m_m_finalchapter_00", "g_m_m_finalchapter_grd_00", "g_f_m_finalchapter_00" } },
    { "Kingfishers", { "g_m_m_kingfishers_00", "g_m_m_kingfishers_grd_00", "g_f_m_kingfishers_00" } },
    { "Kolt & Associates", { "g_m_m_koltandassoc_00", "g_m_m_koltandassoc_grd_00", "g_f_m_koltandassoc_00" } },
}
local EVERYONE = {}
for i = 1, #M.GANGS do table.insert(EVERYONE, M.GANGS[i][2][1]) end
table.insert(M.GANGS, { "Mixed", EVERYONE })
M.BIKES = {
    { "Dirt Bikes", { "sanchez", "manchez", "enduro" } },
    { "Dirt Bikes & Quads", { "sanchez", "blazer4", "manchez" } },
    { "Quads", { "blazer4", "verus" } },
    { "Sport Bikes", { "carbonrs", "double", "fcr" } },
    { "Choppers", { "zombieb", "nightblade2", "sovereign107" } },
    { "Street Mix", { "sanchez", "carbonrs", "blazer4", "zombieb" } },
    { "Same as Mine", {} },
}
M.STYLES = { { "Chill", 26, 0.55 }, { "Normal", 13, 0.85 }, { "Nonstop", 5, 1 } } -- seconds between their own wheelies, chance to join yours

---------------------------------------------------------------- the game
local faults, off = {}, false
local function call(name, sig, ...)
    if (faults[name] or 0) >= 4 then return nil end
    local ok, a, b, c = pcall(native.call, name, sig, ...)
    if ok then return a, b, c end
    faults[name] = (faults[name] or 0) + 1
    if faults[name] == 1 then log(name .. " failed: " .. tostring(a)) end
    return nil
end
local function valid(h) return type(h) == "string" and h ~= NONE and native.handle_valid(h) and call("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true end
local function pos(h)
    local x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
    if num(x) and num(y) and num(z) then return x, y, z end
    return nil
end
local function speedOf(h) local s = call("ENTITY::GET_ENTITY_SPEED", "h->f32", h); return num(s) and s or 0 end
local function headingOf(h) local a = call("ENTITY::GET_ENTITY_HEADING", "h->f32", h); return num(a) and a or 0 end
local function modelOf(h) local m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h); return type(m) == "string" and string.lower(m) or nil end
local function sitting(ped, v) return call("PED::IS_PED_SITTING_IN_VEHICLE", "h,h->b", ped, v) == true end
local function held(h) local b = buffer.create(16); buffer.writestring(b, 0, h); return b end
local function letGo(h) if valid(h) then call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", held(h)) end end
local function near(x, y, z, r, kind) -- 2 vehicles, 1 people
    local out = {}
    local set = call("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
    if type(set) ~= "number" or set == 0 or set == -1 then return out end
    if call("ITEMSETS::IS_ITEMSET_VALID", "i32->b", set) == true then
        if (call("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, r, set, kind) or -1) > 0 then
            for i = 0, math.min(call("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set) or 0, 32) - 1 do
                local item = call("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set)
                if item and item ~= 0 and item ~= -1 then
                    local h = call(kind == 2 and "MISC::_GET_VEHICLE_FROM_INDEXED_ITEM" or "MISC::_GET_PED_FROM_INDEXED_ITEM", "i32->h", item)
                    if valid(h) then table.insert(out, h) end
                end
            end
        end
    end
    call("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
    return out
end

---------------------------------------------------------------- state
local riders, job, trail = {}, nil, {}
local pause, misses, away, look, made = 0, 0, 0, 0, 0
local me, myBike, mx, my, mz, myDir, mySpeed = nil, nil, 0, 0, 0, 0, 0
local kindNow = ""
local frame, frames, plain = 0, 0, nil -- average frame time, to log what the crew costs

local function remove(h, vehicle)
    if not valid(h) then return end
    if vehicle and me and sitting(me, h) then letGo(h) return end -- never from under the player
    call(vehicle and "VEHICLE::DELETE_VEHICLE" or "PED::DELETE_PED", "buf->", held(h))
    if valid(h) then call("ENTITY::DELETE_ENTITY", "buf->", held(h)) end
end
-- Out of sight they go. In sight they ride off as ordinary traffic.
local function dismiss(r, now)
    local seen = not now and valid(r.bike) and call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", r.bike) ~= false
    if now or not seen then
        remove(r.ped, false); remove(r.bike, true)
        return
    end
    if valid(r.ped) then
        call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", r.ped, false)
        if sitting(r.ped, r.bike) then call("TASK::TASK_VEHICLE_DRIVE_WANDER", "h,h,f32,u32,b->", r.ped, r.bike, 14, 786603, false) end
    end
    letGo(r.ped); letGo(r.bike)
end
local function forget(model) if model then call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", model) end end
local function dropJob()
    if not job then return end
    remove(job.ped, false); remove(job.bike, true)
    forget(job.loading)
    job = nil
end
function M.clear(now)
    dropJob()
    for _, r in ipairs(riders) do dismiss(r, now) end
    table.clear(riders)
end
function M.count() return #riders end
function M.busy() return #riders > 0 or job ~= nil end

---------------------------------------------------------------- making a rider
-- The spot: ground you rode over, this far behind you along your own track.
local function behind(far)
    local d, x, y = 0, mx, my
    for i = #trail, 1, -1 do
        local c = trail[i]
        d += sqrt((c.x - x) ^ 2 + (c.y - y) ^ 2)
        x, y = c.x, c.y
        if d >= far then return c end
    end
    return nil
end
local function missed(why)
    misses += 1
    log("no rider this time (" .. why .. ")")
    dropJob()
    pause = 6
    if misses >= 4 then off = true; log("off until the game restarts: riders can't be made here") end
end
local missing = {} -- models this build doesn't have
local function key(name) return string.sub(name, 1, 2) == "0x" and name or vise.mm3_64(name) end
local function startJob(dial)
    local people, bikes = M.GANGS[dial.gang][2], M.BIKES[dial.ride][2]
    local function nextOf(list, n)
        for i = 0, #list - 1 do
            local m = key(list[(n + i) % #list + 1])
            if not missing[m] then return m end
        end
        return nil
    end
    local bikeModel, pedModel = nil, nextOf(people, made)
    if #bikes == 0 then bikeModel = myBike and modelOf(myBike) else bikeModel = nextOf(bikes, made) end
    made += 1
    if not bikeModel or not pedModel then missed("no models") return end
    job = { step = "load", t = 0, bikeModel = bikeModel, pedModel = pedModel, want = "bike", tries = 0 }
end
local function find(j, model, kind, reach)
    local best, bd = nil, reach
    for _, h in ipairs(near(j.x, j.y, j.z, 18, kind)) do
        if not j.before[h] and h ~= me and h ~= myBike and modelOf(h) == string.lower(model) then
            local x, y, z = pos(h)
            local d = x and sqrt((x - j.x) ^ 2 + (y - j.y) ^ 2 + (z - j.z) ^ 2) or 99
            if d < bd then best, bd = h, d end
        end
    end
    return best
end
local function workJob(dt)
    local j = job
    j.t += dt
    local isBike = j.want == "bike"
    local model = isBike and j.bikeModel or j.pedModel
    if j.want ~= "seat" and j.step == "load" then
        if not j.loading then
            if call("STREAMING::IS_MODEL_VALID", "u64->b", model) ~= true then
                missing[model] = true
                log("not in this build: " .. model)
                dropJob()
                pause = 0.5
                return
            end
            call("STREAMING::REQUEST_MODEL", "u64->", model)
            j.loading = model
        end
        if call("STREAMING::HAS_MODEL_LOADED", "u64->b", model) ~= true then
            if j.t > 12 then missed("model didn't load") end
            return
        end
        if isBike then
            local c = behind(30 + j.tries * 12)
            if not c then if j.t > 30 then dropJob() end return end
            if sqrt((c.x - mx) ^ 2 + (c.y - my) ^ 2) < 16 then return end -- you turned round: wait for room
            j.x, j.y, j.z, j.h = c.x, c.y, c.z + 0.3, c.h
            j.before = {}
            local free = true
            for _, h in ipairs(near(j.x, j.y, j.z, 18, 2)) do
                j.before[h] = true
                local x, y = pos(h)
                if x and sqrt((x - j.x) ^ 2 + (y - j.y) ^ 2) < 5 then free = false end
            end
            if not free then j.tries = (j.tries + 1) % 4 return end
        else
            local x, y, z = pos(j.bike)
            if not x then missed("bike lost") return end
            j.x, j.y, j.z = x + math.cos(j.h) * 1.6, y + math.sin(j.h) * 1.6, z + 0.4
            j.before = {}
            for _, h in ipairs(near(j.x, j.y, j.z, 18, 1)) do j.before[h] = true end
        end
        local took = call(isBike and "VISE::_CREATE_VEHICLE" or "VISE::_CREATE_PED", "u64,v3,f32->i32", model, j.x, j.y, j.z, j.h)
        if took == 1 then j.step, j.t = "find", 0
        elseif took ~= 0 or j.t > 14 then missed("the game refused") end
    elseif j.want ~= "seat" and j.step == "find" then
        local h = find(j, model, isBike and 2 or 1, isBike and 9 or 6)
        if not h then if j.t > 5 then missed("made but not found") end return end
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
        forget(j.loading)
        j.loading, j.step, j.t = nil, "load", 0
        if isBike then
            j.bike, j.want = h, "ped"
            call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", h, false, 0, false)
        else
            j.ped, j.want = h, "seat"
            call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", h, true)
            -- The crew are on your side, whatever gang they're from.
            local side = me and call("PED::GET_PED_RELATIONSHIP_GROUP_HASH", "h->u32", me)
            if type(side) == "number" then call("PED::SET_PED_RELATIONSHIP_GROUP_HASH", "h,u32->", h, side) end
        end
    else -- on the bike
        if not valid(j.ped) or not valid(j.bike) then missed("lost while mounting") return end
        call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", j.ped, true) -- people can arrive hidden in this build
        if not sitting(j.ped, j.bike) then
            if j.t > 7 then missed("couldn't mount") return end
            j.again = (j.again or 0) - dt
            if j.again <= 0 then j.again = 1.2; call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", j.ped, j.bike, -1) end
            return
        end
        call("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", j.ped, 255, false)
        call("VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", j.bike, true, true, false)
        if mySpeed > 3 then call("VEHICLE::SET_VEHICLE_FORWARD_SPEED", "h,f32,b->", j.bike, math.min(mySpeed, 22), false) end
        table.insert(riders, { ped = j.ped, bike = j.bike, sent = -1, sentAt = 99, mode = "follow", lag = 0, still = 0, offBike = 0, cool = rnd(2, 5),
            solo = rnd(5, 14), moved = 0, bound = nil, dir = j.h, turn = 0 })
        misses, job, pause = 0, nil, 2.5
        log(string.format("rider %d is in", #riders))
    end
end

---------------------------------------------------------------- riding
local STYLE = 0xC023C -- goes round cars, people and things, doesn't wait at lights
local function send(r, speed)
    r.sent, r.sentAt = speed, 0
    call("PED::SET_PED_KEEP_TASK", "h,b->", r.ped, true)
    if r.mode == "follow" then -- mission 7: follow
        call("TASK::TASK_VEHICLE_MISSION_PED_TARGET", "h,h,h,i32,f32,u32,f32,f32,b->", r.ped, r.bike, me, 7, speed, STYLE, r.gap, 12.0, true)
    else -- straight along your track
        call("TASK::TASK_VEHICLE_DRIVE_TO_COORD", "h,h,v3,f32,i32,u64,i32,f32,f32->", r.ped, r.bike, r.tx or mx, r.ty or my, r.tz or mz, speed, 1, 0, STYLE, 3.0, -1.0)
    end
end
local function startWheelie(r, long, with)
    r.w = { t = 0, long = long, with = with, aim = nil, base = nil, tall = rnd(48, 76), pitch = nil, rate = 0, trim = 0, tilt = nil, roll = 0, turn = 0, fall = 0, air = 0, wave = rnd(0, 6) }
end
-- Five times a second for each rider. Returns false when the rider is gone.
local function mind(r, i, dt, dial, rise, swerve)
    if not valid(r.bike) or not valid(r.ped) or call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", r.ped, true) ~= false then return false end
    if not sitting(r.ped, r.bike) then
        r.w = nil
        r.offBike += dt
        return r.offBike < 5
    end
    r.offBike = 0
    local x, y, z = pos(r.bike)
    if not x then return false end
    local v, dir = speedOf(r.bike), headingOf(r.bike)
    local turned = (dir - r.dir + math.pi) % (2 * math.pi) - math.pi
    r.turn, r.dir, r.speed = abs(turned) / dt, dir, v
    local gap = sqrt((x - mx) ^ 2 + (y - my) ^ 2 + (z - mz) ^ 2)
    r.gap = 8 + 5 * (i - 1)
    r.sentAt += dt; r.cool -= dt; r.moved -= dt
    if r.bound ~= myBike and myBike then -- riding close must not knock you off
        r.bound = myBike
        call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", r.bike, myBike, false)
    end

    -- Where to point: a little further along your own track, each rider on their own side of it.
    local best, bi = math.huge, nil
    for n, c in ipairs(trail) do
        local d = (c.x - x) ^ 2 + (c.y - y) ^ 2
        if d < best then best, bi = d, n end
    end
    local c = bi and trail[bi + 3]
    local tx, ty, tz, th = mx, my, mz, myDir
    if c and gap > 14 then tx, ty, tz, th = c.x, c.y, c.z, c.h end
    local side = (i % 2 == 0 and 1 or -1) * (1.3 + 0.5 * math.floor(i / 2))
    r.tx, r.ty, r.tz = tx + math.cos(th) * side, ty + math.sin(th) * side, tz

    -- Too far or stuck: back onto your track, out of sight.
    if mySpeed > 4 and v < 1.5 then r.still += dt else r.still = 0 end
    if (gap > 130 or r.still > 7) and r.moved <= 0 then
        local spot = behind(38 + 6 * i)
        if spot and call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", r.bike) == false and sqrt((spot.x - mx) ^ 2 + (spot.y - my) ^ 2) > 22 then
            r.w, r.still, r.moved, r.sent = nil, 0, 10, -1
            call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", r.bike, spot.x, spot.y, spot.z + 0.5, false, false, false, 0)
            call("ENTITY::SET_ENTITY_HEADING", "h,f32->", r.bike, spot.h)
            call("VEHICLE::SET_VEHICLE_FORWARD_SPEED", "h,f32,b->", r.bike, clamp(mySpeed, 4, 25), false)
            return true
        elseif gap > 320 then return false end
    end

    if mySpeed < 1.2 and gap < r.gap + 9 or not myBike and gap < 22 then -- you stopped: they pull up
        r.w = nil
        if r.sent ~= 0 or r.sentAt > 1.5 then
            r.sent, r.sentAt = 0, 0
            if v > 0.5 then call("VEHICLE::BRING_VEHICLE_TO_HALT", "h,f32,i32,b,b->", r.bike, 5.0, 2, false, false) end
        end
        return true
    end
    local speed = clamp(mySpeed + (gap - r.gap) * 0.55, 5, 48)
    -- If following doesn't bring them closer, drive them along your track instead.
    if r.mode == "follow" and gap > r.gap + 25 and mySpeed > 4 and v < mySpeed - 1 then
        r.lag += dt
        if r.lag > 7 then r.mode, r.sent = "track", -1; log("rider " .. i .. " now drives your track") end
    else r.lag = math.max(0, r.lag - dt) end
    if r.sent < 0 or abs(speed - r.sent) > 3 and r.sentAt > 1 or r.sentAt > (r.mode == "follow" and 6 or 0.9) then send(r, speed) end
    if gap < r.gap - 3 and v > mySpeed + 1 and not r.w then
        call("VEHICLE::SET_VEHICLE_FORWARD_SPEED", "h,f32,b->", r.bike, math.max(mySpeed, v * 0.9), false)
    end

    -- Wheelies: with you, or when they feel like it.
    local style = M.STYLES[dial.crewStyle]
    local able = v > 4 and v < 27 and r.turn < 0.45 and gap < 90
    if r.w then
        if r.w.with and rise < 12 and not r.w.over then r.w.over = r.w.t + rnd(0.2, 1.8) end
        if swerve and not r.swerved and not r.w.flick and math.random() < 0.5 then r.w.flick, r.w.flickAt = math.random() < 0.5 and 1 or -1, r.w.t + rnd(0.1, 0.5) end
    elseif able then
        if rise > 18 then
            if r.join == nil then r.join = math.random() < style[3] and rnd(0.1, 1.7) or false end
            if r.join then
                r.join -= dt
                if r.join <= 0 and r.cool <= 0 then startWheelie(r, 30, true) end
            end
        else
            r.solo -= dt
            if r.solo <= 0 and r.cool <= 0 then startWheelie(r, rnd(2, 6.5), false); r.solo = style[2] * rnd(0.6, 1.5) end
        end
    end
    if rise <= 18 then r.join = nil end
    r.swerved = swerve
    return true
end

-- Every frame, only for a rider whose front is up. The same control as yours, with the rider's own aim.
local function hold(r, step)
    local w = r.w
    local v = r.bike
    local x, y, z = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", v)
    if not (num(x) and num(y) and num(z)) then r.w = nil return end
    local flat = sqrt(x * x + y * y)
    local function done(wait) r.w = nil; r.cool = wait; r.solo = math.max(r.solo, wait) end
    w.t += step
    if not w.pitch then
        if flat < 0.7 then return done(2) end
        w.pitch = deg(math.atan2(z, flat)); w.base, w.aim, w.hx, w.hy = clamp(w.pitch, -12, 25), w.pitch, x / flat, y / flat
        return
    end
    local spin = 0
    if flat > 0.12 and x * w.hx + y * w.hy > 0 then
        local nx, ny = x / flat, y / flat
        spin = deg(math.asin(clamp(w.hx * ny - w.hy * nx, -1, 1))) / step
        w.hx, w.hy = nx, ny
    end
    local pitch = deg(math.atan2(z, x * w.hx + y * w.hy))
    local raw = (pitch - w.pitch) / step
    w.pitch = pitch
    local ease = 1 - math.exp(-step / 0.04)
    w.rate += (raw - w.rate) * ease
    w.turn += (spin - w.turn) * ease
    if abs(raw) > 420 or abs(spin) > 420 or pitch > 100 then return done(6) end
    if call("ENTITY::IS_ENTITY_IN_AIR", "h->b", v) == true then
        w.air += step
        if w.air > 0.3 then return done(3) end
        return
    end
    w.air = 0
    local _, _, az = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, 0, 0, 0)
    local _, _, bz = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, 10, 0, 0)
    if not (num(az) and num(bz)) then return done(6) end
    local tilt = clamp((bz - az) / 10, -1, 1)
    if pitch < 60 and abs(tilt) > 0.7 then return done(8) end

    if w.t > w.long or w.over and w.t > w.over or (r.speed or 9) < 2.5 then w.down = true end
    local go
    if w.down then
        -- Falls on the game's own gravity from the balance point down.
        if pitch < 45 then return done(rnd(1.5, 4)) end
        w.fall = math.min(w.fall + 240 * math.max(0.35, math.cos(rad(pitch))) * step, 140)
        go = -w.fall
    else
        if w.t > 1.2 and pitch - w.base < 6 then return done(rnd(2, 5)) end
        -- Never held dead still: a slow drift and the odd dab of throttle.
        local want = clamp(w.tall + 5 * math.sin(w.t * 0.9 + w.wave) + 2.5 * math.sin(w.t * 2.7 + w.wave * 2), w.base, 80)
        w.aim = clamp(w.aim + clamp(want - w.aim, -35 * step, 70 * step), pitch - 16, pitch + 22)
        go = clamp((w.aim - pitch) * 3.6, -80, 70)
        if pitch + math.max(0, w.rate) * 0.12 > 85 then go = math.min(go, -35) end
    end
    w.trim = clamp(w.trim + (go - w.rate) * 5 * step, -110, 110)
    local ready = clamp(w.t / 0.1, 0, 1)
    local front = w.rate + (clamp(go * 1.5 + w.trim, -200, 190) - w.rate) * ready
    -- Steer towards the track. The game's driver can't with the front up.
    local up = clamp((pitch - w.base - 9) / 12, 0, 1)
    local ask = w.turn
    if r.tx then
        local dx, dy = r.tx - (r.px or r.tx), r.ty - (r.py or r.ty)
        if dx * dx + dy * dy > 9 then
            local err = deg(math.atan2(w.hx * dy - w.hy * dx, w.hx * dx + w.hy * dy))
            if abs(err) > 65 then w.down = true end
            ask = clamp(err * 1.7, -50, 50)
        else ask = 0 end
    end
    if w.flick and w.t > w.flickAt then
        local f = w.t - w.flickAt
        if f < 0.35 then ask = 80 * w.flick elseif f < 0.75 then ask = -80 * w.flick else w.flick = nil end
    end
    if w.tilt then w.roll += ((w.tilt - tilt) / step - w.roll) * ease end
    w.tilt = tilt
    local yaw = w.turn + (ask * 1.3 - w.turn) * up
    local roll = w.roll + (clamp(4 * (tilt - math.sin(rad(8)) * clamp(ask / 50, -1, 1)), -1.2, 1.2) - w.roll) * up
    local f = rad(clamp(front, -200, 190))
    yaw, roll = rad(clamp(yaw, -140, 140)), clamp(roll, -1.5, 1.5)
    call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", v, w.hy * f + w.hx * roll, -w.hx * f + w.hy * roll, yaw)
end

---------------------------------------------------------------- every frame
-- seat: the bike you're on, or nil. rise: how high your front is. swerve: you're swerving.
local last
function M.tick(dt, dial, seat, rise, swerve)
    if off then return end
    local now = call("MISC::GET_GAME_TIMER", "->i32")
    if not num(now) then return end
    local step = last and (now - last) * 0.001 or 0
    last = now
    if step <= 0 or step > 0.3 then return end
    for _, r in ipairs(riders) do
        if r.w then
            if step > 0.12 then r.w = nil else hold(r, step) end
        end
    end
    frame += step; frames += 1
    look += step
    if look < 0.2 then return end
    local slice = look
    look = 0

    me = call("PLAYER::PLAYER_PED_ID", "->h")
    if not valid(me) then me = nil; dropJob() return end
    myBike = seat
    local x, y, z = pos(seat or me)
    if not x then return end
    if #trail > 0 and sqrt((x - trail[#trail].x) ^ 2 + (y - trail[#trail].y) ^ 2) > 60 then table.clear(trail) end -- you were moved
    mx, my, mz, myDir, mySpeed = x, y, z, headingOf(seat or me), speedOf(seat or me)
    if seat and mySpeed > 1.5 and call("ENTITY::IS_ENTITY_IN_AIR", "h->b", seat) ~= true then
        local c = trail[#trail]
        if not c or sqrt((x - c.x) ^ 2 + (y - c.y) ^ 2) > 4 then
            table.insert(trail, { x = x, y = y, z = z, h = myDir })
            if #trail > 60 then table.remove(trail, 1) end
        end
    end
    away = seat and 0 or away + slice
    local on = dial.on and dial.crew
    if not on or away > 75 or call("VISE::_IS_MISSION_ACTIVE", "->b") == true or call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") == true then
        if M.busy() then M.clear(false) end
        table.clear(trail)
        return
    end

    local kind = dial.gang .. "/" .. dial.ride
    if kind ~= kindNow then -- a new crew: the old one peels off
        kindNow = kind
        if M.busy() then M.clear(false); pause = 1.5 end
        made = 0
    end
    for i = #riders, 1, -1 do
        local r = riders[i]
        r.px, r.py = pos(r.bike)
        if i > dial.riders or not mind(r, i, slice, dial, rise, swerve) then
            table.remove(riders, i)
            dismiss(r, false)
            pause = math.max(pause, 6)
        end
    end
    pause -= slice
    if job then workJob(slice)
    elseif seat and #riders < dial.riders and pause <= 0 and behind(30) then
        if not plain and frames > 60 then plain = frame / frames end
        frame, frames = 0, 0
        startJob(dial)
    elseif plain and #riders == dial.riders and frames > 300 then
        log(string.format("%d riders: %.1f ms a frame, %.1f before they came", #riders, frame / frames * 1000, plain * 1000))
        plain = nil
    end
end

return M
