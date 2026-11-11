addon.name    = 'LuvlyGrinder'
addon.author  = 'Brax'
addon.version = '0.9'
addon.desc    = 'Simple low-level grinding bot: scan, select, pull, melee, WS, rest.'
addon.link    = ''

require('common')
local imgui    = require('imgui')
local settings = require('settings')

--------------------------------------------------------------------------------
-- Config (saved per character) / runtime state
--------------------------------------------------------------------------------
local defaults = T{
    scan_radius = 30,                  -- only list/hunt mobs this close (yalms)
    pull_mode   = 3,                   -- 1 = spell/ability, 2 = ranged attack, 3 = melee (just run up)
    pull_range  = 17,                  -- modes 1/2: stop and pull from this distance
    melee_range = 3.5,                 -- close to this distance once engaged
    pull_cmd    = '/ma "Stone" <t>',   -- mode 1: anything you like (/ma, /ja ...)
    rest_start  = 55,                  -- don't start a fight below this HP%
    rest_stop   = 90,                  -- stop resting at this HP%
    use_mp      = true,                -- also rest on MP%
    mp_start    = 25,
    mp_stop     = 80,
    stand_delay = 2,                   -- seconds to wait after standing up before moving
    pull_wait   = 8,                   -- seconds to wait for the pull to take before retrying
    max_pulls   = 3,                   -- give up on a mob after this many failed pulls
    ws_on       = false,
    ws_cmd      = '/ws "Fast Blade" <t>',
    ws_tp       = 1000,                -- fire the WS at or above this TP
    ws_min_hp   = 10,                  -- ...but not if the mob is already below this HP%
    leash_on    = false,
    leash_radius = 25,                 -- hunt radius around the anchor
    home_x      = 0,
    home_b      = 0,                   -- second ground axis (see hpos)
    home_zone   = 0,                   -- 0 = no anchor set
    walk_method = 0,                   -- how we steer home (0 = not detected yet; auto-detected)
    camp_mode   = false,               -- don't pull: stay at camp, fight what the party pulls or what attacks us
    watch_on    = false,               -- wait while a watched party member (the healer) is low on MP
    watch_name  = '',
    watch_mp_start = 20,               -- start waiting when their MP% drops below this
    watch_mp_stop  = 60,               -- carry on once they are back above this
    ability_gap = 3,                   -- seconds between any two abilities (lets spells finish)
    abilities   = T{},                 -- list of { cmd, on, delay, gap }
    selected    = T{},                 -- [mobName] = true
}
local cfg = settings.load(defaults)
math.randomseed(os.time())

local running  = false    -- bot on/off (never saved; always starts off)
local ui_open  = { true }
local mobs     = {}       -- grouped scan results for the UI
local blacklist = {}      -- [index] = os.clock() expiry
local anchor   = nil      -- { x, z, zone } (loaded from settings below)
if cfg.home_zone ~= 0 then anchor = { x = cfg.home_x, z = cfg.home_b, zone = cfg.home_zone } end
local THREAT_RANGE = 50   -- how far away an attacker can be and still be noticed (entity data goes stale past this)
local hurt_until, last_hpp = 0, 100   -- 'we just lost HP' window, used to spot unseen attackers
local party_idx, my_claim_id = {}, 0  -- party members' entity indices / our claim id (set by party_ids)
local ground_b = nil      -- second ground axis: 'Y' | 'Z' (detected, see detect_axes)
local anchor_giveup = 0   -- os.clock() until which we ignore the anchor (couldn't get back to it)
local ret = { d = nil, t = 0, fails = 0, good = 0, rung = 1, px = 0, pb = 0 }
local ANCHOR_TOL = 5      -- 'close enough' to the anchor, in yalms (rough is fine)

local state    = 'idle'   -- idle | return | rest | stand | approach | pull | fight
local tgt      = nil      -- current target index
local t_state  = 0
local pulls    = 0
local following = false
local follow_goal = nil
local last_scan, last_tick, last_attack, last_ws, face_next = 0, 0, 0, 0, 0
local dirty_at = nil

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------
local function mm()  return AshitaCore:GetMemoryManager() end
local function cmd(c) AshitaCore:GetChatManager():QueueCommand(1, c) end
local function say(m) cmd('/echo [LuvlyGrinder] ' .. m) end
local function set_state(s) state = s; t_state = os.clock() end
local function mark_dirty() dirty_at = os.clock() end

local function dist(i)
    return math.sqrt(mm():GetEntity():GetDistance(i))
end

local function set_target(i)
    local ok = pcall(function() mm():GetTarget():SetTarget(i, false) end)
    if not ok then cmd('/target ' .. mm():GetEntity():GetName(i)) end
end

-- Movement: same AutoFollow memory approach as LuvlyHealer.
local function stop_move()
    if following then
        local af = mm():GetAutoFollow()
        if af ~= nil then af:SetIsAutoRunning(0) end
        following = false
        follow_goal = nil
    end
end

local function move_to(i)
    local af  = mm():GetAutoFollow()
    local sid = mm():GetEntity():GetServerId(i)
    if af == nil or type(sid) ~= 'number' or sid <= 0 then return false end

    -- If the game cancelled auto-run (manual movement etc.), resync.
    if following then
        local ok, r = pcall(function() return af:GetIsAutoRunning() end)
        if ok and (r == 0 or r == false) then following = false end
    end
    if following and follow_goal == i then return true end

    af:SetTargetIndex(i)
    af:SetTargetServerId(sid)
    af:SetFollowTargetIndex(i)
    af:SetFollowTargetServerId(sid)
    af:SetIsAutoRunning(1)
    following = true
    follow_goal = i
    return true
end

local function stop_all()
    running = false
    stop_move()
    tgt = nil
    set_state('idle')
end

local function party_ids()
    local ids, pty = {}, mm():GetParty()
    party_idx = {}
    for j = 0, 17 do
        if pty:GetMemberIsActive(j) == 1 then
            local id = bit.band(pty:GetMemberServerId(j), 0xFFFF)
            ids[id] = true
            if j == 0 then my_claim_id = id end
            local ti = pty:GetMemberTargetIndex(j)
            if ti and ti ~= 0 then party_idx[ti] = true end
        end
    end
    return ids
end

-- returns: 'free' | 'ours' | 'theirs', and for 'ours' a second value:
--   'me'    = it is on us (we claimed it, it is targeting us, or it is hitting us)
--   'party' = a party member claimed it or is its target
-- Casters and archers attack from range, so "on us" is judged by claim / target, not by distance.
local function claim_of(i, ids)
    -- Low word = claimer's server id, high word = a 0/1 flag (per the Ashita SDK).
    local ent = mm():GetEntity()
    local low = bit.band(ent:GetClaimStatus(i), 0xFFFF)
    if low ~= 0 then
        if low == my_claim_id then return 'ours', 'me' end
        return (ids[low] and 'ours' or 'theirs'), 'party'
    end
    if ent:GetStatus(i) == 1 then               -- engaged but not claimed yet (claim lands on its first hit)
        local d = dist(i)
        local ok, t = pcall(function() return ent:GetTargetedIndex(i) end)
        if ok and type(t) == 'number' and t ~= 0 then
            if t == mm():GetParty():GetMemberTargetIndex(0) then return 'ours', 'me' end
            if party_idx[t] then return 'ours', 'party' end
        end
        if d <= 12 then return 'ours', 'me' end                                  -- right next to us
        if os.clock() < hurt_until and d <= THREAT_RANGE then return 'ours', 'me' end   -- we're losing HP and it is engaged
    end
    return 'free'
end

local function alive(i)
    local ent = mm():GetEntity()
    if ent:GetHPPercent(i) <= 0 or ent:GetStatus(i) >= 2 then return false end
    local ok, flags = pcall(function() return ent:GetRenderFlags0(i) end)
    if ok and type(flags) == 'number' and bit.band(flags, 0x200) == 0 then return false end
    return true
end

-- Anchor ("home spot": run back to it, hunt within a radius of it) -----------------
local function my_zone()  return mm():GetParty():GetMemberZone(0) end
local function my_index() return mm():GetParty():GetMemberTargetIndex(0) end

local function anchor_active()
    return cfg.leash_on and anchor ~= nil and ground_b ~= nil and anchor.zone == my_zone() and os.clock() >= anchor_giveup
end

-- Ground position. Ashita's entity position is stored X, Z, Y: X and Y are the ground
-- axes and Z is height in the game's own convention. Rather than trust that, the bot
-- checks it against the game's own distance-to-player numbers and uses whichever of
-- (X,Y) or (X,Z) matches. `ground_b` is the name of the second ground axis.

local function get_b(i)
    local ent = mm():GetEntity()
    if ground_b == 'Z' then return ent:GetLocalPositionZ(i) end
    return ent:GetLocalPositionY(i)
end

local function hpos(i)
    return mm():GetEntity():GetLocalPositionX(i), get_b(i)
end

local function detect_axes()
    if ground_b then return end
    local ent, me = mm():GetEntity(), my_index()
    if me == 0 then return end
    local mx, my_, mz = ent:GetLocalPositionX(me), ent:GetLocalPositionY(me), ent:GetLocalPositionZ(me)
    local errY, errZ, n = 0, 0, 0
    for i = 1, 0x3FF do
        if i ~= me and n < 15 then
            local nm = ent:GetName(i)
            local r = math.sqrt(ent:GetDistance(i))
            if nm and nm ~= '' and r > 2 and r < 45 then
                local dx = ent:GetLocalPositionX(i) - mx
                local dy = ent:GetLocalPositionY(i) - my_
                local dz = ent:GetLocalPositionZ(i) - mz
                errY = errY + math.abs(math.sqrt(dx * dx + dy * dy) - r)
                errZ = errZ + math.abs(math.sqrt(dx * dx + dz * dz) - r)
                n = n + 1
            end
        end
    end
    if n >= 3 then
        ground_b = (errZ < errY) and 'Z' or 'Y'
        say(string.format('Ground axes: X + %s (checked %d entities).', ground_b, n))
    end
end

local function set_anchor()
    local me = my_index()
    if me == 0 then return end
    detect_axes()
    if not ground_b then
        say("Can't tell the map axes yet (need a few NPCs/monsters in view). Try again in a moment.")
        return
    end
    local x, b = hpos(me)
    anchor = { x = x, z = b, zone = my_zone() }
    cfg.home_x, cfg.home_b, cfg.home_zone = x, b, anchor.zone
    anchor_giveup = 0
    mark_dirty()
end

-- Distance (flat, yalms) from the anchor to an entity.
local function anchor_dist(i)
    if not anchor then return nil end
    local x, b = hpos(i)
    local dx, dz = x - anchor.x, b - anchor.z
    return math.sqrt(dx * dx + dz * dz)
end

-- Walking to a map point -------------------------------------------------------------
-- The game only auto-follows *entities*, but per the Ashita SDK the auto-follow struct
-- also allows "auto-running in a direction" (a delta vector + the auto-run flag, with no
-- follow target). The bot tries these "methods" in order the first time it needs to go
-- home, watches whether the distance to the anchor shrinks, and remembers the first one
-- that works (cfg.walk_method; `/lg calibrate` resets it).
--   1     direction vector -> follow delta fields (same axis layout as entities)
--   2     direction vector -> follow delta fields (other ground-axis field)
--   3..10 turn to face the anchor (8 yaw conventions), auto-run forward
--   11    follow a fixed NPC standing near the anchor (uses the proven follow path)
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
local YAW = { {-1, 0}, {1, 0}, {-1, math.pi / 2}, {1, math.pi / 2},
              {-1, -math.pi / 2}, {1, -math.pi / 2}, {-1, math.pi}, {1, math.pi} }
local LAST_RUNG = 11

local function find_landmark()
    local ent, best, bd = mm():GetEntity(), nil, nil
    for i = 1, 0x3FF do
        local f = ent:GetSpawnFlags(i)
        if bit.band(f, 0x2) ~= 0 and bit.band(f, 0x10) == 0 then
            local n = ent:GetName(i)
            local ok, rf = pcall(function() return ent:GetRenderFlags0(i) end)
            local visible = not (ok and type(rf) == 'number' and bit.band(rf, 0x200) == 0)
            if n and n ~= '' and visible then
                local d = anchor_dist(i)
                if d and d <= 20 and (not bd or d < bd) then best, bd = i, d end
            end
        end
    end
    return best
end

-- Drive toward the anchor with the given method; false if that method can't be used.
local function drive_to_anchor(rung, me)
    local ent, af = mm():GetEntity(), mm():GetAutoFollow()
    if af == nil then return false end

    if rung == LAST_RUNG then
        if not ret.lm then ret.lm = find_landmark() end
        if not ret.lm then return false end
        return move_to(ret.lm)
    end

    local mx, mb = hpos(me)
    local dx, db = anchor.x - mx, anchor.z - mb
    local ok
    if rung <= 2 then
        -- which delta field carries the second ground axis?
        local use_y = (rung == 1) == (ground_b ~= 'Z')
        ok = pcall(function()
            af:SetFollowDeltaX(dx)
            if use_y then af:SetFollowDeltaY(db); af:SetFollowDeltaZ(0)
            else          af:SetFollowDeltaZ(db); af:SetFollowDeltaY(0) end
            af:SetFollowDeltaW(1)
        end)
    else
        local v = YAW[rung - 2]
        ok = pcall(function() ent:SetLocalPositionYaw(me, v[1] * atan2(db, dx) + v[2]) end)
    end
    if not ok then return false end

    if following then   -- resync if the game cancelled auto-run
        local ok2, r = pcall(function() return af:GetIsAutoRunning() end)
        if ok2 and (r == 0 or r == false) then following = false end
    end
    if not (following and follow_goal == 'pt') then
        af:SetTargetIndex(0); af:SetTargetServerId(0)
        af:SetFollowTargetIndex(0); af:SetFollowTargetServerId(0)
        af:SetIsAutoRunning(1)
        following = true
        follow_goal = 'pt'
    end
    return true
end

--------------------------------------------------------------------------------
-- Scanning
--------------------------------------------------------------------------------
local scan_cache, scan_at = nil, 0
local function scan()
    if scan_cache and os.clock() - scan_at < 0.1 then return scan_cache end
    local ent, ids = mm():GetEntity(), party_ids()
    local use_anchor = anchor_active()
    local groups, cands = {}, {}
    for i = 1, 0x3FF do
        if bit.band(ent:GetSpawnFlags(i), 0x10) ~= 0 and alive(i) then
            local name = ent:GetName(i)
            if name and name ~= '' then
                local d = dist(i)
                local claim, why = claim_of(i, ids)
                local ad = use_anchor and anchor_dist(i) or nil
                local inside
                if use_anchor then
                    -- hunt area is a circle around the anchor (plus anything already on us)
                    inside = ad <= cfg.leash_radius
                else
                    inside = d <= cfg.scan_radius
                end
                -- Anything on us counts at any range (casters!); party claims only nearby.
                if claim == 'ours' and d <= THREAT_RANGE and (why == 'me' or d <= cfg.scan_radius) then inside = true end
                if inside then
                    local g = groups[name] or { name = name, count = 0, nearest = 999 }
                    g.count = g.count + 1
                    g.nearest = math.min(g.nearest, d)
                    groups[name] = g
                    cands[#cands + 1] = { index = i, name = name, d = d, claim = claim, ad = ad }
                end
            end
        end
    end
    mobs = {}
    for _, g in pairs(groups) do mobs[#mobs + 1] = g end
    table.sort(mobs, function(a, b) return a.nearest < b.nearest end)
    scan_cache, scan_at = cands, os.clock()
    return cands
end

-- Mobs already fighting us/party first (adds), then nearest unclaimed.
local function pick_target(filter)
    local best
    local now = os.clock()
    for _, c in ipairs(scan()) do
        local in_leash = c.claim == 'ours' or c.ad == nil or c.ad <= cfg.leash_radius
        local wanted = (cfg.selected[c.name] and not (cfg.camp_mode and c.claim ~= 'ours')) or c.claim == 'ours'
        if wanted and c.claim ~= 'theirs' and in_leash and (blacklist[c.index] or 0) < now
           and (not filter or filter(c)) then
            local score = c.d - (c.claim == 'ours' and 1000 or 0)
            if not best or score < best.score then best = { index = c.index, score = score, claim = c.claim } end
        end
    end
    if not best then return nil end
    return best.index, best.claim
end

-- True for monsters lying between us and the anchor (roughly on our way home).
local function on_the_way_filter(me)
    local mx, mz = hpos(me)
    local ax, az = anchor.x - mx, anchor.z - mz
    local len = math.sqrt(ax * ax + az * az)
    if len < 1 then return function() return false end end
    return function(c)
        local px, pz = hpos(c.index)
        local bx, bz = px - mx, pz - mz
        local along  = (bx * ax + bz * az) / len        -- distance toward the anchor
        local across = math.abs(bx * az - bz * ax) / len -- sideways offset from our path
        return along > 0 and along < len + 3 and across <= 10
    end
end

--------------------------------------------------------------------------------
-- Healer watch: wait while a chosen party member (the healer) is low on MP
--------------------------------------------------------------------------------
local hold = false
local function healer_hold()
    if not cfg.watch_on or cfg.watch_name == '' then hold = false; return false end
    local pty, zone, want = mm():GetParty(), my_zone(), cfg.watch_name:lower()
    for j = 1, 5 do
        if pty:GetMemberIsActive(j) ~= 0 and pty:GetMemberZone(j) == zone
           and (pty:GetMemberName(j) or ''):lower() == want then
            local mp = pty:GetMemberMPPercent(j)
            if hold then
                if mp >= cfg.watch_mp_stop then hold = false end
            elseif mp < cfg.watch_mp_start then
                hold = true
            end
            return hold
        end
    end
    hold = false      -- not in the party / not in this zone: nothing to wait for
    return false
end

--------------------------------------------------------------------------------
-- Combat abilities: use each one once it is off cooldown, after a random delay
--------------------------------------------------------------------------------
local last_ability = 0
local ab_arm, ab_last = {}, {}     -- by command text: planned fire time / last used

-- Is a "/ja" or "/ma" command off cooldown? Anything we can't look up counts as ready.
local function ability_ready(c)
    local kind, name = c:match('^/(%w+)%s+"([^"]+)"')
    if not kind then kind, name = c:match('^/(%w+)%s+([^%s<]+)') end
    if not kind then return true end
    kind = kind:lower()
    local res, rec = AshitaCore:GetResourceManager(), mm():GetRecast()
    if kind == 'ja' or kind == 'jobability' then
        local ab
        for lang = 0, 2 do
            local ok, r = pcall(function() return res:GetAbilityByName(name, lang) end)
            if ok and r then ab = r; break end
        end
        if not ab then return true end
        for x = 0, 31 do
            local id = rec:GetAbilityTimerId(x)
            if (id ~= 0 or x == 0) and id == ab.RecastTimerId then
                return rec:GetAbilityTimer(x) <= 0
            end
        end
        return true
    elseif kind == 'ma' or kind == 'magic' then
        local sp
        for lang = 0, 2 do
            local ok, r = pcall(function() return res:GetSpellByName(name, lang) end)
            if ok and r then sp = r; break end
        end
        if not sp then return true end
        return rec:GetSpellTimer(sp.Index) <= 0
    end
    return true
end

local function use_abilities(now, mystat)
    if mystat ~= 1 or following then return end
    if now - last_ability < cfg.ability_gap or now - last_ws < 2 then return end
    for _, e in ipairs(cfg.abilities) do
        if e.on and e.cmd and e.cmd ~= '' and now - (ab_last[e.cmd] or 0) >= (e.gap or 0) then
            if ability_ready(e.cmd) then
                if not ab_arm[e.cmd] then ab_arm[e.cmd] = now + math.random() * (e.delay or 0) end
                if now >= ab_arm[e.cmd] then
                    cmd(e.cmd)
                    ab_last[e.cmd], last_ability, ab_arm[e.cmd] = now, now, nil
                    return                      -- one per tick
                end
            else
                ab_arm[e.cmd] = nil
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Brain
--------------------------------------------------------------------------------
local function abandon()
    stop_move()
    if tgt then blacklist[tgt] = os.clock() + 60 end
    tgt = nil
    pulls = 0
    set_state('idle')
end

local function tick()
    if not running then return end
    local pty, ent = mm():GetParty(), mm():GetEntity()
    local me = pty:GetMemberTargetIndex(0)
    if me == 0 then return end
    detect_axes()

    local mystat = ent:GetStatus(me)           -- 0 idle, 1 engaged, 33 resting
    local hpp, mpp = pty:GetMemberHPPercent(0), pty:GetMemberMPPercent(0)
    local ids, now = party_ids(), os.clock()
    local waiting = healer_hold()              -- watched party member is low on MP
    if hpp < last_hpp then hurt_until = now + 6 end   -- lost HP just now: an attacker may be out of sight
    last_hpp = hpp

    -- Resting -----------------------------------------------------------------
    if state == 'rest' then
        -- Attacked (or a party mob is on us) while sitting: stand up and defend.
        local _, tc = pick_target()
        if tc == 'ours' then
            if mystat == 33 then cmd('/heal off') end
            set_state('idle')
            return
        end
        local done = hpp >= cfg.rest_stop and (not cfg.use_mp or mpp >= cfg.mp_stop) and not waiting
        if done then
            if mystat == 33 then cmd('/heal off') end
            set_state('stand')                 -- give the stand-up animation time to finish
        elseif mystat == 1 then
            set_state('idle')                  -- something hit us; go deal with it
        elseif mystat ~= 33 and now - t_state > 2 then
            cmd('/heal on'); t_state = now
        end
        return
    end

    -- Standing up: wait for the status to clear, then a short delay, before moving.
    -- (Moving mid stand-up cancels auto-run, which is what caused 'follow cancelled'.)
    if state == 'stand' then
        local _, tc = pick_target()
        if mystat == 1 or tc == 'ours' then
            set_state('idle')                  -- something attacked us while standing
        elseif mystat == 33 then
            if now - t_state > 3 then cmd('/heal off'); t_state = now end
        elseif now - t_state >= cfg.stand_delay then
            set_state('idle')
        end
        return
    end

    -- Running back to the anchor ------------------------------------------------------
    if state == 'return' then
        local function giveup(msg)
            anchor_giveup = now + 60
            stop_move()
            say(msg .. ' Hunting from here for a minute.')
            set_state('idle')
        end
        if not anchor_active() then stop_move(); set_state('idle'); return end
        local _, c = pick_target()
        -- something on us, or a target between us and home: hunt it instead of running past it
        if c == 'ours' or pick_target(on_the_way_filter(me)) then stop_move(); set_state('idle'); return end
        local ad = anchor_dist(me)
        if ad <= ANCHOR_TOL then stop_move(); set_state('idle'); return end
        if now - t_state > 90 then giveup("Couldn't reach the anchor."); return end

        local calibrating = cfg.walk_method == 0
        local function next_rung()
            stop_move()
            ret.rung, ret.good, ret.d, ret.t, ret.lm = ret.rung + 1, 0, nil, now, nil
            return ret.rung > LAST_RUNG
        end

        -- Are we really heading for the anchor? Compare where we actually moved with the
        -- straight line to the anchor (so half-working methods don't pass as working).
        local cx, cb = hpos(me)
        if ret.d == nil then
            ret.d, ret.t, ret.px, ret.pb = ad, now, cx, cb
        elseif now - ret.t >= 1.5 then
            local mvx, mvb = cx - ret.px, cb - ret.pb
            local mv = math.sqrt(mvx * mvx + mvb * mvb)
            local tx, tb = anchor.x - ret.px, anchor.z - ret.pb
            local tl = math.sqrt(tx * tx + tb * tb)
            local aligned = mv >= 2 and tl > 0 and (mvx * tx + mvb * tb) / (mv * tl) >= 0.9
            if aligned then
                ret.fails = 0
                ret.good = ret.good + 1
                if calibrating and ret.good >= 2 then
                    cfg.walk_method = ret.rung
                    mark_dirty()
                    say('Found a way home (method ' .. ret.rung .. '); remembered.')
                end
            elseif calibrating then
                if next_rung() then giveup("None of the ways to walk home worked."); return end
            else
                ret.fails = ret.fails + 1
                if ret.fails >= 3 then giveup("Can't get back to the anchor (blocked?)."); return end
            end
            ret.d, ret.t, ret.px, ret.pb = ad, now, cx, cb
        end

        local rung = calibrating and ret.rung or cfg.walk_method
        if not drive_to_anchor(rung, me) then
            if calibrating then
                if next_rung() then giveup("None of the ways to walk home worked."); return end
            else
                giveup("That way of walking home stopped working (try /lg calibrate).")
            end
        end
        return
    end

    local need_rest = hpp < cfg.rest_start or (cfg.use_mp and mpp < cfg.mp_start)

    -- Idle: rest or choose a target ----------------------------------------------
    if state == 'idle' then
        stop_move()                            -- never carry auto-run into the idle decision
        local t, tclaim = pick_target()
        if tclaim ~= 'ours' and anchor_active() and anchor_dist(me) > ANCHOR_TOL then
            local bt, bclaim = pick_target(on_the_way_filter(me))
            if bt then
                t, tclaim = bt, bclaim         -- a target on the way home: take it first
            else
                -- still flagged as engaged right after a kill: disengage first
                if mystat == 1 then
                    if now - last_attack > 1 then cmd('/attack off'); last_attack = now end
                    return
                end
                ret = { d = nil, t = now, fails = 0, good = 0, rung = 1 }
                set_state('return')            -- nothing en route: head home, then hunt around the anchor
                return
            end
        end
        if (need_rest or waiting) and tclaim ~= 'ours' then
            -- Low HP/MP (or waiting for the healer) and nothing is attacking us: don't start another fight.
            -- Right after a kill we're still flagged engaged, so disengage and
            -- wait for that to clear before resting.
            stop_move()
            if mystat == 1 then
                if now - last_attack > 1 then cmd('/attack off'); last_attack = now end
                return
            end
            cmd('/heal on'); set_state('rest'); return
        end
        tgt = t
        if tgt then
            pulls = 0
            if cfg.pull_mode == 3 or tclaim == 'ours' then face_next = 0; set_state('fight') else set_state('approach') end
        end
        return
    end

    -- Everything below needs a live target ------------------------------------------
    if not tgt or not alive(tgt) then
        stop_move()
        tgt = nil
        set_state('idle')
        return
    end
    local claim = claim_of(tgt, ids)
    if claim == 'theirs' then
        if mystat == 1 then cmd('/attack off') end
        abandon()
        return
    end
    local d = dist(tgt)

    -- Never move/pull/attack while still resting: stand up first.
    if mystat == 33 then
        if now - last_attack > 2 then cmd('/heal off'); last_attack = now end
        stop_move()
        return
    end

    -- Something started attacking us while we were still heading out / pulling: deal with it first.
    if claim == 'free' and (state == 'approach' or state == 'pull') then
        local t2, c2 = pick_target()
        if c2 == 'ours' and t2 ~= tgt then
            stop_move(); tgt = t2; face_next = 0; set_state('fight'); return
        end
    end

    if state == 'approach' then
        if (need_rest or waiting) and claim == 'free' then      -- HP/MP dipped before we pulled: back off and rest
            stop_move(); tgt = nil; set_state('idle'); return
        end
        if d <= cfg.pull_range then
            if following then stop_move(); return end   -- let the run actually stop before casting
            set_target(tgt)
            cmd(cfg.pull_mode == 2 and '/ra <t>' or cfg.pull_cmd)
            pulls = pulls + 1
            set_state('pull')
        else
            move_to(tgt)
        end

    elseif state == 'pull' then
        if claim == 'ours' or ent:GetStatus(tgt) == 1 then
            face_next = 0                          -- face it as soon as the fight starts
            set_state('fight')
        elseif now - t_state > cfg.pull_wait then
            if pulls >= cfg.max_pulls then abandon() else set_state('approach') end
        end

    elseif state == 'fight' then
        if claim == 'free' and mystat ~= 1 and (need_rest or waiting) then   -- melee mode: HP dipped on the way in
            stop_move(); tgt = nil; set_state('idle'); return
        end
        -- Melee mode: run up first, then engage (don't engage from across the room).
        if mystat ~= 1 and now - last_attack > 2 and d <= cfg.melee_range + 2 then
            set_target(tgt)
            cmd('/attack <t>')
            last_attack = now
        end

        if following then
            if d <= cfg.melee_range then stop_move() end
        elseif d > cfg.melee_range + 1.5 then
            move_to(tgt)
        elseif mystat == 1 and now >= face_next then
            -- In range but maybe not facing it: a quick auto-run nudge turns us
            -- toward the mob (the tick above stops it again next time round).
            move_to(tgt)
            face_next = now + 4
        end

        -- Weapon skill ------------------------------------------------------------
        use_abilities(now, mystat)

        if cfg.ws_on and mystat == 1 and not following and d <= cfg.melee_range + 1
           and now - last_ability > 1.5
           and pty:GetMemberTP(0) >= cfg.ws_tp
           and ent:GetHPPercent(tgt) >= cfg.ws_min_hp
           and now - last_ws > 3 then
            cmd(cfg.ws_cmd)
            last_ws = now
        end
    end
end

--------------------------------------------------------------------------------
-- UI
--------------------------------------------------------------------------------
local function slider(label, key, lo, hi)
    local v = { cfg[key] }
    if imgui.SliderInt(label, v, lo, hi) then cfg[key] = v[1]; mark_dirty() end
end

local function check(label, key)
    local v = { cfg[key] }
    if imgui.Checkbox(label, v) then cfg[key] = v[1]; mark_dirty() end
    return cfg[key]
end

local function textbox(label, key)
    local v = { cfg[key] }
    if imgui.InputText(label, v, 128) then cfg[key] = v[1]; mark_dirty() end
end

local new_ability = { '' }

local PULL_MODES = {
    { 'Spell / ability', 'Pull from range with a spell or ability' },
    { 'Ranged attack',   'Pull with /ra (needs ranged weapon + ammo)' },
    { 'Melee (run up)',  'No pull: run up and attack. Works for any class' },
}

-- Theme: dark with a teal accent ----------------------------------------------------
local C = {
    accent       = { 0.286, 0.800, 0.757, 1.0 },   -- teal
    accent_dark  = { 0.180, 0.620, 0.600, 1.0 },
    accent_darker= { 0.120, 0.420, 0.410, 1.0 },
    bg_dark      = { 0.047, 0.055, 0.059, 0.97 },
    bg_medium    = { 0.082, 0.094, 0.102, 1.0 },
    bg_light     = { 0.118, 0.137, 0.149, 1.0 },
    bg_lighter   = { 0.161, 0.188, 0.204, 1.0 },
    text         = { 0.840, 0.880, 0.890, 1.0 },
    muted        = { 0.550, 0.620, 0.630, 1.0 },
    border       = { 0.220, 0.280, 0.290, 1.0 },
}
local TINT      = { C.accent[1], C.accent[2], C.accent[3], 0.25 }
local TINT_HI   = { C.accent[1], C.accent[2], C.accent[3], 0.32 }
local CLEAR     = { 0, 0, 0, 0 }

-- Returns how many colours / vars were pushed so they can be popped exactly.
local function push_theme()
    local colors = {
        { ImGuiCol_WindowBg, C.bg_dark },        { ImGuiCol_ChildBg, CLEAR },
        { ImGuiCol_TitleBg, C.bg_medium },       { ImGuiCol_TitleBgActive, C.bg_light },
        { ImGuiCol_TitleBgCollapsed, C.bg_dark },
        { ImGuiCol_FrameBg, C.bg_medium },       { ImGuiCol_FrameBgHovered, C.bg_light },
        { ImGuiCol_FrameBgActive, C.bg_lighter },
        { ImGuiCol_Header, C.bg_light },         { ImGuiCol_HeaderHovered, C.bg_lighter },
        { ImGuiCol_HeaderActive, TINT_HI },
        { ImGuiCol_Border, C.border },           { ImGuiCol_Text, C.text },
        { ImGuiCol_TextDisabled, C.muted },
        { ImGuiCol_Button, C.bg_medium },        { ImGuiCol_ButtonHovered, C.bg_light },
        { ImGuiCol_ButtonActive, C.bg_lighter },
        { ImGuiCol_CheckMark, C.accent },
        { ImGuiCol_SliderGrab, C.accent_dark },  { ImGuiCol_SliderGrabActive, C.accent },
        { ImGuiCol_ScrollbarBg, C.bg_medium },   { ImGuiCol_ScrollbarGrab, C.bg_lighter },
        { ImGuiCol_ScrollbarGrabHovered, C.border }, { ImGuiCol_ScrollbarGrabActive, C.accent_dark },
        { ImGuiCol_Separator, C.border },        { ImGuiCol_PopupBg, C.bg_medium },
        { ImGuiCol_ResizeGrip, C.accent_darker },{ ImGuiCol_ResizeGripHovered, C.accent_dark },
        { ImGuiCol_ResizeGripActive, C.accent },
    }
    local vars = {
        { ImGuiStyleVar_WindowPadding, { 12, 12 } }, { ImGuiStyleVar_FramePadding, { 6, 4 } },
        { ImGuiStyleVar_ItemSpacing, { 8, 7 } },     { ImGuiStyleVar_FrameRounding, 4.0 },
        { ImGuiStyleVar_WindowRounding, 6.0 },       { ImGuiStyleVar_ChildRounding, 4.0 },
        { ImGuiStyleVar_PopupRounding, 4.0 },        { ImGuiStyleVar_ScrollbarRounding, 4.0 },
        { ImGuiStyleVar_GrabRounding, 4.0 },
    }
    for _, p in ipairs(colors) do imgui.PushStyleColor(p[1], p[2]) end
    for _, p in ipairs(vars)   do imgui.PushStyleVar(p[1], p[2]) end
    return #colors, #vars
end

local function heading(t)
    imgui.TextColored(C.accent, t)
    imgui.Separator()
    imgui.Spacing()
end
local function subheading(t) imgui.Spacing(); imgui.TextColored(C.accent_dark, t) end
local function note(t) imgui.TextDisabled(t) end

-- Pages (one per sidebar entry) ------------------------------------------------------
local new_mob = { '' }

local function page_monsters()
    heading('Monsters')
    note('Tick the monsters you want to hunt. Ticked names stay listed even when out of range.')
    imgui.Spacing()

    local seen = {}
    for _, m in ipairs(mobs) do
        seen[m.name] = true
        local c = { cfg.selected[m.name] == true }
        local label = string.format('%s   x%d   (nearest %.1fy)###mob_%s', m.name, m.count, m.nearest, m.name)
        if imgui.Checkbox(label, c) then cfg.selected[m.name] = c[1] or nil; mark_dirty() end
    end

    -- Ticked names that aren't in range right now: keep them visible so they can be unticked.
    local absent = {}
    for name in pairs(cfg.selected) do
        if not seen[name] then absent[#absent + 1] = name end
    end
    table.sort(absent)
    for _, name in ipairs(absent) do
        local c = { true }
        if imgui.Checkbox(name .. '   (not in range)###mob_' .. name, c) then
            cfg.selected[name] = c[1] or nil
            mark_dirty()
        end
    end
    if #mobs == 0 and #absent == 0 then note('Nothing in range and nothing ticked.') end

    imgui.Spacing()
    if #absent + #mobs > 0 and imgui.Button('Clear all ticks') then
        for _, name in ipairs(absent) do cfg.selected[name] = nil end
        for _, m in ipairs(mobs) do cfg.selected[m.name] = nil end
        mark_dirty()
    end

    subheading('Add by name')
    note('Tick a monster before it is in range.')
    imgui.InputText('###newmob', new_mob, 64)
    imgui.SameLine()
    if imgui.Button('Add###addmob') and new_mob[1] ~= '' then
        cfg.selected[new_mob[1]] = true
        new_mob[1] = ''
        mark_dirty()
    end

    imgui.Spacing()
    if anchor_active() then
        note('Hunting around the anchor (see Camp & Home).')
    else
        slider('Scan radius', 'scan_radius', 5, 50)
    end
end

local function page_pull()
    heading('How to pull')
    if imgui.BeginCombo('Pull method', PULL_MODES[cfg.pull_mode][1]) then
        for i, m in ipairs(PULL_MODES) do
            if imgui.Selectable(m[1], cfg.pull_mode == i) then cfg.pull_mode = i; mark_dirty() end
        end
        imgui.EndCombo()
    end
    note(PULL_MODES[cfg.pull_mode][2])
    imgui.Spacing()
    if cfg.pull_mode == 1 then textbox('Pull command', 'pull_cmd') end
    if cfg.pull_mode ~= 3 then slider('Pull from (yalms)', 'pull_range', 5, 20) end
end

local function page_resting()
    heading('Resting')
    slider('Rest below HP%', 'rest_start', 5, 95)
    slider('Rest until HP%', 'rest_stop', 10, 100)
    slider('Wait after standing (sec)', 'stand_delay', 0, 5)
    if check('Also rest on MP', 'use_mp') then
        slider('Rest below MP%', 'mp_start', 0, 95)
        slider('Rest until MP%', 'mp_stop', 10, 100)
    end

    subheading('Healer')
    if check('Wait while a party member is low on MP', 'watch_on') then
        local pty = mm():GetParty()
        local cur = cfg.watch_name ~= '' and cfg.watch_name or '(pick a member)'
        if imgui.BeginCombo('Watch', cur) then
            for j = 1, 5 do
                if pty:GetMemberIsActive(j) ~= 0 then
                    local nm = pty:GetMemberName(j)
                    if imgui.Selectable(nm, nm == cfg.watch_name) then cfg.watch_name = nm; mark_dirty() end
                end
            end
            imgui.EndCombo()
        end
        slider('Wait when their MP% is below', 'watch_mp_start', 0, 90)
        slider('Carry on once their MP% is above', 'watch_mp_stop', 10, 100)
    end
end

local function page_combat()
    heading('Combat')

    imgui.TextColored(C.accent_dark, 'Weapon skill')
    if check('Use weapon skill', 'ws_on') then
        textbox('WS command', 'ws_cmd')
        slider('WS at TP', 'ws_tp', 1000, 3000)
        slider('Skip WS if mob HP% below', 'ws_min_hp', 0, 90)
    end

    subheading('Abilities')
    note('Used while fighting, once off cooldown.')
    local remove
    for idx, e in ipairs(cfg.abilities) do
        local on = { e.on }
        if imgui.Checkbox((e.cmd or '?') .. '###abon' .. idx, on) then e.on = on[1]; mark_dirty() end
        imgui.SameLine()
        if imgui.SmallButton('remove###abrm' .. idx) then remove = idx end
        local dl = { e.delay or 0 }
        if imgui.SliderInt('Random delay up to (s)###abdl' .. idx, dl, 0, 30) then e.delay = dl[1]; mark_dirty() end
        local gp = { e.gap or 0 }
        if imgui.SliderInt('At least this many s apart###abgp' .. idx, gp, 0, 300) then e.gap = gp[1]; mark_dirty() end
    end
    if remove then table.remove(cfg.abilities, remove); mark_dirty() end
    imgui.Spacing()
    imgui.InputText('###abnew', new_ability, 128)
    imgui.SameLine()
    if imgui.Button('Add') and new_ability[1] ~= '' then
        cfg.abilities[#cfg.abilities + 1] = { cmd = new_ability[1], on = true, delay = 5, gap = 0 }
        new_ability[1] = ''
        mark_dirty()
    end
    note('e.g.  /ja "Berserk" <me>   or   /ma "Haste" <me>')
    slider('Pause after any ability (s)', 'ability_gap', 1, 10)
end

local function page_camp()
    heading('Camp & Home')
    check('Camp mode: let someone else pull', 'camp_mode')
    if cfg.camp_mode then note('Never pulls. Fights what the party pulls or what attacks us.') end

    subheading('Home spot')
    if check('Run back to the anchor and hunt around it', 'leash_on') then
        slider('Hunt radius around anchor', 'leash_radius', 5, 60)
        if imgui.Button('Set anchor here') then set_anchor() end
        imgui.SameLine()
        if imgui.Button('Re-detect walking') then cfg.walk_method = 0; ground_b = nil; mark_dirty() end
        if anchor and anchor.zone == my_zone() then
            local me = my_index()
            imgui.Text(string.format('Anchor is %.0f yalms away', me ~= 0 and anchor_dist(me) or 0))
            if os.clock() < anchor_giveup then note('Paused: could not get back to it.') end
        else
            note('No anchor set in this zone.')
        end
    end
end

local CATEGORIES = {
    { 'Monsters',    page_monsters },
    { 'Pull',        page_pull },
    { 'Resting',     page_resting },
    { 'Combat',      page_combat },
    { 'Camp & Home', page_camp },
}
local selected_cat = 1
local SIDEBAR_W = 150

local function draw_sidebar()
    imgui.BeginChild('lg_sidebar', { SIDEBAR_W, 0 }, ImGuiChildFlags_None)
    imgui.PushStyleVar(ImGuiStyleVar_FramePadding, { 10, 8 })
    for i, cat in ipairs(CATEGORIES) do
        if i == selected_cat then
            imgui.PushStyleColor(ImGuiCol_Button, TINT)
            imgui.PushStyleColor(ImGuiCol_ButtonHovered, TINT)
            imgui.PushStyleColor(ImGuiCol_ButtonActive, TINT)
        else
            imgui.PushStyleColor(ImGuiCol_Button, CLEAR)
            imgui.PushStyleColor(ImGuiCol_ButtonHovered, C.bg_light)
            imgui.PushStyleColor(ImGuiCol_ButtonActive, C.bg_lighter)
        end
        local bx, by = imgui.GetCursorScreenPos()
        if imgui.Button(cat[1], { SIDEBAR_W - 16, 32 }) then selected_cat = i end
        if i == selected_cat then   -- accent bar on the left edge
            imgui.GetWindowDrawList():AddRectFilled({ bx, by + 4 }, { bx + 3, by + 28 }, imgui.GetColorU32(C.accent), 1.5)
        end
        imgui.PopStyleColor(3)
    end
    imgui.PopStyleVar()
    imgui.EndChild()
end

local function draw_ui()
    if not ui_open[1] then return end
    local ncol, nvar = push_theme()
    imgui.SetNextWindowSize({ 640, 460 }, ImGuiCond_FirstUseEver)
    if imgui.Begin('LuvlyGrinder v' .. addon.version .. '###LuvlyGrinderCfg', ui_open, ImGuiWindowFlags_NoCollapse) then
        -- Always-visible status strip
        local en = { running }
        if imgui.Checkbox('Enabled', en) then
            if en[1] then running = true else stop_all() end
        end
        imgui.SameLine()
        imgui.TextColored(C.accent, 'State: ' .. state)
        if tgt and alive(tgt) then
            imgui.SameLine()
            imgui.Text(string.format('   Target: %s (%.1fy)', mm():GetEntity():GetName(tgt), dist(tgt)))
        end
        if hold then imgui.TextColored(C.muted, 'Waiting for ' .. cfg.watch_name .. ' to recover MP...') end
        imgui.Separator()
        imgui.Spacing()

        draw_sidebar()
        imgui.SameLine()
        imgui.BeginChild('lg_content', { 0, 0 }, ImGuiChildFlags_None)
        imgui.PushItemWidth(260)
        CATEGORIES[selected_cat][2]()
        imgui.PopItemWidth()
        imgui.EndChild()
    end
    imgui.End()
    imgui.PopStyleColor(ncol)
    imgui.PopStyleVar(nvar)
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------
settings.register('settings', 'lg_settings_update', function(s)
    if s ~= nil then cfg = s end
    settings.save()
end)

ashita.events.register('d3d_present', 'lg_present', function()
    local now = os.clock()
    if now - last_scan > 0.5 and (ui_open[1] or running) then
        last_scan = now
        scan()
    end
    if now - last_tick > 0.25 then
        last_tick = now
        tick()
    end
    draw_ui()
    if dirty_at and now - dirty_at > 1 then   -- save once you stop fiddling
        dirty_at = nil
        settings.save()
    end
end)

ashita.events.register('command', 'lg_command', function(e)
    local args = e.command:args()
    if #args == 0 or args[1]:lower() ~= '/lg' then return end
    e.blocked = true
    local sub = (args[2] or ''):lower()
    if sub == 'start' then
        running = true
    elseif sub == 'stop' then
        stop_all()
    elseif sub == 'anchor' then
        set_anchor()
    elseif sub == 'calibrate' then
        cfg.walk_method = 0; ground_b = nil; mark_dirty()
        say('Will re-detect how to walk home next time.')
    else
        ui_open[1] = not ui_open[1]
    end
end)

ashita.events.register('unload', 'lg_unload', function()
    stop_move()
    settings.save()
end)
