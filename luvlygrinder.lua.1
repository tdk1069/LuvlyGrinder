addon.name    = 'LuvlyGrinder'
addon.author  = 'Brax'
addon.version = '1.4'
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
    home_y      = false,               -- anchor position: all three axes are kept (false = none saved yet)
    home_h      = false,
    ground_axis = 'Y',                 -- second ground axis: Y confirmed in-game ('' = learn it from movement)
    walk_method = 1,                   -- how we steer (1 = known to work; 0 = auto-detect; /lg calibrate resets to 0)
    combat_style = 1,                  -- 1 = melee, 2 = ranged
    ranged_kind = 1,                   -- 1 = ranged attack (/ra), 2 = spell/ability command
    ranged_cmd  = '/ma "Stone" <t>',
    ranged_dist = 12,                  -- stand this far from the mob and shoot/cast
    ranged_delay = 3,                  -- seconds between shots/casts
    ammo_on     = true,                -- re-equip ammo when the slot runs empty (/ra only)
    ammo_name   = '',                  -- blank = the ammo that was equipped before
    route_on    = false,               -- patrol a recorded route instead of hunting mob to mob
    route_name  = '',
    route_radius = 15,                 -- fight monsters this close to us while patrolling
    route_step  = 4,                   -- recording: add a point every this many yalms
    routes      = T{},                 -- list of { name, zone, ending = 'reverse'|'loop', points = { {x, b}, ... } }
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
local anchor   = nil      -- { x, y, h, zone } (loaded from settings below); anchor.z = whichever of y / h is ground
local THREAT_RANGE = 50   -- how far away an attacker can be and still be noticed (entity data goes stale past this)
local hurt_until, last_hpp = 0, 100   -- 'we just lost HP' window, used to spot unseen attackers
local party_idx, my_claim_id = {}, 0  -- party members' entity indices / our claim id (set by party_ids)
-- Ground axes: X plus ONE of Y / Z (the other is height). Guessing wrong makes the bot steer
-- by height, which looks like rapid left/right twitching near a point. So the bot works it out
-- from your own movement (learn_axes), saves it, and until then routes / the anchor wait.
-- Routes and the anchor store all three coordinates, so they stay valid either way.
local ground_b = (cfg.ground_axis == 'Y' or cfg.ground_axis == 'Z') and cfg.ground_axis or nil
local function make_anchor(x, y, h, zone)
    return setmetatable({ x = x, y = y, h = h, zone = zone }, { __index = function(t, k)
        if k == 'z' then return ground_b == 'Z' and rawget(t, 'h') or rawget(t, 'y') end
    end })
end
if cfg.home_zone ~= 0 and cfg.home_y then anchor = make_anchor(cfg.home_x, cfg.home_y, cfg.home_h, cfg.home_zone) end
local old_warn = 0        -- rate limit for route / axis notices
local anchor_giveup = 0   -- os.clock() until which we ignore the anchor (couldn't get back to it)
local ret = { d = nil, t = 0, fails = 0, good = 0, rung = 1, px = 0, pb = 0 }
local ANCHOR_TOL = 5      -- 'close enough' to the anchor, in yalms (rough is fine)
local WP_TOL = 3          -- 'reached' a route point, in yalms
local last_shot = 0       -- ranged mode: time of the last shot/cast
local faced = { idx = nil, t = 0 }   -- last entity we ran toward (running at it turns us to face it)
local rec = nil           -- route recording in progress: { name, pts }
local route_giveup = 0    -- os.clock() until which route patrolling is paused (couldn't walk it)
local ps = { name = nil, idx = 1, dir = 1, best = nil, t_wp = 0, skips = 0 }   -- patrol progress: current point, direction, closest approach, time on this point, consecutive skips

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
    if following and follow_goal == i then faced.idx, faced.t = i, os.clock(); return true end

    af:SetTargetIndex(i)
    af:SetTargetServerId(sid)
    af:SetFollowTargetIndex(i)
    af:SetFollowTargetServerId(sid)
    af:SetIsAutoRunning(1)
    following = true
    follow_goal = i
    faced.idx, faced.t = i, os.clock()
    return true
end

-- Are we (probably) facing entity i? True if we ran toward it a moment ago.
local function is_faced(i, now)
    return faced.idx == i and now - faced.t < 8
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
    return cfg.leash_on and not cfg.route_on and anchor ~= nil and ground_b ~= nil and anchor.zone == my_zone() and os.clock() >= anchor_giveup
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

-- All three raw coordinates (X, Y, Z), and the ground one out of a stored {x, y, h} point.
local function pos3(i)
    local ent = mm():GetEntity()
    return ent:GetLocalPositionX(i), ent:GetLocalPositionY(i), ent:GetLocalPositionZ(i)
end
local function pb(p) if ground_b == 'Z' then return p[3] end return p[2] end

-- Learn which of Y / Z is the ground axis from how YOU move. Running on the ground changes
-- the ground axis a lot and the height axis only a little. (Comparing against other entities'
-- distances proved unreliable: their data goes stale.) Needs ~30 yalms of running that is not
-- exactly along the X axis; recording a route is enough. The result is saved.
local AX = { x = nil, y = nil, h = nil, zone = nil, sy = 0, sh = 0, locked = ground_b ~= nil }
local function learn_axes()
    if AX.locked then return end
    local me = my_index()
    if me == 0 then return end
    local x, y, h = pos3(me)
    local zone = my_zone()
    local px, py, ph, pz = AX.x, AX.y, AX.h, AX.zone
    AX.x, AX.y, AX.h, AX.zone = x, y, h, zone
    if not px or pz ~= zone then return end
    local dx, dy, dh = x - px, y - py, h - ph
    local step = math.sqrt(dx * dx + dy * dy + dh * dh)
    if step < 0.05 or step > 4 then return end          -- standing still, or a jump / teleport
    AX.sy, AX.sh = AX.sy + math.abs(dy), AX.sh + math.abs(dh)
    local hi, lo = math.max(AX.sy, AX.sh), math.min(AX.sy, AX.sh)
    if hi >= 30 and hi >= 3 * lo then
        ground_b = (AX.sy > AX.sh) and 'Y' or 'Z'
        cfg.ground_axis = ground_b
        cfg.walk_method = 0            -- any earlier walking calibration may have used the wrong axis
        AX.locked = true
        mark_dirty()
        say('Learned the ground axes: X + ' .. ground_b .. '. Walking will be re-detected.')
    end
end

-- /lg axes = show what has been learned;  /lg axes reset = learn again.
local function check_axes(reset)
    if reset then
        ground_b, cfg.ground_axis, cfg.walk_method = nil, '', 0
        AX.locked, AX.sy, AX.sh, AX.x = false, 0, 0, nil
        mark_dirty()
        say('Axis learning restarted. Run around for about 30 yalms (not only along one straight line) and I will say when I have it.')
        return
    end
    say(string.format('Ground axis: %s.  Movement seen: Y %.0f, Z %.0f yalms.',
        ground_b and ('X + ' .. ground_b) or 'not learned yet', AX.sy, AX.sh))
end

local function set_anchor()
    local me = my_index()
    if me == 0 then return end
    local x, y, h = pos3(me)
    anchor = make_anchor(x, y, h, my_zone())
    cfg.home_x, cfg.home_y, cfg.home_h, cfg.home_zone = x, y, h, anchor.zone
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

-- Routes: record points as you walk, patrol them later --------------------------------
local function find_route(name)
    for _, r in ipairs(cfg.routes) do
        if r.name == name then return r end
    end
    return nil
end

local function active_route()
    if not cfg.route_on or os.clock() < route_giveup then return nil end
    if ground_b == nil then
        if os.clock() - old_warn > 30 then
            old_warn = os.clock()
            say('Still learning the ground axes: run around for ~30 yalms (not only in a straight line along one axis), or record a route.')
        end
        return nil
    end
    local r = find_route(cfg.route_name)
    if r and r.points and #r.points >= 1 and r.zone == my_zone() then
        if not r.points[1][3] then
            if os.clock() - old_warn > 30 then
                old_warn = os.clock()
                say('Route "' .. r.name .. '" uses the old format. Please record it again.')
            end
            return nil
        end
        return r
    end
    return nil
end

local function rec_point()
    local me = my_index()
    if not rec or me == 0 then return end
    local x, y, h = pos3(me)
    rec.pts[#rec.pts + 1] = { x, y, h }
end

local function rec_start(name)
    if running then stop_all() end
    name = (name or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if name == '' then name = 'Route ' .. (#cfg.routes + 1) end
    rec = { name = name, pts = {} }
    rec_point()
    say('Recording "' .. name .. '". Walk the route, then press Stop & save.')
end

local function rec_tick()   -- called a few times a second
    if not rec then return end
    local me = my_index()
    if me == 0 then return end
    local x, y, h = pos3(me)
    local last = rec.pts[#rec.pts]
    if not last then rec.pts[1] = { x, y, h }; return end
    local dx, dy, dh = x - last[1], y - last[2], h - last[3]     -- axis-independent distance
    if dx * dx + dy * dy + dh * dh >= cfg.route_step * cfg.route_step then rec.pts[#rec.pts + 1] = { x, y, h } end
end

local function rec_stop(save)
    if not rec then return end
    local r = rec
    rec = nil
    if not save then say('Recording discarded.'); return end
    if #r.pts < 2 then say('A route needs at least 2 points. Discarded.'); return end
    local entry = { name = r.name, zone = my_zone(), ending = 'reverse', points = r.pts }
    local at
    for i, e in ipairs(cfg.routes) do if e.name == r.name then at = i end end
    if at then entry.ending = cfg.routes[at].ending or 'reverse'; cfg.routes[at] = entry
    else cfg.routes[#cfg.routes + 1] = entry end
    cfg.route_name = r.name
    mark_dirty()
    say(string.format('Saved route "%s" (%d points).', r.name, #r.pts))
end

local function advance_route(r)
    local n = #r.points
    if n <= 1 then ps.idx = 1; return end
    if r.ending == 'loop' then
        ps.idx = ps.idx % n + 1                -- after the last point, straight back to the first
    else                                       -- 'reverse': run it backwards at either end
        local nxt = ps.idx + ps.dir
        if nxt > n then ps.dir = -1; nxt = n - 1
        elseif nxt < 1 then ps.dir = 1; nxt = 2 end
        ps.idx = nxt
    end
end

local function begin_patrol(r, me)
    local cx, cb = hpos(me)
    local best, bd
    for i, p in ipairs(r.points) do
        local d = math.sqrt((p[1] - cx) ^ 2 + (pb(p) - cb) ^ 2)
        if not bd or d < bd then best, bd = i, d end
    end
    if ps.name ~= r.name or not r.points[ps.idx] then
        ps.name, ps.idx, ps.dir = r.name, best, 1          -- fresh start: nearest point
    else
        -- resuming after a fight: carry on to the point we were heading for,
        -- unless the fight left us much closer to a different one
        local p = r.points[ps.idx]
        local d = math.sqrt((p[1] - cx) ^ 2 + (pb(p) - cb) ^ 2)
        if d > bd + 25 then ps.idx = best end
    end
    ps.best, ps.t_wp, ps.skips = nil, os.clock(), 0
    ret = { d = nil, t = os.clock(), fails = 0, good = 0, rung = 1, px = 0, pb = 0 }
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

local function find_landmark(tx, tb)
    local ent, best, bd = mm():GetEntity(), nil, nil
    for i = 1, 0x3FF do
        local f = ent:GetSpawnFlags(i)
        if bit.band(f, 0x2) ~= 0 and bit.band(f, 0x10) == 0 then
            local n = ent:GetName(i)
            local ok, rf = pcall(function() return ent:GetRenderFlags0(i) end)
            local visible = not (ok and type(rf) == 'number' and bit.band(rf, 0x200) == 0)
            if n and n ~= '' and visible then
                local x, b = hpos(i)
                local d = math.sqrt((x - tx) ^ 2 + (b - tb) ^ 2)
                if d <= 20 and (not bd or d < bd) then best, bd = i, d end
            end
        end
    end
    return best
end

-- Drive toward the map point (tx, tb) with the given method; false if it can't be used.
local function drive_to_point(rung, me, tx, tb)
    local ent, af = mm():GetEntity(), mm():GetAutoFollow()
    if af == nil then return false end

    if rung == LAST_RUNG then
        if not ret.lm then ret.lm = find_landmark(tx, tb) end
        if not ret.lm then return false end
        return move_to(ret.lm)
    end

    local mx, mb = hpos(me)
    local dx, db = tx - mx, tb - mb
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

-- One step of walking to (tx, tb). Returns 'moving', or 'failed' plus a message.
-- Uses `ret` for progress sampling and method calibration; set `ret.d = nil` whenever
-- the destination changes so the progress check starts afresh.
local function walk_step(tx, tb, me, now)
    local calibrating = cfg.walk_method == 0
    local function next_rung()
        stop_move()
        ret.rung, ret.good, ret.d, ret.t, ret.lm = ret.rung + 1, 0, nil, now, nil
        return ret.rung > LAST_RUNG
    end
    local NOWAY = "None of the ways to walk there worked."

    -- How are we doing? While calibrating, we need the movement to head for the target (that is
    -- how a wrong method is told from a right one). Once a method is known, only "are we moving at
    -- all" matters: the game turns in arcs and slides along walls, so a straight-line test gives
    -- false alarms there.
    local cx, cb = hpos(me)
    if ret.lx then ret.path = (ret.path or 0) + math.sqrt((cx - ret.lx) ^ 2 + (cb - ret.lb) ^ 2) end
    ret.lx, ret.lb = cx, cb
    if ret.d == nil then
        ret.d, ret.t, ret.px, ret.pb, ret.path = 0, now, cx, cb, 0
    elseif now - ret.t >= 1.5 then
        local mvx, mvb = cx - ret.px, cb - ret.pb
        local mv = math.sqrt(mvx * mvx + mvb * mvb)
        local gx, gb = tx - ret.px, tb - ret.pb
        local gl = math.sqrt(gx * gx + gb * gb)
        local ok
        if calibrating then
            ok = gl < 2 or (mv >= 2 and (mvx * gx + mvb * gb) / (mv * gl) >= 0.9)
        else
            ok = gl < 2 or (ret.path or 0) >= 3
        end
        if ok then
            ret.fails = 0
            ret.good = ret.good + 1
            if calibrating and ret.good >= 2 then
                cfg.walk_method = ret.rung
                mark_dirty()
                say('Found a way to walk (method ' .. ret.rung .. '); remembered.')
            end
        elseif calibrating then
            if next_rung() then return 'failed', NOWAY, 'nomethod' end
        else
            ret.fails = ret.fails + 1
            if ret.fails >= 3 then return 'failed', "Can't get there (blocked?).", 'blocked' end
        end
        ret.d, ret.t, ret.px, ret.pb, ret.path = 0, now, cx, cb, 0
    end

    local rung = calibrating and ret.rung or cfg.walk_method
    if not drive_to_point(rung, me, tx, tb) then
        if calibrating then
            if next_rung() then return 'failed', NOWAY, 'nomethod' end
        else
            return 'failed', 'That way of walking stopped working (try /lg calibrate).', 'nomethod'
        end
    end
    return 'moving'
end

--------------------------------------------------------------------------------
-- Scanning
--------------------------------------------------------------------------------
local scan_cache, scan_at = nil, 0
local function scan()
    if scan_cache and os.clock() - scan_at < 0.1 then return scan_cache end
    local ent, ids = mm():GetEntity(), party_ids()
    local use_anchor = anchor_active()
    local reach = (cfg.route_on and active_route()) and cfg.route_radius or cfg.scan_radius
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
                    inside = d <= reach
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

local function use_abilities(now, engaged)
    if not engaged or following then return end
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
-- Ammo: re-equip when the ammo slot runs empty (ranged attack /ra only)
--------------------------------------------------------------------------------
local AMMO_SLOT = 3
local EQUIP_CONTAINERS = { 0, 8, 10, 11, 12, 13, 14, 15, 16 }   -- inventory + wardrobes
local ammo = { id = nil, name = nil, last = 0, tries = 0 }

local function item_name(id)
    local ok, it = pcall(function() return AshitaCore:GetResourceManager():GetItemById(id) end)
    if ok and it and it.Name then
        local n = it.Name[1]
        if type(n) == 'string' and n ~= '' then return n end
    end
    return nil
end

local function item_id_by_name(name)
    local res = AshitaCore:GetResourceManager()
    for lang = 0, 2 do
        local ok, it = pcall(function() return res:GetItemByName(name, lang) end)
        if ok and it and it.Id then return it.Id end
    end
    return nil
end

-- Item id and count in the ammo slot, or nil when it is empty.
local function equipped_ammo()
    local inv = mm():GetInventory()
    local e = inv:GetEquippedItem(AMMO_SLOT)
    if not e or not e.Index then return nil end
    local idx = bit.band(e.Index, 0x00FF)
    if idx == 0 then return nil end
    local container = bit.rshift(bit.band(e.Index, 0xFF00), 8)
    local item = inv:GetContainerItem(container, idx)
    if item and item.Id and item.Id > 0 and item.Id ~= 65535 then return item.Id, item.Count or 0 end
    return nil
end

-- How many of an item we carry where /equip can reach it.
local function count_item(id)
    local inv, total = mm():GetInventory(), 0
    for _, c in ipairs(EQUIP_CONTAINERS) do
        for i = 1, (inv:GetContainerCountMax(c) or 0) do
            local it = inv:GetContainerItem(c, i)
            if it and it.Id == id then total = total + (it.Count or 1) end
        end
    end
    return total
end

-- True when we can shoot now; otherwise sorts out the ammo (equip more, or stop when none left).
local function ensure_ammo(now)
    if cfg.ranged_kind ~= 1 or not cfg.ammo_on then return true end
    local id = equipped_ammo()
    if id then
        if id ~= ammo.id then ammo.id, ammo.name = id, item_name(id) end
        ammo.tries = 0
        return true
    end
    -- the slot is empty: work out what should go in it
    local name, want = cfg.ammo_name, nil
    if name ~= '' then want = item_id_by_name(name) else name, want = ammo.name, ammo.id end
    if not name or not want then
        if now - ammo.last > 10 then
            ammo.last = now
            say('No ammo equipped. Equip some, or type its name on the Attack page.')
        end
        return false
    end
    if count_item(want) == 0 then
        say('Out of ' .. name .. '. Stopping.')
        stop_all()
        return false
    end
    if now - ammo.last >= 3 then
        ammo.last = now
        ammo.tries = ammo.tries + 1
        if ammo.tries > 4 then
            say("Couldn't equip " .. name .. '. Stopping.')
            stop_all()
            return false
        end
        cmd('/equip ammo "' .. name .. '"')
    end
    return false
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

        local st, msg = walk_step(anchor.x, anchor.z, me, now)
        if st == 'failed' then giveup(msg) end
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
            if cfg.pull_mode == 3 or tclaim == 'ours' or cfg.combat_style == 2 then
                face_next = 0
                set_state('fight')
            else
                set_state('approach')
            end
            return
        end

        -- Nothing to hunt right now: walk the route, if one is set.
        local r = active_route()
        if r then
            if mystat == 1 then                -- still flagged as engaged after a kill
                if now - last_attack > 1 then cmd('/attack off'); last_attack = now end
                return
            end
            begin_patrol(r, me)
            set_state('patrol')
        end
        return
    end

    -- Patrolling a route: walk the points, break off for anything worth fighting ------------
    if state == 'patrol' then
        local r = active_route()
        if not r or pick_target() or need_rest or waiting then
            set_state('idle')                  -- idle decides: fight, rest, or carry on later
            return
        end
        local p = r.points[ps.idx]
        local cx, cb = hpos(me)
        local d = math.sqrt((p[1] - cx) ^ 2 + (pb(p) - cb) ^ 2)

        -- Reached it: close enough, or we ran past it (the game turns in arcs, so with a tight
        -- tolerance we could otherwise circle around a point we overshot).
        local reached = d <= WP_TOL
        if not reached then
            if not ps.best or d < ps.best then ps.best = d
            elseif ps.best <= 8 and d > ps.best + 1.0 then reached = true end
        end
        local function next_point()
            advance_route(r)
            ps.best, ps.t_wp = nil, now
            ret.d, ret.lm, ret.fails = nil, nil, 0
            return r.points[ps.idx]
        end
        -- A point we cannot get to (blocked, or inside something): skip a few, then pause the route.
        local function skip_point(why)
            ps.skips = ps.skips + 1
            if ps.skips > 3 then
                route_giveup = now + 60
                stop_move()
                say(why .. ' Pausing the route for a minute.')
                set_state('idle')
                return false
            end
            say(why .. ' Skipping to the next point.')
            return next_point()
        end

        if reached then
            if #r.points <= 1 then stop_move(); return end     -- a single point is just a spot to wait at
            ps.skips = 0
            p = next_point()
            for _ = 1, 4 do      -- closely spaced points: don't aim at one we are already standing on
                if math.sqrt((p[1] - cx) ^ 2 + (pb(p) - cb) ^ 2) > WP_TOL then break end
                p = next_point()
            end
        elseif now - ps.t_wp > 25 then
            p = skip_point("Can't reach this point.")
            if not p then return end
        end

        local st, msg, kind = walk_step(p[1], pb(p), me, now)
        if st == 'failed' then
            if kind == 'blocked' then
                if not skip_point(msg) then return end
            else
                route_giveup = now + 60
                stop_move()
                say(msg .. ' Pausing the route for a minute.')
                set_state('idle')
            end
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
            if not is_faced(tgt, now) then              -- spells/ranged need us facing it ("Unable to see" otherwise)
                move_to(tgt)                            -- a brief run toward it turns us; the next tick stops again
                return
            end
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
        -- Ranged style: close to shooting distance, then shoot or cast on repeat. Never melee.
        if cfg.combat_style == 2 then
            if following then
                if d <= cfg.ranged_dist then stop_move() end
            elseif d > cfg.ranged_dist + 3 then
                move_to(tgt)
            end
            if not following and d <= cfg.ranged_dist + 3 and not is_faced(tgt, now) then
                move_to(tgt)                            -- turn to face it before shooting/casting
                return
            end
            use_abilities(now, true)
            if not following and d <= cfg.ranged_dist + 3
               and now - last_shot >= cfg.ranged_delay and now - last_ability > 1.5 then
                local c = cfg.ranged_kind == 1 and '/ra <t>' or cfg.ranged_cmd
                if ensure_ammo(now) and (cfg.ranged_kind == 1 or ability_ready(c)) then
                    set_target(tgt)
                    cmd(c)
                    last_shot = now
                end
            end
            return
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
        use_abilities(now, mystat == 1 or cfg.combat_style == 2)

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
    elseif cfg.route_on then
        note('Hunting along the route (see Routes).')
    else
        slider('Scan radius', 'scan_radius', 5, 50)
    end
end

local STYLES = { 'Melee', 'Ranged' }
local RANGED_KINDS = { 'Ranged attack (/ra)', 'Spell / ability' }

local function page_attack()
    heading('Attack')
    if imgui.BeginCombo('Fighting style', STYLES[cfg.combat_style]) then
        for i, nm in ipairs(STYLES) do
            if imgui.Selectable(nm, cfg.combat_style == i) then cfg.combat_style = i; mark_dirty() end
        end
        imgui.EndCombo()
    end
    imgui.Spacing()

    if cfg.combat_style == 2 then
        note('Shoots or casts from a distance and never melees.')
        imgui.Spacing()
        if imgui.BeginCombo('Attack with', RANGED_KINDS[cfg.ranged_kind]) then
            for i, nm in ipairs(RANGED_KINDS) do
                if imgui.Selectable(nm, cfg.ranged_kind == i) then cfg.ranged_kind = i; mark_dirty() end
            end
            imgui.EndCombo()
        end
        if cfg.ranged_kind == 2 then textbox('Command', 'ranged_cmd') end
        slider('Attack from (yalms)', 'ranged_dist', 5, 24)
        slider('Seconds between attacks', 'ranged_delay', 1, 10)
        if cfg.ranged_kind == 1 then
            subheading('Ammo')
            if check('Re-equip ammo when it runs out', 'ammo_on') then
                textbox('Ammo to equip', 'ammo_name')
                note('Blank = the same ammo that was equipped before.')
                local ok, id, count = pcall(equipped_ammo)
                if ok and id then
                    imgui.Text(string.format('Equipped: %s x%d', item_name(id) or ('#' .. id), count or 0))
                else
                    note('No ammo equipped right now.')
                end
            end
        end
    else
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
        if imgui.Button('Re-detect walking') then cfg.walk_method = 0; mark_dirty() end
        if anchor and anchor.zone == my_zone() then
            local me = my_index()
            imgui.Text(string.format('Anchor is %.0f yalms away', me ~= 0 and anchor_dist(me) or 0))
            if os.clock() < anchor_giveup then note('Paused: could not get back to it.') end
        else
            note('No anchor set in this zone.')
        end
    end
end

local new_route = { '' }
local END_LABELS = { reverse = 'Run it backwards', loop = 'Loop (last point to first)' }

local function page_routes()
    heading('Routes')
    if rec then
        imgui.TextColored(C.accent, string.format('Recording "%s"  -  %d points', rec.name, #rec.pts))
        note('Walk the route yourself. A point is added every few yalms.')
        imgui.Spacing()
        if imgui.Button('Add point here') then rec_point() end
        imgui.SameLine()
        if imgui.Button('Stop & save') then rec_stop(true) end
        imgui.SameLine()
        if imgui.Button('Cancel') then rec_stop(false) end
        return
    end

    if ground_b == nil then
        imgui.TextColored(C.accent, 'Learning ground axes: run ~30 yalms (record a route, or just run around).')
    end
    note('Patrol a recorded route and fight what you meet, instead of hunting mob to mob.')
    imgui.Spacing()
    check('Follow a route', 'route_on')
    if cfg.route_on then note('While on, the route replaces the home spot.') end

    local cur = cfg.route_name ~= '' and cfg.route_name or '(none)'
    if imgui.BeginCombo('Route', cur) then
        for _, r in ipairs(cfg.routes) do
            if imgui.Selectable(string.format('%s  (%d points)###rt_%s', r.name, #r.points, r.name), r.name == cfg.route_name) then
                cfg.route_name = r.name
                mark_dirty()
            end
        end
        imgui.EndCombo()
    end

    local r = find_route(cfg.route_name)
    if r then
        local e = r.ending or 'reverse'
        if imgui.BeginCombo('At the end', END_LABELS[e]) then
            for _, k in ipairs({ 'reverse', 'loop' }) do
                if imgui.Selectable(END_LABELS[k], e == k) then r.ending = k; mark_dirty() end
            end
            imgui.EndCombo()
        end
        if r.zone ~= my_zone() then note('This route was recorded in another zone.') end
        if imgui.Button('Delete route') then
            for i, x in ipairs(cfg.routes) do if x == r then table.remove(cfg.routes, i) break end end
            cfg.route_name = ''
            mark_dirty()
        end
    end
    imgui.Spacing()
    slider('Fight monsters within (yalms)', 'route_radius', 5, 40)

    subheading('Record a new route')
    note('Stand where it starts, press Start, then walk the route.')
    imgui.InputText('Name###rtname', new_route, 48)
    imgui.SameLine()
    if imgui.Button('Start recording') then rec_start(new_route[1]); new_route[1] = '' end
    slider('Add a point every (yalms)', 'route_step', 2, 12)
    if state == 'patrol' and ps.idx then note('Heading for point ' .. ps.idx .. ' of the route.') end
end

local CATEGORIES = {
    { 'Monsters',    page_monsters },
    { 'Attack',      page_attack },
    { 'Resting',     page_resting },
    { 'Combat',      page_combat },
    { 'Camp & Home', page_camp },
    { 'Routes',      page_routes },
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
            if en[1] then
                if rec then say('Finish or cancel the route recording first.') else running = true end
            else
                stop_all()
            end
        end
        imgui.SameLine()
        imgui.TextColored(C.accent, 'State: ' .. state)
        if tgt and alive(tgt) then
            imgui.SameLine()
            imgui.Text(string.format('   Target: %s (%.1fy)', mm():GetEntity():GetName(tgt), dist(tgt)))
        end
        if hold then imgui.TextColored(C.muted, 'Waiting for ' .. cfg.watch_name .. ' to recover MP...') end
        if rec then imgui.TextColored(C.accent, string.format('Recording route "%s" (%d points)', rec.name, #rec.pts)) end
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
        pcall(learn_axes)
        tick()
        rec_tick()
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
        if rec then say('Finish or cancel the route recording first.') else running = true end
    elseif sub == 'stop' then
        stop_all()
    elseif sub == 'anchor' then
        set_anchor()
    elseif sub == 'route' then
        local act = (args[3] or ''):lower()
        if act == 'rec' or act == 'record' then
            local parts = {}
            for i = 4, #args do parts[#parts + 1] = args[i] end
            rec_start(table.concat(parts, ' '))
        elseif act == 'point' then rec_point()
        elseif act == 'stop' or act == 'save' then rec_stop(true)
        elseif act == 'cancel' then rec_stop(false)
        else say('/lg route rec <name> | point | stop | cancel') end
    elseif sub == 'axes' then
        check_axes((args[3] or ''):lower() == 'reset')
    elseif sub == 'calibrate' then
        cfg.walk_method = 0; mark_dirty()
        say('Will re-detect how to walk home next time.')
    else
        ui_open[1] = not ui_open[1]
    end
end)

ashita.events.register('unload', 'lg_unload', function()
    stop_move()
    settings.save()
end)
