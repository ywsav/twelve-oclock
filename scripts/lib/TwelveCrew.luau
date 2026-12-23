-- Twelve O'Clock: the crew. Riders who roll up behind you, follow, and wheelie along.
-- Copyright (c) 2026 ywsav. All rights reserved. https://github.com/ywsav/twelve-oclock
-- One rider is made at a time, behind you, on ground you just rode over. Everything is handed back when the crew is off.
local native = vise.native
local clamp, sqrt, abs, rad, deg = math.clamp, math.sqrt, math.abs, math.rad, math.deg
local NONE = string.rep("\0", 16)
local function num(x) return type(x) == "number" and x == x and abs(x) < 1e7 end
local function rnd(a, b) return a + (b - a) * math.random() end
local function log(s) vise.log("Twelve O'Clock | crew: " .. s) end
local DETAILS = false -- true = writes how the crew ride to vise.log. For testing
local clock, nextId, noteAt = 0, 0, 0
local function note(s, ...) if DETAILS then log(string.format("%.0fs " .. s, clock, ...)) end end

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
local function near(x, y, z, r, kind, most) -- 2 vehicles, 1 people
    local out = {}
    local set = call("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
    if type(set) ~= "number" or set == 0 or set == -1 then return out end
    if call("ITEMSETS::IS_ITEMSET_VALID", "i32->b", set) == true then
        if (call("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, r, set, kind) or -1) > 0 then
            for i = 0, math.min(call("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set) or 0, most or 32) - 1 do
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
local here = false -- said that they're all here
local fetch = nil -- your partner is being brought over
local back, seatNow = nil, 1 -- your partner is getting on behind you; which way they ride
local lastMe, lastBike, lastRise, switchFor, settle = nil, nil, 0, 0, 0 -- who you were, for when you switch
local ours = {} -- bikes made for your partner
local crewOn = false -- the crew's called, not just your partner
local takeOver
local lead, leadOff = nil, false -- your partner's place in the crew: who's in it, and not again this time
local function say(s) if M.say then pcall(M.say, s) end end
local function unmark(r)
    if not r.dot then return end
    local b = buffer.create(4)
    buffer.writei32(b, 0, r.dot)
    call("MAP::REMOVE_BLIP", "buf->", b)
    r.dot = nil
end
local function mark(r, on)
    if not on then return unmark(r) end
    if not r.px then return end
    if r.dot then call("MAP::SET_BLIP_COORDS", "i32,v3->b", r.dot, r.px, r.py, r.pz) return end
    if r.dotTried then return end
    r.dotTried = true
    local id = call("MAP::BLIP_ADD_FOR_COORDS", "u32,v3->i32", vise.joaat("blip_style_friendly"), r.px, r.py, r.pz)
    if type(id) == "number" and id ~= 0 then r.dot = id end
end
local riders, job, trail = {}, nil, {}
M.riders = riders
local pause, misses, away, look, made = 0, 0, 0, 0, 0
local me, myBike, mx, my, mz, myDir, mySpeed = nil, nil, 0, 0, 0, 0, 0
local leadCheck = 1
local mate, mateBike = nil, nil -- the other lead, and what they're on, while they're with you
local myBend = 0 -- how hard you're turning, radians a metre
local kindNow = ""
local frame, frames, plain = 0, 0, nil -- average frame time, to log what the crew costs

local function remove(h, vehicle)
    if not valid(h) then return end
    if vehicle and me and sitting(me, h) then letGo(h) return end -- never from under the player
    if not vehicle and (h == me or h == call("PLAYER::PLAYER_PED_ID", "->h") or h == call("PLAYER::_GET_PARTNER_PED", "->h")) then return end -- never Jason or Lucia
    call(vehicle and "VEHICLE::DELETE_VEHICLE" or "PED::DELETE_PED", "buf->", held(h))
    if valid(h) then call("ENTITY::DELETE_ENTITY", "buf->", held(h)) end
end
-- The real Jason or Lucia: back to the game as they were, off the bike, which goes once nobody's on it.
local function release(ped, bike, home)
    if valid(ped) and ped ~= call("PLAYER::PLAYER_PED_ID", "->h") then
        call("PED::SET_PED_KEEP_TASK", "h,b->", ped, false)
        call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, false)
        call("PED::SET_PED_CAN_BE_KNOCKED_OFF_VEHICLE", "h,i32->", ped, 0)
        call("TASK::CLEAR_PED_TASKS", "h,b->", ped, true)
        if home and call("VISE::_IS_MISSION_ACTIVE", "->b") ~= true then -- brought from elsewhere: back to their own day
            if call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", ped) == false then call("PERSCHAR::_SET_PERSCHAR_POSITION", "h,v3->", home.pc, home.x, home.y, home.z) end
            call("PERSCHAR::_RETASK_PERSISTENT_CHARACTER", "h->", home.pc)
            note("partner: back to their own day")
        end
    end
    if valid(bike) then
        call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", bike, false)
        if ours[bike] then letGo(bike); ours[bike] = nil end -- a bike that was yours stays as it is
    end
end
-- Out of sight they go. In sight they ride off as ordinary traffic.
local function dismiss(r, now)
    unmark(r)
    if r.real then return release(r.ped, r.bike, r.home) end
    local seen = not now and valid(r.bike) and call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", r.bike) ~= false
    if now or not seen then
        remove(r.ped, false); remove(r.bike, true)
        return
    end
    if valid(r.ped) then
        call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", r.ped, false)
        if sitting(r.ped, r.bike) then call("TASK::TASK_VEHICLE_DRIVE_WANDER", "h,h,f32,u32,b->", r.ped, r.bike, 14, 786603, false) end
    end
    if r.brake and valid(r.bike) then call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", r.bike, false) end
    letGo(r.ped); letGo(r.bike)
end
local function forget(model) if model then call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", model) end end
local function dropJob()
    if not job then return end
    if job.real then
        if job.ped then release(job.ped, nil, job.home) end
        remove(job.bike, true)
    else remove(job.ped, false); remove(job.bike, true) end
    forget(job.loading)
    job = nil
end
function M.clear(now)
    dropJob()
    for _, r in ipairs(riders) do dismiss(r, now) end
    table.clear(riders)
    here = false
    lead, leadOff, fetch, back = nil, false, nil, nil
    for h in ours do letGo(h) end
    table.clear(ours)
    lastMe, lastBike = nil, nil
end
function M.again() leadOff, here, M.done = false, false, nil end -- you asked: try your partner again
function M.count() return #riders end
function M.busy() return #riders > 0 or job ~= nil end

---------------------------------------------------------------- how much room there is beside you
local WIDEST = 5
local hitBuf, endBuf, nrmBuf, entBuf = buffer.create(32), buffer.create(32), buffer.create(32), buffer.create(32)
-- Metres from the first point to a wall, a rail or something standing there, or nil if it's clear.
local function ray(x1, y1, z1, x2, y2, z2, flags, skip)
    local id = call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", x1, y1, z1, x2, y2, z2, flags, skip or myBike or me or NONE, 7)
    if type(id) ~= "number" or id <= 0 then return nil end
    buffer.fill(hitBuf, 0, 0); buffer.fill(endBuf, 0, 0); buffer.fill(entBuf, 0, 0)
    local state = call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hitBuf, endBuf, nrmBuf, entBuf, false)
    if state ~= 2 or buffer.readu8(hitBuf, 0) == 0 then return nil end
    if skip then -- another rider or you: not in the way
        local what = buffer.readstring(entBuf, 0, 16)
        if what == myBike or what == mateBike then return nil end
        for _, o in ipairs(M.riders) do if o.bike == what then return nil end end
    end
    local lx, ly = x2 - x1, y2 - y1
    local far = sqrt(lx * lx + ly * ly)
    for _, gap in ipairs({ 8, 4 }) do -- how the game spaces the three numbers
        local dx, dy = buffer.readf32(endBuf, 0) - x1, buffer.readf32(endBuf, gap) - y1
        if dx == dx and dy == dy then
            local along = (dx * lx + dy * ly) / math.max(far, 0.01)
            if along >= -0.05 and along <= far + 0.05 and abs(dx * ly - dy * lx) / math.max(far, 0.01) < 0.2 then return math.max(along, 0) end
        end
    end
    return 0.8 -- something's there, but not how far
end
-- Room on one side of the spot you're on: to the nearest rail or wall, or to where the ground drops away.
local function room(x, y, z, h, way)
    local rx, ry = math.cos(h) * way, math.sin(h) * way
    local free = WIDEST
    for _, up in ipairs({ 0.15, 0.6 }) do -- low rails and high ones
        local d = ray(x, y, z + up, x + rx * WIDEST, y + ry * WIDEST, z + up, 17)
        if d then free = math.min(free, d) end
    end
    if free > 2.8 and not ray(x + rx * 2.6, y + ry * 2.6, z + 1, x + rx * 2.6 + 0.01, y + ry * 2.6, z - 2.5, 17) then free = 1.4 end
    return free
end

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
    if job and job.lead then -- your partner's bike is no reason to call the whole crew off
        note("partner: " .. why)
        dropJob()
        leadOff, pause = true, 1
        return
    end
    misses += 1
    log("no rider this time (" .. why .. ")")
    dropJob()
    pause = 6
    if misses >= 4 then off = true; log("off until the game restarts: riders can't be made here"); say("The crew can't make it: this build won't add riders.") end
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
-- Your partner: Jason or Lucia, whichever you aren't. Always the real one, and only when the story has them free.
-- A handful of reads, made when you call the crew and once a second while they ride. No answer counts as no.
local JASON, LUCIA = 0x072B3FF4, 0xD058819F
local function partner() -- name, who the game says they are, their body if it's loaded, why not
    local mine = call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0)
    if mine ~= JASON and mine ~= LUCIA then return nil, nil, nil, "you're neither Jason nor Lucia" end
    local id = mine == JASON and LUCIA or JASON
    local name = id == LUCIA and "Lucia" or "Jason"
    if call("VISE::_IS_MISSION_ACTIVE", "->b") ~= false then return name, nil, nil, "mission" end
    if call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") ~= false then return name, nil, nil, "switching" end
    local pc = call("PERSCHAR::_QUERY_PERSCHAR_INDEX_FROM_HASH", "u32->h", id)
    if type(pc) ~= "string" or pc == NONE or not native.handle_valid(pc) then return name, nil, nil, "not in the story here" end
    if call("PERSCHAR::_IS_PERSISTENT_CHARACTER_DEAD", "h->b", pc) ~= false then return name, pc, nil, "dead" end
    if call("PERSCHAR::_IS_ENABLED_PERSISTENT_CHARACTER", "u32->b", id) ~= true then return name, pc, nil, "the story has them away" end
    if call("PERSCHAR::_IS_ALLOWED_PERSISTENT_CHARACTER", "u32->b", id) ~= true or call("PERSCHAR::_IS_ALIVE_PERSISTENT_CHARACTER", "u32->b", id) ~= true then
        return name, pc, nil, "the story is holding them back"
    end
    local with = call("PLAYER::_IS_SWITCH_PARTNER_ACTIVE", "->b") == true
    if not with and call("PLAYER::_IS_IN_USE_STORY_CHARACTER", "u32->b", id) ~= false then return name, pc, nil, "busy in the story" end
    local ped = call("PERSCHAR::_GET_PERSCHAR_PED_INDEX", "h->h", pc)
    if not valid(ped) then ped = nil end
    if ped and (ped == me or call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", ped, true) ~= false) then return name, pc, nil, "hurt" end
    return name, pc, ped, nil, with
end
local function leadJob(ped, pc, home)
    local bikeModel = myBike and modelOf(myBike)
    if not bikeModel then return end
    job = { step = "load", t = 0, bikeModel = bikeModel, want = "bike", tries = 0, lead = true, real = ped, pc = pc, home = home }
end
local function startLead(dt, anywhere)
    if fetch then -- on their way: loading in
        fetch.t += dt
        local ped = call("PERSCHAR::_GET_PERSCHAR_PED_INDEX", "h->h", fetch.pc)
        if valid(ped) then
            note("partner: %s loaded after %.1f s", fetch.name, fetch.t)
            leadJob(ped, fetch.pc, fetch.home)
            fetch = nil
        elseif fetch.t > 12 then
            note("partner: %s didn't load", fetch.name)
            say(fetch.name .. " can't make it this time.")
            fetch, leadOff = nil, true
        end
        return
    end
    local name, pc, ped, why, with = partner()
    if why then
        note("partner: %s stays put, %s", name or "nobody", why)
        if name then say(name .. " isn't free right now." .. (crewOn and " The crew's still coming." or "")) end
        leadOff = true
        return
    end
    local x, y, z
    if ped then x, y, z = pos(ped) else x, y, z = call("PERSCHAR::_GET_PERSCHAR_POSITION", "h->v3", pc) end -- that one lags behind the person
    local known = num(x) and num(y) and num(z)
    local far = known and sqrt((x - mx) ^ 2 + (y - my) ^ 2) or -1
    local home = known and not with and far > 80 and { pc = pc, x = x, y = y, z = z } or nil
    note("partner: %s is free, %.0f m away, %s, %s", name, far, ped and "loaded" or "not loaded", with and "with you" or "on their own")
    if DETAILS then note("partner: ownership free %s", tostring(call("PERSCHAR::_CAN_PERSCHAR_OWNERSHIP_BE_CLAIMED", "h,i32->b", pc, 0))) end
    -- From across the map is a gamble: whatever the game had them doing there may still expect them.
    if not anywhere and (not ped or far < 0 or far > 80) then
        note("partner: %s is too far away", name)
        say(name .. " is too far away." .. (crewOn and " The crew's still coming." or ""))
        leadOff = true
        return
    end
    local on = ped and call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    if valid(on) and on ~= myBike and myBike and far < 80 and modelOf(on) == modelOf(myBike) and call("VEHICLE::GET_DRIVER_OF_VEHICLE", "h->h", on) == ped then
        takeOver(ped, on) -- on one like yours already
        note("partner: riding their own already")
        return
    end
    if ped then leadJob(ped, pc, home) return end
    local c = behind(16)
    if not c then return end
    fetch = { pc = pc, t = 0, name = name, home = home }
    note("partner: asking the game to load %s here", name) -- if anything goes wrong it's right after this line
    call("PERSCHAR::_SET_PERSCHAR_POSITION", "h,v3->", pc, c.x, c.y, c.z)
    call("PERSCHAR::_FORCE_SPAWN_PERSCHAR", "h->h", pc)
end
-- Or they ride on the back of yours.
local function startBack()
    local name, _, ped, why = partner()
    leadOff = true
    if why then
        note("partner: %s stays put, %s", name or "nobody", why)
        if name then say(name .. " isn't free right now." .. (crewOn and " The crew's still coming." or "")) end
        return
    end
    local x, y = pos(ped or NONE)
    if not x or (x - mx) ^ 2 + (y - my) ^ 2 > 6400 then say(name .. " is too far away." .. (crewOn and " The crew's still coming." or "")) return end
    if sitting(ped, myBike) then return end
    if (call("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", "h->i32", myBike) or 0) < 1 or call("VEHICLE::IS_VEHICLE_SEAT_FREE", "h,i32->b", myBike, 0) ~= true then
        say("There's no room for " .. name .. " on this one.")
        return
    end
    back = { name = name, ped = ped, bike = myBike, t = 0, again = 0 }
end
local function workBack(dt)
    local b = back
    b.t += dt
    b.again -= dt
    if not valid(b.ped) or b.bike ~= myBike or b.t > 20 or sitting(b.ped, myBike) then
        local got = valid(b.ped) and myBike and sitting(b.ped, myBike)
        note("partner: %s", got and "on the back" or "didn't get on the back")
        if got then say(b.name .. " is on the back.") end
        back = nil
        if valid(myBike) then call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", myBike, false) end
        return
    end
    if b.again > 0 and (mySpeed < 2 and b.t < 11 or b.again < 1.3) then return end
    if mySpeed < 2 and b.t < 9 then -- they walk over and get on
        b.again = 9
        call("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", b.ped, b.bike, 9000, 0, 2.0, 1)
    else
        b.again = 1.2
        call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", b.ped, b.bike, 0)
    end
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
    j.all = (j.all or 0) + dt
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
            local c = behind(16 + j.tries * 8)
            if not c then if j.t > 30 then dropJob() end return end
            if sqrt((c.x - mx) ^ 2 + (c.y - my) ^ 2) < 10 then return end -- you turned round: wait for room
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
            j.bike, j.want = h, j.real and "seat" or "ped"
            j.ped = j.real
            if j.real then ours[h] = true; call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", j.real, true) end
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
        if not j.real then call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", j.ped, true) end -- people can arrive hidden in this build
        if not sitting(j.ped, j.bike) then
            if j.t > (j.real and 16 or 7) then missed("couldn't mount") return end
            j.again = (j.again or 0) - dt
            if j.real and j.t < 8 and mySpeed < 2 and not sitting(j.ped, myBike or NONE) and call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", j.ped) ~= false then
                -- You're watching: they walk over and get on.
                if j.again <= 0 then j.again = 9; call("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", j.ped, j.bike, 9000, -1, 2.0, 1) end
                return
            end
            if j.again > 2 then j.again = 0 end
            if j.again <= 0 then j.again = 1.2; call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", j.ped, j.bike, -1) end
            return
        end
        if not j.real then call("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", j.ped, 255, false) end
        call("VEHICLE::SET_VEHICLE_ENGINE_ON", "h,b,b,b->", j.bike, true, true, false)
        if mySpeed > 3 then call("VEHICLE::SET_VEHICLE_FORWARD_SPEED", "h,f32,b->", j.bike, math.min(mySpeed, 22), false) end
        if not j.real then
            call("ENTITY::SET_ENTITY_MAX_HEALTH", "h,i32->", j.ped, 2000) -- they get up from a fall
            call("ENTITY::SET_ENTITY_HEALTH", "h,i32,h,b,b->", j.ped, 2000, NONE, false, false)
        end
        call("PED::SET_PED_CAN_BE_KNOCKED_OFF_VEHICLE", "h,i32->", j.ped, 1) -- they stay on through knocks. A proper crash still takes them down
        call("PED::SET_DRIVER_ABILITY", "h,f32->", j.ped, 1)
        call("PED::SET_DRIVER_AGGRESSIVENESS", "h,f32->", j.ped, 0.2)
        for _, o in ipairs(riders) do -- close riding must not turn into a pile-up
            if valid(o.bike) then call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", j.bike, o.bike, false) end
        end
        nextId += 1
        local one = { id = nextId, real = j.real ~= nil, home = j.home, placed = clock, quad = call("VEHICLE::IS_THIS_MODEL_A_QUADBIKE", "u64->b", j.bikeModel) == true, born = clock, ped = j.ped, bike = j.bike, sent = -1, sentAt = 99, fell = 0, still = 0, offBike = 0, cool = rnd(2, 5),
            solo = rnd(5, 14), moved = 0, bound = nil, dir = j.h, turn = 0 }
        if j.lead then lead = one; table.insert(riders, 1, one) else table.insert(riders, one) end -- your partner rides next to you
        misses, job, pause = 0, nil, 0.4
        log(string.format("rider %d is in", #riders))
        note("#%d joined, %.1f s to make, %.0f m back", nextId, j.all or 0, sqrt((j.x - mx) ^ 2 + (j.y - my) ^ 2))
    end
end

---------------------------------------------------------------- riding
local STYLE = 0xC023C -- goes round cars, people and things, doesn't wait at lights
local function send(r, speed)
    r.sent, r.sentAt = speed, 0
    call("PED::SET_PED_KEEP_TASK", "h,b->", r.ped, true)
    call("TASK::TASK_VEHICLE_DRIVE_TO_COORD", "h,h,v3,f32,i32,u64,i32,f32,f32->", r.ped, r.bike, r.tx or mx, r.ty or my, r.tz or mz, speed, 1, 0, STYLE, 3.0, 60.0)
end
local function startWheelie(r, long, with)
    r.w = { t = 0, long = long, with = with, aim = nil, base = nil, tall = rnd(46, 70), pitch = nil, rate = 0, trim = 0, tilt = nil, roll = 0, turn = 0, fall = 0, air = 0, wave = rnd(0, 6) }
end
-- Cars near the crew, looked up a few times a second for all of them together.
local cars, carsAt = {}, 0
local function lookForCars(dt)
    carsAt -= dt
    if carsAt > 0 or #riders == 0 then return end
    carsAt = 0.25
    table.clear(cars)
    local cx, cy, cz, n = mx, my, mz, 1
    local ours = { [myBike or 0] = true, [mateBike or 0] = true }
    for _, r in ipairs(riders) do
        ours[r.bike] = true
        if r.px and r.gapNow and r.gapNow < 90 then cx += r.px; cy += r.py; cz += r.pz; n += 1 end
    end
    for _, h in ipairs(near(cx / n, cy / n, cz / n, 48, 2, 90)) do
        if not ours[h] then
            local x, y, z = pos(h)
            local vx, vy = call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", h, 0)
            if x and num(vx) and num(vy) then table.insert(cars, { x = x, y = y, z = z, vx = vx, vy = vy }) end
        end
    end
end
-- Which line to take: metres to the side of your track. Their own place first, then right on your track (you just
-- came through there), then round. If nothing's clear, also the speed to keep behind whatever is in the way.
local AROUND = { 0, 2.2, -2.2, 3.6, -3.6, 5, -5 }
local function pass(r, x, y, z, dir, v, tx, ty, th, side, low, high)
    local fx, fy, sx, sy = -math.sin(dir), math.cos(dir), math.cos(dir), math.sin(dir)
    local reach = v * 1.5 + 6
    local ago = 0.25 - carsAt
    local spots = {}
    for _, c in ipairs(cars) do
        local dx, dy = c.x + c.vx * ago - x, c.y + c.vy * ago - y
        local ahead, across = dx * fx + dy * fy, dx * sx + dy * sy
        local along, over = c.vx * fx + c.vy * fy, c.vx * sx + c.vy * sy
        local closing = v - along
        if ahead > -2 and ahead < reach + math.max(0, -along) * 1.5 and abs(across) < 14 and abs(c.z - z) < 4 and (closing > 0.5 or ahead < 6) then
            local when = closing > 0.5 and clamp(ahead / closing, 0, 2.5) or 0
            table.insert(spots, { at = across + over * when, ahead = ahead + math.max(0, along) * when, along = along })
        end
    end
    local function clear(off)
        local dx, dy = tx + math.cos(th) * off - x, ty + math.sin(th) * off - y
        local far, lat = math.max(6, dx * fx + dy * fy), dx * sx + dy * sy
        local worst
        for _, c in ipairs(spots) do
            if abs(c.at - lat * clamp(c.ahead / far, 0, 1)) < 2.1 and (not worst or c.ahead < worst.ahead) then worst = c end
        end
        return worst
    end
    if #spots == 0 then return side end
    if r.line and r.lineFor > 0 and r.line >= low and r.line <= high and not clear(r.line) then return r.line end
    local first = clear(side)
    if not first then return side end
    for _, off in ipairs(AROUND) do
        off = clamp(off, low, high)
        if not clear(off) then return off end
    end
    return clamp(0, low, high), math.max(0, first.along) + math.max(0, first.ahead - 6) * 0.5
end
-- Off the bike: they get up, walk back to it and get on. Too far gone and out of sight, they're put back on.
local function fallen(r, dt, gap)
    r.w = nil
    if r.offBike == 0 then
        r.fell += 1
        r.asked = 0
        note("#%d came off: %.0f mph, %.0f m from you, %s", r.id, (r.speed or 0) * 2.237, gap, r.lastW and clock - r.lastW < 1.5 and "in a wheelie" or "riding")
    end
    r.offBike += dt
    r.sent = -1
    if call("VEHICLE::IS_VEHICLE_DRIVEABLE", "h,b,b->b", r.bike, false, false) == false and not r.fixed then
        r.fixed = true
        call("VEHICLE::SET_VEHICLE_FIXED", "h->", r.bike)
    end
    if r.offBike > 30 or r.real and r.fell > 4 then return false, "never got back on" end
    r.putAt = (r.putAt or 0) - dt
    if r.offBike > 2.5 and gap > 12 and r.putAt <= 0 and (r.offBike > 8 and gap > 60 or call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", r.bike) == false
        and call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", r.ped) == false) then
        r.putAt = 1.2
        call("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", r.ped, false, false)
        call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", r.bike, false, 0, false)
        call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", r.ped, r.bike, -1)
        r.moved, r.still = 0, 99 -- and brought up behind you
        note("#%d put back on out of sight", r.id)
        return true
    end
    if r.offBike > 7 and r.putAt <= 0 and call("PED::IS_PED_RAGDOLL", "h->b", r.ped) == false then -- can't manage it on foot
        r.putAt = 2
        call("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", r.ped, false, false)
        call("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY", "h,b,i32,b->b", r.bike, false, 0, false)
        call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", r.ped, r.bike, -1)
        note("#%d helped back on", r.id)
    end
    r.asked -= dt
    if r.offBike > 1.2 and r.asked <= 0 and call("PED::IS_PED_RAGDOLL", "h->b", r.ped) == false
        and call("TASK::IS_PED_GETTING_UP", "h->b", r.ped) == false then
        r.asked = 9
        call("TASK::TASK_ENTER_VEHICLE", "h,h,i32,i32,f32,i32->", r.ped, r.bike, 9000, -1, 2.0, 1)
    end
    return true
end
-- Where each one rides: metres behind you, metres to the side (right is positive).
local SLOTS = { { 1.5, -2.6 }, { 3.5, 2.6 }, { 6.5, -1.5 }, { 8.5, 1.7 }, { 11.5, -2.6 }, { 13.5, 2.4 }, { 16.5, -1.5 } }
-- Puts a rider on the road you just rode, close behind you, where no car is.
local function bring(r, i, gap)
    for more = 0, 12, 4 do
        local c = behind(12 + 3 * i + more)
        if not c then return false end
        local free = sqrt((c.x - mx) ^ 2 + (c.y - my) ^ 2) > 9
        for _, o in ipairs(cars) do if (o.x - c.x) ^ 2 + (o.y - c.y) ^ 2 < 20 then free = false end end
        if free then
            r.w, r.still, r.moved, r.sent = nil, 0, 4, -1
            r.off, r.line, r.pace, r.lastPitch, r.placed, r.bump = 0, nil, nil, nil, clock, nil
            note("#%d brought up behind you, was %.0f m back", r.id, gap)
            call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", r.bike, c.x, c.y, c.z + 0.5, false, false, false, 0)
            call("ENTITY::SET_ENTITY_HEADING", "h,f32->", r.bike, c.h)
            call("VEHICLE::SET_VEHICLE_FORWARD_SPEED", "h,f32,b->", r.bike, clamp(mySpeed + 2, 4, 30), false)
            return true
        end
    end
    return false
end
-- Five times a second for each rider. Returns false when the rider is gone.
local function mind(r, i, dt, dial, rise, swerve)
    if not valid(r.bike) or not valid(r.ped) then return false, "the game removed them" end
    if call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", r.ped, true) ~= false then return false, "dead" end
    local x, y, z = pos(r.bike)
    if not x then return false, "no position" end
    if r.far then
        if clock - r.far > 120 then return false, "left behind" end
        if not behind(12 + 3 * i) then return true end
        if not sitting(r.ped, r.bike) then
            call("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", r.ped, false, false)
            call("PED::SET_PED_INTO_VEHICLE", "h,h,i32->", r.ped, r.bike, -1)
            r.offBike = 0
        end
        if r.brake then r.brake = nil; call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", r.bike, false) end
        if bring(r, i, sqrt((x - mx) ^ 2 + (y - my) ^ 2)) then r.far = nil end
        return true
    end
    if not sitting(r.ped, r.bike) then
        local away = sqrt((x - mx) ^ 2 + (y - my) ^ 2)
        if away > 320 then return false, "left behind on foot" end
        return fallen(r, dt, away)
    end
    if r.offBike > 0 then
        note("#%d back on after %.0f s", r.id, r.offBike)
        r.offBike, r.cool, r.fixed = 0, 5, nil
        call("PED::SET_PED_CAN_BE_KNOCKED_OFF_VEHICLE", "h,i32->", r.ped, 1)
        call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", r.ped, true)
    end
    local v, dir = speedOf(r.bike), headingOf(r.bike)
    local turned = (dir - r.dir + math.pi) % (2 * math.pi) - math.pi
    r.turn, r.dir, r.speed = abs(turned) / dt, dir, v
    local gap = sqrt((x - mx) ^ 2 + (y - my) ^ 2 + (z - mz) ^ 2)
    local slot = SLOTS[mateBike and mateBike ~= myBike and i + 1 or i] or SLOTS[#SLOTS] -- your partner's place is next to you
    r.gap, r.gapNow = slot[1], gap
    local back = gap -- how far behind you, along the way you're going
    if gap < 30 then back = (mx - x) * -math.sin(myDir) + (my - y) * math.cos(myDir) end
    r.sentAt += dt; r.cool -= dt; r.moved -= dt
    -- Riding close must not knock anyone off. The game forgets this, so it's renewed.
    for _, o in ipairs(riders) do
        if o ~= r and o.px and (o.px - x) ^ 2 + (o.py - y) ^ 2 < 225 then call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", r.bike, o.bike, false) end
    end
    if mate and gap < 40 then
        call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", r.bike, mate, false)
        if mateBike and mateBike ~= myBike then call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", r.bike, mateBike, false) end
    end
    if myBike and gap < 15 then
        call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", r.bike, myBike, false)
        call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", myBike, r.bike, false)
        call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", r.ped, myBike, false)
        if me then call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", r.bike, me, false) end
    end

    -- Where to point: a little further along your own track, each rider on their own side of it.
    local best, bi = math.huge, nil
    for n, c in ipairs(trail) do
        local d = (c.x - x) ^ 2 + (c.y - y) ^ 2
        if d < best then best, bi = d, n end
    end
    -- Far enough ahead that they never brake for it. Past you, it carries on the way you're going.
    local reach = clamp(v * 0.5 + 4, 6, 17)
    local on = bi and bi + math.ceil(reach / 4) or #trail + 1
    -- The room there is from here to there: the tightest spot on the way. In a tight one they fall in behind each other.
    local left, right, lead = WIDEST, WIDEST, 99
    for n = math.max(1, math.min(bi or #trail, #trail - 1)), math.min(on + 2, #trail) do
        local t = trail[n]
        left, right, lead = math.min(left, t.left), math.min(right, t.right), math.min(lead, t.v)
    end
    local low, high = -(left - 1.15), right - 1.15
    if low > high then low, high = (low + high) / 2, (low + high) / 2 end
    local side = clamp(slot[2], low, high)
    local tight = 1 - clamp(abs(side - 0) / abs(slot[2]), 0, 1)
    if side * slot[2] < 0 then tight = 1 end
    r.tight = (r.tight or 0) + clamp(tight - (r.tight or 0), -dt * 0.5, dt)
    r.gap = slot[1] + r.tight * (1.5 + 1.9 * i) + mySpeed * 0.06
    local c = trail[on]
    local tx, ty, tz, th
    if c then tx, ty, tz, th = c.x, c.y, c.z, c.h
    else -- past you: on round the bend you're in
        local over = math.min(clamp(reach - math.max(0, back), 3, 12), mySpeed * 0.8 + 1)
        th = myDir + clamp(myBend * over, -0.5, 0.5)
        local mid = myDir + clamp(myBend * over, -0.5, 0.5) / 2
        tx, ty, tz = mx - math.sin(mid) * over, my + math.cos(mid) * over, mz
    end
    if r.bump then -- touched something: back to the line you took
        r.bump -= dt
        if r.bump <= 0 then r.bump = nil else side = clamp(0, low, high) end
    end
    local line, slow = pass(r, x, y, z, dir, v, tx, ty, th, side, low, high)
    r.lineFor = (r.lineFor or 0) - dt
    if line ~= side or slow then
        if line ~= r.line then r.lineFor = 0.8 end
        r.line = line
    elseif r.lineFor <= 0 then r.line = nil end
    -- A pole, a sign or a car on the line they're about to take? Then the line you took. If a car's on that one, off the gas.
    if v > 4 then
        local function blocked(off)
            local ox, oy = tx + math.cos(th) * off, ty + math.sin(th) * off
            local far = sqrt((ox - x) ^ 2 + (oy - y) ^ 2)
            if far < 3 then return nil end
            local part = math.min(1, 14 / far) -- not over the next crest
            return ray(x, y, z + 0.6, x + (ox - x) * part, y + (oy - y) * part, z + (tz - z) * part + 0.6, 19, r.bike)
        end
        if blocked(r.off or 0) then
            if not r.pole then r.pole = true; note("#%d sees something ahead, %.1f m to the side", r.id, r.off or 0) end
            r.bump, side, r.line, line = 1.2, clamp(0, low, high), nil, clamp(0, low, high)
            local d = abs(r.off or 0) < 0.7 and blocked(0)
            if d and d < v * 0.7 then slow = math.min(slow or 99, d) end
        else r.pole = nil end
    end
    r.dodging = slow and "wait" or r.line and "round" or nil
    -- Ease across, never a jump to the side. Out of the way of a rail, at once.
    local quick = ((r.line or r.bump) and 11 or 3.5) * dt
    r.off = r.off or 0
    r.off = clamp(r.off + clamp((r.line or side) - r.off, -quick, quick), low, high)
    r.tx, r.ty, r.tz = tx + math.cos(th) * r.off, ty + math.sin(th) * r.off, tz
    r.low, r.high = low, high

    -- Too far or stuck: back onto your track, out of sight.
    if mySpeed > 4 and v < 1.5 then r.still += dt else r.still = 0 end
    if (gap > 32 or r.still > (gap > 14 and 1.6 or 3)) and r.moved <= 0 then
        if call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", r.bike) == false and bring(r, i, gap) then return true
        elseif gap > 320 then return false, "left behind" end
    end

    r.push = false
    -- Quick enough to close up, never a mad dash: not much faster than you went through the same spot.
    local speed = mySpeed + clamp((back - r.gap) * 0.6, -6, #cars > 12 and 6 or 8)
    speed = clamp(math.min(speed, math.max(lead, mySpeed, 5) + 7), 0, 45)
    if speed < 0.8 or mySpeed < 1.2 and back < r.gap + 2.5 and gap < 25 or not myBike and gap < 25 then -- you stopped: they pull up
        r.w = nil
        if not r.parked then
            r.parked = true
            send(r, 0)
            r.sent = 0
        end
        if v < 0.6 and not r.brake then r.brake = true; call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", r.bike, true) end
        r.want = 0
        return true
    end
    if r.parked then r.parked, r.sent, r.pace = nil, -1, v end -- off again, right away
    if r.brake then r.brake = nil; call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", r.bike, false) end
    if r.line or r.bump then speed = math.min(speed, mySpeed + 3) end -- going round something: no charging
    if slow then
        speed = math.min(speed, slow)
        if r.w then r.w.down = true end
    end
    -- The game's driver hardly gets past 10 mph here and coasts with the front up. It keeps the rider on the bike
    -- and working the bars. The line and the speed are held for it, in steer() and drive().
    r.want = speed
    r.push = call("ENTITY::IS_ENTITY_IN_AIR", "h->b", r.bike) ~= true
    if r.placed and clock - r.placed > 4 then r.placed = nil end
    if r.sent < 0 or abs(speed - r.sent) > 3 and r.sentAt > 1 or r.sentAt > 1 then send(r, speed) end
    -- Wheelies: with you, or when they feel like it.
    local style = M.STYLES[dial.crewStyle]
    local able = v > 4 and v < 27 and r.turn < 0.6 and gap < r.gap + 14 and not slow and not r.bump
    if r.w then
        if r.w.with and rise < 12 and not r.w.over then r.w.over = r.w.t + rnd(0.2, 1.8) end
        if gap > r.gap + 20 and r.w.t > 1 then r.w.down = true end -- falling behind: down and catch up
        if swerve and not r.swerved and not r.w.flick and math.random() < 0.5 then r.w.flick, r.w.flickAt = math.random() < 0.5 and 1 or -1, r.w.t + rnd(0.1, 0.5) end
    elseif able then
        if rise > 18 then
            if r.join == nil then r.join = math.random() < style[3] and rnd(0.1, 1.7) or false end
            if r.join then
                r.cool = math.min(r.cool, 1)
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

-- Along the way the wheels point, up to the speed they're after. Up and down is left alone. If they've hit
-- something, it starts again from there and doesn't shove.
local function drive(r, hx, hy, step)
    local vx, vy, vz = call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", r.bike, 0)
    if not (num(vx) and num(vy) and num(vz)) then return end
    local along, across = vx * hx + vy * hy, vx * -hy + vy * hx
    local pace = r.pace or along
    if pace > along + 4 or pace < along - 4 then
        if pace > along + 4 and pace > 5 then
            if not r.bump then
                local x, y = pos(r.bike)
                local ago, close = 0.25 - carsAt, 99
                for _, c in ipairs(cars) do
                    if x then close = math.min(close, sqrt((c.x + c.vx * ago - x) ^ 2 + (c.y + c.vy * ago - y) ^ 2)) end
                end
                local mate = 99
                for _, o in ipairs(riders) do
                    if o ~= r and x then
                        local ox, oy = pos(o.bike)
                        if ox then mate = math.min(mate, sqrt((ox - x) ^ 2 + (oy - y) ^ 2)) end
                    end
                end
                note("#%d hit " .. (mate < 2.6 and string.format("another rider? (%.1f m)", mate) or close < 6 and string.format("a car (%.0f m)", close) or string.format("a rail or wall (next car %.0f m)", close)) .. ": %.0f to %.0f mph, %.1f m to the side, room %.1f to %.1f%s", r.id, pace * 2.237, along * 2.237, r.off or 0, r.low or 0, r.high or 0,
                    r.dodging and ", " .. r.dodging or "")
            end
            r.bump = 1.5
        end
        pace = along
    end
    pace += clamp(math.min(r.want, r.most or 99) - pace, -10 * step, ((r.gapNow or 0) > (r.gap or 0) + 6 and 10 or 6) * step)
    r.pace = pace
    if pace < 0 then return end
    across *= math.exp(-step / 0.4)
    call("ENTITY::SET_ENTITY_VELOCITY", "h,v3->", r.bike, hx * pace - hy * across, hy * pace + hx * across, vz)
end

-- How fast to turn to reach the point they're after, radians a second, left is positive. Also eases off for the bend.
local function aim(r, x, y, hx, hy)
    if not r.tx then return 0 end
    local dx, dy = r.tx - x, r.ty - y
    local far = sqrt(dx * dx + dy * dy)
    if far < 1.5 then return 0 end
    local err = math.atan2(hx * dy - hy * dx, hx * dx + hy * dy)
    local v = math.max(r.pace or r.speed or 0, 2)
    local bend = 2 * math.sin(clamp(abs(err), 0, 1.57)) / math.max(far, 5)
    r.most = math.max(5, sqrt(17 / math.max(bend, 0.001)))
    return math.sign(err) * math.min(v * bend, 1.9, 15 / v + 0.3)
end
-- Every frame, for a rider with both wheels down.
local function steer(r, step)
    local v = r.bike
    local fx, fy, fz = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", v)
    local ax, ay, az = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, 0, 0, 0)
    local bx, by, bz = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, 10, 0, 0)
    if not (num(fx) and num(fy) and num(fz) and num(ax) and num(ay) and num(az) and num(bx) and num(by) and num(bz)) then return end
    local hx, hy = (ay - by) / 10, (bx - ax) / 10
    local size = sqrt(hx * hx + hy * hy)
    if size < 0.6 or abs(fz) > 0.8 then r.lastPitch, r.pace = nil, nil return end -- going over: leave it to the game
    hx, hy = hx / size, hy / size
    local pitch, tilt = math.asin(clamp(fz, -1, 1)), clamp((bz - az) / 10, -1, 1)
    local yaw = aim(r, ax, ay, hx, hy)
    drive(r, hx, hy, step)
    if r.lastPitch and (r.pace or 0) > 1.5 then
        local up, over = (pitch - r.lastPitch) / step, (r.lastTilt - tilt) / step -- what the ground is doing to it
        local spin = math.asin(clamp(r.lastX * hy - r.lastY * hx, -1, 1)) / step
        r.extra = clamp((r.extra or 0) + (yaw - spin) * 3 * step, -0.8, 0.8)
        if abs(up) < 4 and abs(over) < 4 then
            local roll = over
            if not r.quad then -- lean into it
                local lean = clamp((r.pace or 0) * yaw / 9.8, -0.6, 0.6)
                roll = clamp(5 * (tilt - lean), -2, 2)
            end
            call("ENTITY::SET_ENTITY_ANGULAR_VELOCITY", "h,v3->", v, hy * up + hx * roll, -hx * up + hy * roll, yaw * 1.3 + r.extra)
        end
    end
    r.lastPitch, r.lastTilt, r.lastX, r.lastY = pitch, tilt, hx, hy
end

-- Every frame, only for a rider whose front is up. The same control as yours, with the rider's own aim.
local function hold(r, step)
    local w = r.w
    local v = r.bike
    local x, y, z = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", v)
    if not (num(x) and num(y) and num(z)) then r.w = nil return end
    local flat = sqrt(x * x + y * y)
    r.lastW = clock
    local function done(wait, why)
        note("#%d wheelie %.1f s, top %.0f deg, %s%s", r.id, w.t, w.top or 0, why or "came down", w.with and ", with you" or "")
        r.w = nil; r.cool = wait; r.solo = math.max(r.solo, wait)
    end
    w.t += step
    -- Which way the wheels point, from the axle, and how far the right side is above level.
    local ax, ay, az = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, 0, 0, 0)
    local bx, by, bz = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", v, 10, 0, 0)
    if not (num(ax) and num(ay) and num(az) and num(bx) and num(by) and num(bz)) then return done(6, "no data") end
    local tilt = clamp((bz - az) / 10, -1, 1)
    local nx, ny = (ay - by) / 10, (bx - ax) / 10
    local size = sqrt(nx * nx + ny * ny)
    if size < 0.2 then return done(8, "fell over") end
    nx, ny = nx / size, ny / size
    if not w.pitch then
        if flat < 0.7 and not w.held then r.w = nil; r.cool = 2 return end
        w.pitch = deg(math.atan2(z, w.held and x * nx + y * ny or flat)); w.base, w.aim, w.hx, w.hy = w.held and 0 or clamp(w.pitch, -12, 25), w.pitch, nx, ny
        return
    end
    local spin = 0
    if nx * w.hx + ny * w.hy > 0 then
        spin = deg(math.asin(clamp(w.hx * ny - w.hy * nx, -1, 1))) / step
        w.hx, w.hy = nx, ny
    end
    local pitch = deg(math.atan2(z, x * w.hx + y * w.hy))
    local raw = (pitch - w.pitch) / step
    w.pitch, w.top = pitch, math.max(w.top or 0, pitch)
    local ease = 1 - math.exp(-step / 0.04)
    w.rate += (raw - w.rate) * ease
    w.turn += (spin - w.turn) * ease
    if abs(raw) > 420 or abs(spin) > 420 or pitch > 100 then return done(6, "lost it") end
    if call("ENTITY::IS_ENTITY_IN_AIR", "h->b", v) == true then
        w.air += step
        if w.air > 0.6 then return done(3, "in the air") end
        return
    end
    w.air = 0
    if pitch < 60 and abs(tilt) > 0.7 then return done(8, "fell over") end

    if w.t > w.long or w.over and w.t > w.over or (r.speed or 9) < 2.5 then w.down = true end
    local go
    if w.down then
        -- Falls on the game's own gravity from the balance point down.
        if pitch < 45 then return done(rnd(1.5, 4)) end
        w.fall = math.min(w.fall + 240 * math.max(0.35, math.cos(rad(pitch))) * step, 140)
        go = -w.fall
    else
        if w.t > 1.2 and pitch - w.base < 6 then return done(rnd(2, 5), "never came up") end
        -- Never held dead still: a slow drift and the odd dab of throttle.
        local want = clamp(w.tall + 5 * math.sin(w.t * 0.9 + w.wave) + 2.5 * math.sin(w.t * 2.7 + w.wave * 2), w.base, 74)
        w.aim = clamp(w.aim + clamp(want - w.aim, -35 * step, 70 * step), pitch - 16, pitch + 22)
        go = clamp((w.aim - pitch) * 3.6, -80, 70)
        if pitch + math.max(0, w.rate) * 0.12 > 79 then go = math.min(go, -45) end
    end
    w.trim = clamp(w.trim + (go - w.rate) * 5 * step, -110, 110)
    local ready = clamp(w.t / 0.1, 0, 1)
    local front = w.rate + (clamp(go * 1.5 + w.trim, -200, 190) - w.rate) * ready
    -- Steer towards the track. The game's driver can't with the front up.
    local up = clamp((pitch - w.base - 9) / 12, 0, 1)
    local ask = clamp(deg(aim(r, ax, ay, w.hx, w.hy)), -60, 60)
    r.lastPitch = nil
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
    if r.want then drive(r, w.hx, w.hy, step) end
end

-- Your partner rides the bike they're on, in the place next to you.
function takeOver(ped, bike)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, true)
    call("PED::SET_PED_CAN_BE_KNOCKED_OFF_VEHICLE", "h,i32->", ped, 1)
    call("PED::SET_DRIVER_ABILITY", "h,f32->", ped, 1)
    call("PED::SET_DRIVER_AGGRESSIVENESS", "h,f32->", ped, 0.2)
    for _, o in ipairs(riders) do
        if valid(o.bike) then call("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", bike, o.bike, false) end
    end
    nextId += 1
    lead = { id = nextId, real = true, placed = clock, quad = call("VEHICLE::IS_THIS_MODEL_A_QUADBIKE", "u64->b", modelOf(bike)) == true, born = clock, ped = ped, bike = bike,
        sent = -1, sentAt = 99, fell = 0, still = 0, offBike = 0, cool = rnd(2, 5), solo = rnd(5, 14), moved = 0, dir = headingOf(bike), turn = 0 }
    table.insert(riders, 1, lead)
end
-- You switched between Jason and Lucia. The one you were takes the other's place in the crew, on the bike you left them on.
local function swap(dial, seat)
    for i = #riders, 1, -1 do
        local r = riders[i]
        if r.ped == me then
            table.remove(riders, i)
            unmark(r)
            if valid(r.bike) then call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", r.bike, false) end
            if r == lead then lead = nil end
        end
    end
    call("PED::SET_PED_CAN_BE_KNOCKED_OFF_VEHICLE", "h,i32->", me, 0)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", me, false)
    call("PED::SET_PED_KEEP_TASK", "h,b->", me, false)
    if job and job.real then dropJob() end
    fetch, back, leadOff, leadCheck = nil, nil, false, 3
    if lead or not dial.partner or dial.partnerSeat == 2 then return end
    local ped, bike = lastMe, lastBike
    if not bike or bike == seat or not valid(ped) or not valid(bike) or call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", ped, true) ~= false then return end
    local px, py = pos(ped)
    local bx, by = pos(bike)
    local x, y = pos(seat or me)
    if not px or not bx or not x or (bx - x) ^ 2 + (by - y) ^ 2 > 6400 or (bx - px) ^ 2 + (by - py) ^ 2 > 900 then return end
    takeOver(ped, bike)
    if lastRise > 18 and sitting(ped, bike) then startWheelie(lead, rnd(3, 6.5), false); lead.w.held = true end -- still up: they hold it
    note("you switched: #%d takes over the bike you were on%s", nextId, lead.w and ", still up" or "")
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
    if step > 10 then lastMe, lastBike = nil, nil end
    if step <= 0 or step > 0.3 then return end
    local you = lead and call("PLAYER::PLAYER_PED_ID", "->h")
    for _, r in ipairs(riders) do
        if r == lead and r.ped == you then -- you've just switched to them: hands off
            r.w, r.push, r.parked = nil, false, nil
        elseif r.w then
            if step > 0.12 then r.w = nil else hold(r, step) end
        elseif r.parked and step < 0.12 then
            if not r.brake then
                local x, y = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", r.bike)
                local flat = num(x) and num(y) and sqrt(x * x + y * y) or 0
                if flat > 0.5 then r.want = 0; drive(r, x / flat, y / flat, step) end
            end
        elseif r.push and step < 0.12 then steer(r, step)
        else r.pace, r.lastPitch = nil, nil
        end
    end
    clock += step
    frame += step; frames += 1
    look += step
    if look < 0.2 then return end
    local slice = look
    look = 0

    me = call("PLAYER::PLAYER_PED_ID", "->h")
    if not valid(me) then me = nil; dropJob() return end
    -- Switching between Jason and Lucia: everyone keeps riding, and nothing's decided until you're in charge again.
    local switching = call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") == true
    local swapped = lastMe ~= nil and me ~= lastMe
    switchFor = switching and switchFor + slice or 0
    if swapped and not switching and not (seat and sitting(me, seat)) then settle += slice end
    if switching and switchFor < 45 or swapped and not switching and settle > 0 and settle < 1.5 and not (seat and sitting(me, seat)) then
        for _, r in ipairs(riders) do r.w, r.push, r.parked = nil, false, nil end
        return
    end
    if not switching then
        if swapped and dial.on and (dial.crew or dial.duo) then swap(dial, seat) end
        lastMe, lastBike, lastRise, settle = me, seat, rise or 0, 0
    end
    if seat and seat ~= myBike then call("VEHICLE::SET_VEHICLE_HANDBRAKE", "h,b->", seat, false) end -- yours now: nothing holds it
    myBike = seat
    local x, y, z = pos(seat or me)
    if not x then return end
    if #trail > 0 and sqrt((x - trail[#trail].x) ^ 2 + (y - trail[#trail].y) ^ 2) > 60 then -- you were moved: they come too, as soon as you've ridden a few metres there
        table.clear(trail)
        for _, r in ipairs(riders) do r.far, r.w, r.push, r.parked = clock, nil, false, nil end
        if #riders > 0 then note("you were moved, bringing %d riders", #riders) end
    end
    mx, my, mz, myDir, mySpeed = x, y, z, headingOf(seat or me), speedOf(seat or me)
    if mySpeed > 2.5 then
        local vx, vy = call("ENTITY::GET_ENTITY_VELOCITY", "h,i32->v3", seat or me, 0)
        if num(vx) and num(vy) and vx * vx + vy * vy > 4 then myDir = math.atan2(-vx, vy) end
    end
    if seat and mySpeed > 1.5 and call("ENTITY::IS_ENTITY_IN_AIR", "h->b", seat) ~= true then
        local c = trail[#trail]
        if not c or sqrt((x - c.x) ^ 2 + (y - c.y) ^ 2) > 4 then
            -- Which way you travelled, not which way the bike was thrown.
            local h = c and math.atan2(c.x - x, y - c.y) or myDir
            if c then c.h += ((h - c.h + math.pi) % (2 * math.pi) - math.pi) * 0.5 end
            table.insert(trail, { x = x, y = y, z = z, h = h, v = mySpeed, left = room(x, y, z, h, -1), right = room(x, y, z, h, 1) })
            if #trail > 60 then table.remove(trail, 1) end
            local n = #trail
            if n > 3 then
                local a, b = trail[n - 2], trail[n]
                local far = sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
                myBend = clamp(((b.h - a.h + math.pi) % (2 * math.pi) - math.pi) / math.max(far, 4), -0.08, 0.08)
            end
        end
    end
    away = seat and 0 or away + slice
    if call("CAMERA::IS_SCREEN_FADED_OUT", "->b") == true then -- loading somewhere: they wait
        for _, r in ipairs(riders) do r.w, r.push, r.parked = nil, false, nil end
        return
    end
    crewOn = dial.crew == true
    local on = dial.on and (dial.crew or dial.duo) -- duo: just your partner
    if away > 75 and M.busy() then M.left = true end
    if not on or away > 75 or call("VISE::_IS_MISSION_ACTIVE", "->b") == true or call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") == true
        or call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", me, true) ~= false then
        if M.busy() then M.clear(false) end
        table.clear(trail)
        return
    end

    if (dial.partnerSeat or 1) ~= seatNow then -- on their own bike, or on the back of yours
        seatNow = dial.partnerSeat or 1
        back, leadOff = nil, false
        if job and job.lead then dropJob() end
        if lead and seatNow == 2 then lead.over = "getting on the back" end
    end
    local kind = dial.gang .. "/" .. dial.ride
    if kind ~= kindNow then -- a new crew: the old one peels off
        kindNow = kind
        if M.busy() then M.clear(false); pause = 1.5 end
        made = 0
    end
    mate, mateBike = nil, nil
    if #riders > 0 or dial.partner then -- Jason or Lucia, whichever you aren't
        local p = call("PLAYER::_GET_PARTNER_PED", "->h")
        if valid(p) and p ~= me then
            local px, py = pos(p)
            if px and (px - mx) ^ 2 + (py - my) ^ 2 < 3600 and call("PED::IS_PED_DEAD_OR_DYING", "h,b->b", p, true) == false then
                mate = p
                local v = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", p, false)
                if valid(v) then mateBike = v end
            end
        end
    end
    if lead then
        if lead.real and lead.ped == mate then mate, mateBike = nil, nil -- already in the crew
        end
        leadCheck -= slice
        if leadCheck <= 0 then
            leadCheck = 1
            local _, _, _, why = partner()
            if why then lead.over = why end
        end
        if lead.real and lead.ped == me then lead.over = "you switched to them" end
        if not dial.partner then lead.over = "turned off" end
    end
    local most = (crewOn and dial.riders or 0) + (lead and 1 or 0)
    lookForCars(slice)
    for i = #riders, 1, -1 do
        local r = riders[i]
        r.px, r.py, r.pz = pos(r.bike)
        local stay, why = false, "fewer riders"
        if r.over then why = r.over
        elseif i <= most then stay, why = mind(r, i, slice, dial, rise, swerve) end
        if not stay then
            note("#%d gone: %s, %.0f m from you, rode %.0f s, fell %d times", r.id, why or "?", r.gapNow or -1, clock - r.born, r.fell)
            table.remove(riders, i)
            dismiss(r, false)
            if r == lead then
                lead = nil
                if r.real and not r.over then leadOff = true end -- they'd rather not: left alone until you call again
            end
            pause = math.max(pause, r.over == "getting on the back" and 0.4 or 2)
        end
    end
    for _, r in ipairs(riders) do mark(r, dial.crewMap ~= false) end
    if not here and #riders > 0 and #riders >= most and (lead or leadOff or not dial.partner) then
        here = true
        local others = #riders - (lead and 1 or 0)
        local who = lead and (call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0) == LUCIA and "Jason" or "Lucia")
        local many = others == 1 and "1 rider" or others .. " riders"
        say(who and (others == 0 and who .. " is with you." or "Your crew is here: " .. who .. " and " .. many .. ".") or "Your crew is here: " .. many .. ".")
    end
    if DETAILS and #riders > 0 then
        noteAt -= slice
        if noteAt <= 0 then
            noteAt = 3
            local out = {}
            for _, r in ipairs(riders) do
                table.insert(out, string.format("#%d %.0fm %.0f/%.0fmph%s%s", r.id, r.gapNow or -1, (r.speed or 0) * 2.237, (r.want or 0) * 2.237,
                    r.offBike > 0 and " OFF" or r.w and string.format(" up%.0f", r.w.pitch or 0) or "", r.dodging and " " .. r.dodging or ""))
            end
            local t = trail[#trail]
            note("you %.0fmph%s, %d cars, room %.1f/%.1f | %s", mySpeed * 2.237, rise > 18 and " up" or "", #cars, t and t.left or -1, t and t.right or -1, table.concat(out, " | "))
        end
    end
    if not crewOn and (leadOff or not dial.partner) and not back and not job and #riders == 0 then M.done = true end -- on the back, or can't come: nothing left to do
    pause -= slice
    if back then workBack(slice)
    elseif job then workJob(slice)
    elseif seat and dial.partner and seatNow == 2 and not lead and not leadOff and pause <= 0 then startBack()
    elseif seat and dial.partner and not lead and not leadOff and pause <= 0 and behind(16) then startLead(slice, dial.partnerFar == true)
    elseif seat and #riders < most and pause <= 0 and behind(16) then
        if not plain and frames > 60 then plain = frame / frames end
        frame, frames = 0, 0
        startJob(dial)
    elseif plain and #riders == most and frames > 300 then
        log(string.format("%d riders: %.1f ms a frame, %.1f before they came", #riders, frame / frames * 1000, plain * 1000))
        plain = nil
    end
end

return M
