addon.name    = 'LuvlyGrinder'
addon.author  = 'Brax'
addon.version = '2.3'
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
    pull_stay   = false,               -- modes 1/2: stay where we pulled from and let the mob come to us
    pull_stay_max = 10,                -- ...but go to it if it hasn't arrived after this many seconds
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
    combat_style = 1,                  -- 1 = melee, 2 = ranged, 3 = pet only (the pet does the fighting)
    pet_dist    = 15,                  -- pet only: stop this far from the mob and send the pet in
    ranged_kind = 1,                   -- 1 = ranged attack (/ra), 2 = spell/ability command
    ranged_cmd  = '/ma "Stone" <t>',
    ranged_dist = 12,                  -- stand this far from the mob and shoot/cast
    ranged_delay = 3,                  -- seconds between shots/casts
    ammo_on     = true,                -- re-equip ammo when the slot runs empty (/ra shots and /ra pulls)
    ammo_name   = '',                  -- blank = the ammo that was equipped before
    ammo_last   = '',                  -- the last ammo we saw equipped (kept across reloads)
    route_on    = false,               -- patrol a recorded route instead of hunting mob to mob
    route_name  = '',
    wait_on     = false,               -- routes: after some passes with no kill, sit and let mobs respawn
    wait_passes = 3,                   -- empty passes (a pass = once along the route, or one lap of a loop)
    wait_secs   = 90,                  -- wait at least this long
    wait_full   = true,                -- ...and until HP / MP are full
    route_radius = 15,                 -- fight monsters this close to us while patrolling
    route_step  = 4,                   -- recording: add a point every this many yalms
    routes      = T{},                 -- list of { name, zone, ending = 'reverse'|'loop', points = { {x, b}, ... } }
    compact     = false,               -- small status window instead of the full settings window
    alpha       = 0.97,                -- window background opacity (both windows)
    rest_skip_dot = false,             -- don't rest for HP while a damage-over-time effect is on us
    care_on     = false,               -- cast a cure (and keep Protect / Shell up) before sitting down to rest
    care_cmd    = '/ma "Cure" <me>',
    care_to     = 80,                  -- keep curing until HP is at least this %
    care_casts  = 3,                   -- at most this many cures per rest
    care_min_mp = 30,                  -- only cast with at least this MP%
    prot_on     = false,
    prot_cmd    = '/ma "Protect" <me>',
    shell_on    = false,
    shell_cmd   = '/ma "Shell" <me>',
    pet_on      = false,               -- pet support (Summoner / Beastmaster / Puppetmaster)
    pet_job     = 0,                   -- 0 = from my job, else 15 = SMN, 9 = BST, 18 = PUP
    pet_summon  = true,                -- summon / call / activate a pet when there is none
    pet_required = true,               -- don't hunt until the pet is out
    pet_attack  = true,                -- send the pet in when the fight starts
    pet_cast_wait = 6,                 -- seconds to wait after a summon before trying again
    pet_heal_on = true,                -- BST Reward / PUP Repair
    pet_heal_hp = 50,                  -- heal the pet below this HP%
    smn_avatar  = 'Carbuncle',
    smn_custom  = '',                  -- full command that replaces the avatar choice, e.g. /ma "Ifrit" <me>
    smn_summon_mp = 40,                -- only summon with at least this MP%
    smn_release_rest = true,           -- send the avatar away before resting on MP
    smn_release_hp = 0,                -- release a hurt avatar below this HP% (0 = never)
    bst_jug     = '',                  -- jug to use for Call Beast (goes in the ammo slot)
    bst_food    = '',                  -- pet food for Reward (goes in the ammo slot)
    pup_oil     = '',                  -- automaton oil for Repair (goes in the ammo slot)
    camp_mode   = false,               -- don't pull: stay at camp, fight what the party pulls or what attacks us
    watch_on    = false,               -- wait while a watched party member (the healer) is low on MP
    watch_name  = '',
    watch_mp_start = 20,               -- start waiting when their MP% drops below this
    watch_mp_stop  = 60,               -- carry on once they are back above this
    tank_on     = false,               -- tank mode: hold hate, pick up loose mobs, defensive cooldowns, self cure, buffs
    tank_hate   = T{},                 -- list of { cmd, on, grab } enmity tools (grab = also used on loose mobs)
    tank_low    = T{},                 -- list of { cmd, on, hp } cures / defensive abilities, used below hp %
    tank_buffs  = T{},                 -- list of { cmd, on, buff } kept up while the status effect `buff` is missing
    tank_hate_lost_only = false,       -- only use hate tools when the mob is not attacking us
    tank_grab   = true,                -- pull mobs that are attacking a party member onto us
    tank_grab_range = 17,              -- ...when they are this close (Provoke reaches about 17.8)
    tank_buff_idle = true,
    tank_hold   = false,               -- hold my spot: don't chase mobs, bring them in with hate tools
    tank_hold_chase = 20,              -- ...but go to a mob that hits us from out of reach for this long (0 = never)             -- keep the buffs up between fights too
    tank_min_mp = 10,                  -- tank spells (/ma) need at least this MP%
    tank_gap    = 2,                   -- seconds between tank actions
    tank_cast_hold = 3,                -- hold still this long after a tank spell so it isn't interrupted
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
local ps = { name = nil, idx = 1, dir = 1, best = nil, t_wp = 0, skips = 0, passes = 0, resp_t0 = 0 }   -- patrol progress: current point, direction, closest approach, time on this point, consecutive skips

local state    = 'idle'   -- idle | return | rest | stand | approach | pull | fight
local tgt      = nil      -- current target index
local t_state  = 0
local pulls    = 0
local following = false
local follow_goal = nil
local last_scan, last_tick, last_attack, last_ws = 0, 0, 0, 0
-- What we're doing, read from the game's action packets (see the packet events at the bottom):
--   until_t        don't move before this: a spell / ranged shot / item is going (moving interrupts it)
--   hit_t, hit_d   when our last melee swing went off, and how far the mob was (that is our reach on it)
--   hit_idx        which mob that swing was on
--   face           next time we may nudge toward the mob to face it;  nudge = a nudge run is going
local act = { until_t = 0, hit_t = 0, hit_d = nil, hit_idx = nil, face = 0, nudge = false, wait_idx = nil, wait_t = 0, wait_d = 99, wait_move = 0 }
local turn_t = 0         -- when we last started a short run just to turn toward a mob before pulling
local TURN_HOLD = 0.8    -- keep that run going this long (seconds) so the turn can finish
local stats = { kills = 0, secs = 0, last = nil }   -- session stats for the compact window
local reset_pos = false  -- move the window to 0,0 on the next frame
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

-- The player's own pet (avatar / jug pet / automaton): index, name, HP%. nil when there is none.
local function pet_info()
    local me = mm():GetParty():GetMemberTargetIndex(0)
    if me == 0 then return nil end
    local ent = mm():GetEntity()
    local ok, pi = pcall(function() return ent:GetPetTargetIndex(me) end)
    if not ok or type(pi) ~= 'number' or pi <= 0 then return nil end
    local nm = ent:GetName(pi)
    if not nm or nm == '' then return nil end
    if ent:GetHPPercent(pi) <= 0 or ent:GetStatus(pi) >= 2 then return nil end
    return pi, nm, ent:GetHPPercent(pi)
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
    -- our own pet: mobs it claims or targets count as ours
    local pi = pet_info()
    if pi then
        ids[bit.band(mm():GetEntity():GetServerId(pi), 0xFFFF)] = true
        party_idx[pi] = true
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
local function spot_dist(p, i)
    local x, b = hpos(i)
    local dx, dz = x - p.x, b - p.z
    return math.sqrt(dx * dx + dz * dz)
end
local function anchor_dist(i)
    if not anchor then return nil end
    return spot_dist(anchor, i)
end

-- Tank "hold my spot": stand still in fights and let the mobs come (so the damage dealers can stay back).
-- The spot is the anchor when that is in use, else where the bot was started (or "Hold here").
local hs = { spot = nil, TOL = 3 }   -- TOL: walk back to the spot when further than this (yalms)
hs.dist = spot_dist
function hs.on() return cfg.tank_on and cfg.tank_hold and cfg.combat_style ~= 3 end
function hs.set()
    local me = my_index()
    if me == 0 then return end
    local x, y, h = pos3(me)
    hs.spot = make_anchor(x, y, h, my_zone())
end
function hs.home()
    if not hs.on() or ground_b == nil or os.clock() < anchor_giveup then return nil end
    if anchor_active() then return anchor end
    if hs.spot and hs.spot.zone == my_zone() then return hs.spot end
    return nil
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
        if ps.idx == n then ps.passes = ps.passes + 1 end     -- a lap is done
        ps.idx = ps.idx % n + 1                -- after the last point, straight back to the first
    else                                       -- 'reverse': run it backwards at either end
        local nxt = ps.idx + ps.dir
        if nxt > n then ps.dir = -1; nxt = n - 1; ps.passes = ps.passes + 1
        elseif nxt < 1 then ps.dir = 1; nxt = 2; ps.passes = ps.passes + 1 end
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
        ps.name, ps.idx, ps.dir, ps.passes = r.name, best, 1, 0   -- fresh start: nearest point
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
    local own_pet = pet_info() or 0
    local use_anchor = anchor_active()
    local reach = (cfg.route_on and active_route()) and cfg.route_radius or cfg.scan_radius
    local groups, cands = {}, {}
    for i = 1, 0x3FF do
        if i ~= own_pet and bit.band(ent:GetSpawnFlags(i), 0x10) ~= 0 and alive(i) then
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
        -- Free mobs: ticked, not in camp mode, and when holding a spot only ones we can pull from here
        local wanted = c.claim == 'ours' or (cfg.selected[c.name] and not cfg.camp_mode
            and (not hs.on() or (cfg.pull_mode ~= 3 and c.d <= cfg.pull_range)))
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

-- Do we shoot with /ra? (Ranged style with ranged attacks, or the melee style's Ranged attack pull.)
local function uses_ra()
    return (cfg.combat_style == 2 and cfg.ranged_kind == 1) or (cfg.combat_style == 1 and cfg.pull_mode == 2)
end

-- True when we can shoot now; otherwise sorts out the ammo (equip more, or stop when none left).
local function ensure_ammo(now)
    if not uses_ra() or not cfg.ammo_on then return true end
    local id = equipped_ammo()
    if id then
        if id ~= ammo.id then
            ammo.id, ammo.name = id, item_name(id)
            if ammo.name and ammo.name ~= cfg.ammo_last then cfg.ammo_last = ammo.name; mark_dirty() end
        end
        ammo.tries = 0
        return true
    end
    -- the slot is empty: work out what should go in it
    local name, want = cfg.ammo_name, nil
    if name == '' then name = ammo.name or cfg.ammo_last end      -- blank: the same ammo as before
    if name and name ~= '' then want = ammo.name == name and ammo.id or item_id_by_name(name) end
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
-- Pets: Summoner (avatar), Beastmaster (jug pet), Puppetmaster (automaton)
--------------------------------------------------------------------------------
local PET_JOBS = { [9] = 'Beastmaster', [15] = 'Summoner', [18] = 'Puppetmaster' }
local PET_JOB_CHOICES = { { 0, 'Auto (from my job)' }, { 15, 'Summoner' }, { 9, 'Beastmaster' }, { 18, 'Puppetmaster' } }
local AVATARS = { 'Carbuncle', 'Ifrit', 'Shiva', 'Garuda', 'Titan', 'Ramuh', 'Leviathan', 'Fenrir', 'Diabolos',
                  'Cait Sith', 'Siren', 'Atomos', 'Fire Spirit', 'Ice Spirit', 'Air Spirit', 'Earth Spirit',
                  'Thunder Spirit', 'Water Spirit', 'Light Spirit', 'Dark Spirit' }
local SUMMON_CMD  = { [9] = '/ja "Call Beast" <me>', [18] = '/ja "Activate" <me>' }
local ATTACK_CMD  = { [9] = '/ja "Fight" <t>', [15] = '/ja "Assault" <t>', [18] = '/ja "Deploy" <t>' }
local HEAL_CMD    = { [9] = '/ja "Reward" <me>', [18] = '/ja "Repair" <me>' }
local RELEASE_CMD = { [15] = '/ja "Release" <me>' }
local pet = { last = 0, tries = 0, rel = 0, reln = 0, atk = 0, heal = 0, eq = 0, eqtries = 0, msg = 0 }

-- Which pet job we are acting as (0 = none): the chosen one, else main job, else sub job.
local function pet_job()
    if cfg.pet_job ~= 0 then return cfg.pet_job end
    local pl = mm():GetPlayer()
    for _, getter in ipairs({ 'GetMainJob', 'GetSubJob' }) do
        local ok, j = pcall(function() return pl[getter](pl) end)
        if ok and PET_JOBS[j] then return j end
    end
    return 0
end
local function pet_job_active() return (cfg.pet_on or cfg.combat_style == 3) and pet_job() or 0 end

-- Summoner with no avatar and not enough MP to summon one: go and rest first.
function pet.needs_mp(mpp)
    return pet_job_active() == 15 and cfg.pet_summon and cfg.pet_required
       and mpp < cfg.smn_summon_mp and not pet_info()
end

-- Is `name` in the ammo slot? If not, try to equip it (a few times, then stop the bot).
local function equip_ammo(name, now)
    local id = equipped_ammo()
    if id and (item_name(id) or ''):lower() == name:lower() then pet.eqtries = 0; return true end
    local want = item_id_by_name(name)
    if not want then say('Unknown item "' .. name .. '". Check the name on the Pet page. Stopping.'); stop_all(); return false end
    if count_item(want) == 0 then say('Out of ' .. name .. '. Stopping.'); stop_all(); return false end
    if now - pet.eq >= 3 then
        pet.eq = now
        pet.eqtries = pet.eqtries + 1
        if pet.eqtries > 4 then say("Couldn't equip " .. name .. '. Stopping.'); stop_all(); return false end
        cmd('/equip ammo "' .. name .. '"')
    end
    return false
end

-- Summoner: send the avatar away before sitting down to rest on MP. True while waiting for it to go.
function pet.release_for_rest(now, mpp)
    if pet_job_active() ~= 15 or not cfg.smn_release_rest or not cfg.use_mp or mpp >= cfg.mp_start then return false end
    if not pet_info() then pet.reln = 0; return false end
    if pet.reln >= 5 then return false end                 -- it won't go: rest anyway
    if now - pet.rel >= 3 then pet.rel = now; pet.reln = pet.reln + 1; cmd(RELEASE_CMD[15]) end
    return true
end

-- Keeps the pet going. Returns true when it used this tick (so the caller should wait).
--   pet out:      heal it (BST Reward / PUP Repair), or release a hurt avatar (SMN)
--   pet missing:  summon / call / activate it (not during a fight)
function pet.tick(now, mpp, fighting)
    local job = pet_job_active()
    if job == 0 then return false end
    local pi, _, php = pet_info()
    if pi then
        pet.tries, pet.reln = 0, 0
        if job == 15 and cfg.smn_release_hp > 0 and php < cfg.smn_release_hp and now - pet.rel > 4 then
            pet.rel = now
            cmd(RELEASE_CMD[15])
            return true
        end
        local item = job == 9 and cfg.bst_food or (job == 18 and cfg.pup_oil or '')
        if HEAL_CMD[job] and cfg.pet_heal_on and item ~= '' and php < cfg.pet_heal_hp
           and now - pet.heal >= 8 and now - last_ability > 1.5 and ability_ready(HEAL_CMD[job]) then
            if equip_ammo(item, now) then
                cmd(HEAL_CMD[job])
                pet.heal, last_ability = now, now
                return true
            end
        end
        return false
    end

    if fighting or not cfg.pet_summon then return false end
    if now - pet.last < cfg.pet_cast_wait then return true end       -- the last summon is still going
    local c
    if job == 15 then
        c = cfg.smn_custom ~= '' and cfg.smn_custom or ('/ma "' .. cfg.smn_avatar .. '" <me>')
        if mpp < cfg.smn_summon_mp then return false end             -- the rest check deals with low MP
    else
        c = SUMMON_CMD[job]
    end
    if not ability_ready(c) then                                      -- on recast
        if now - pet.msg > 30 then pet.msg = now; say('Waiting for the pet command to be ready again.') end
        return cfg.pet_required
    end
    if job == 9 then
        if cfg.bst_jug == '' then say('Set a jug on the Pet page (Beastmaster uses jug pets). Stopping.'); stop_all(); return true end
        if not equip_ammo(cfg.bst_jug, now) then return true end
    end
    if pet.tries >= 4 then
        say("Couldn't get a pet out after 4 tries. Stopping.")
        stop_all()
        return true
    end
    cmd(c)
    pet.last, pet.tries = now, pet.tries + 1
    return true
end

-- Send the pet at the target (once per few seconds, only if it isn't already fighting).
function pet.attack(now, target)
    local job = pet_job_active()
    if job == 0 or (not cfg.pet_attack and cfg.combat_style ~= 3) or now - pet.atk < 5 or now - last_ability <= 1.5 then return end
    local pi = pet_info()
    if not pi or mm():GetEntity():GetStatus(pi) == 1 then return end
    set_target(target)
    cmd(ATTACK_CMD[job])
    pet.atk, last_ability = now, now
end

local function pet_debug()
    local pl = mm():GetPlayer()
    local ok1, mj = pcall(function() return pl:GetMainJob() end)
    local ok2, sj = pcall(function() return pl:GetSubJob() end)
    say(string.format('Job ids: main %s, sub %s (BST 9, SMN 15, PUP 18). Pet support %s, acting as job %d.',
        ok1 and tostring(mj) or '?', ok2 and tostring(sj) or '?', cfg.pet_on and 'on' or 'off', pet_job()))
    local pi, pn, ph = pet_info()
    if pi then
        say(string.format('Pet: %s (index %d), HP %d%%, status %d, %.1f yalms away.',
            pn, pi, ph, mm():GetEntity():GetStatus(pi), dist(pi)))
    else
        say('No pet found. If you do have one out, please report this.')
    end
end

--------------------------------------------------------------------------------
-- Rest helpers: ignore DoTs, and cure / re-buff before sitting down
--------------------------------------------------------------------------------
local DOT_IDS   = { [3] = 'Poison', [128] = 'Burn', [129] = 'Frost', [130] = 'Choke', [131] = 'Rasp',
                    [132] = 'Shock', [133] = 'Drown', [134] = 'Dia', [135] = 'Bio' }
local DOT_FLOOR = 30     -- below this HP% a DoT no longer stops us resting
local CARE_GAP  = 5      -- seconds between casts (cast time + recast)
local care = { active = false, n = 0, t = 0, hp0 = 0, b = {}, off = 0, cool = 0, dot = nil, floored = false }

-- The set of status effect ids on us, or nil if they can't be read.
local function status_set()
    local ok, icons = pcall(function() return mm():GetPlayer():GetStatusIcons() end)
    if not ok or icons == nil then return nil end
    local set = {}
    for i = 0, 31 do
        local ok2, id = pcall(function() return icons[i] end)
        -- 255 = empty slot. Real ids go past 255 (Reprisal 403, Copy Image (2) 444...), so keep those.
        if ok2 and type(id) == 'number' and id > 0 and id ~= 255 and id < 1024 then set[id] = true end
    end
    return set
end

local function dot_name()
    local set = status_set()
    if not set then return nil end
    for id, nm in pairs(DOT_IDS) do if set[id] then return nm end end
    return nil
end

-- True when we should NOT rest for HP right now (a DoT would keep knocking HP down and cause sit / stand cycles).
-- Refresh which DoT (if any) is on us. Called once per tick.
function care.refresh() care.dot = dot_name() end

-- True when we should not rest at all right now (HP or MP): a DoT keeps knocking HP down and stops
-- resting from working, which gives sit / stand cycles. Below DOT_FLOOR % HP we rest anyway, and keep
-- resting until HP is 15% above that, so it can't flip back and forth around the line.
function care.ignore_hp(hpp)
    if not cfg.rest_skip_dot or care.dot == nil then care.floored = false; return false end
    if hpp < DOT_FLOOR then care.floored = true
    elseif hpp >= DOT_FLOOR + 15 then care.floored = false end
    return not care.floored
end

-- Should the cure / buffs start now even though we may not be resting (HP low but a DoT stops the rest)?
function care.wants(hpp, now)
    return (cfg.care_on or cfg.prot_on or cfg.shell_on) and not care.active
       and hpp < cfg.rest_start and now >= care.off and now >= care.cool
end

local BUFFS = { { 'Protect', 40, 'prot_on', 'prot_cmd' }, { 'Shell', 41, 'shell_on', 'shell_cmd' } }

-- Called from the idle branch while we are about to rest for low HP. Returns true while it is busy casting.
function care.tick(now, hpp, mpp)
    if not cfg.care_on and not cfg.prot_on and not cfg.shell_on then care.active = false; return false end
    if now < care.off then return false end
    if not care.active then
        if hpp >= cfg.rest_start or now < care.cool then return false end
        care.active, care.n, care.t, care.hp0, care.b = true, 0, 0, hpp, {}
    end
    if now - care.t < CARE_GAP then return true end            -- the last cast is still going
    local set = status_set()
    if mpp < cfg.care_min_mp or (set and set[6]) then          -- too little MP, or silenced
        care.active = false
        if care.dot then care.cool = now + 30 end
        return false
    end
    -- Keep Protect / Shell up first
    for _, b in ipairs(BUFFS) do
        local nm, id, on, c = b[1], b[2], cfg[b[3]], cfg[b[4]]
        if on and set and not set[id] and (care.b[nm] or 0) < 2 and ability_ready(c) then
            care.b[nm] = (care.b[nm] or 0) + 1
            care.t = now
            cmd(c)
            return true
        end
    end
    -- Then cure
    if cfg.care_on and hpp < cfg.care_to and care.n < cfg.care_casts and ability_ready(cfg.care_cmd) then
        if care.n >= 2 and hpp <= care.hp0 then                -- two casts and no healing: wrong job, no MP, interrupted...
            say("The cure doesn't seem to be working (HP did not rise). Skipping it for a few minutes.")
            care.active, care.off = false, now + 300
            return false
        end
        care.n = care.n + 1
        care.t = now
        cmd(cfg.care_cmd)
        return true
    end
    care.active = false
    if care.dot then care.cool = now + 30 end                  -- carrying on hunting poisoned: don't start over at once
    return false
end

local function care_debug()
    local set = status_set()
    if not set then say('Could not read your status effects. Please report this.'); return end
    local ids = {}
    for id in pairs(set) do ids[#ids + 1] = id end
    table.sort(ids)
    say('Status effect ids: ' .. (#ids > 0 and table.concat(ids, ', ') or '(none)') ..
        string.format('   DoT: %s   Protect: %s   Shell: %s   Silence: %s',
            dot_name() or 'none', set[40] and 'yes' or 'no', set[41] and 'yes' or 'no', set[6] and 'yes' or 'no'))
end

--------------------------------------------------------------------------------
-- Tank: hold hate, pull loose mobs off the party, defensive cooldowns, self cure, buffs
--------------------------------------------------------------------------------
local JOB_NAMES = { 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF', 'PLD', 'DRK', 'BST', 'BRD', 'RNG',
                    'SAM', 'NIN', 'DRG', 'SMN', 'BLU', 'COR', 'PUP', 'DNC', 'SCH', 'GEO', 'RUN' }
local tank = { last = 0, busy = 0, used = {}, fails = {}, off = {}, ret = nil, loose = nil, far_idx = nil, far_t = 0 }

-- Status ids we know for sure; the game's own buff names (read below) fill in the rest.
local KNOWN_BUFFS = { ['copy image'] = { 66, 444, 445, 446 }, ['protect'] = { 40 }, ['shell'] = { 41 },
    ['phalanx'] = { 116 }, ['reprisal'] = { 403 }, ['enmity boost'] = { 289 }, ['defender'] = { 57 },
    ['sentinel'] = { 62 }, ['third eye'] = { 67 }, ['stoneskin'] = { 37 }, ['blink'] = { 36 },
    ['regen'] = { 42 }, ['refresh'] = { 43 }, ['haste'] = { 33 } }
-- Spell / ability name -> the status it gives, where they differ
local BUFF_ALIAS = { ['crusade'] = 'enmity boost' }
local buff_map = nil

local function build_buff_map()
    buff_map = {}
    for k, v in pairs(KNOWN_BUFFS) do buff_map[k] = { unpack(v) } end
    local res = AshitaCore:GetResourceManager()
    for id = 1, 1023 do
        local ok, nm = pcall(function() return res:GetString('buffs.names', id) end)
        if ok and type(nm) == 'string' and nm ~= '' then
            nm = nm:lower():gsub('%s*%b()$', '')             -- "Copy Image (2)" -> "copy image"
            local t = buff_map[nm] or {}
            local dup = false
            for _, x in ipairs(t) do if x == id then dup = true end end
            if not dup then t[#t + 1] = id end
            buff_map[nm] = t
        end
    end
end

-- The status name a buff command gives: '/ma "Utsusemi: Ni" <me>' -> 'copy image', '/ma "Protect III" <me>' -> 'protect'
local function buff_of(c)
    local n = (c:match('"([^"]+)"') or c:match('^/%w+%s+([^%s<]+)') or ''):lower()
    if n:find('^utsusemi') then return 'copy image' end
    n = n:gsub('%s+[ivx]+$', '')
    return BUFF_ALIAS[n] or n
end

-- Status ids for an entry's buff (its typed name, or the one worked out from the command). nil = unknown.
local function buff_ids(e)
    if not buff_map then build_buff_map() end
    local nm = (e.buff and e.buff ~= '') and e.buff:lower() or buff_of(e.cmd or '')
    local t = buff_map[nm]
    return (t and #t > 0) and t or nil, nm
end

local function job_info()
    local pl = mm():GetPlayer()
    local function get(f) local ok, v = pcall(function() return pl[f](pl) end); return ok and v or 0 end
    return get('GetMainJob'), get('GetMainJobLevel'), get('GetSubJob'), get('GetSubJobLevel')
end

-- Does the player have this spell / ability? true / false, or nil when it can't be told.
local function has_skill(kind, name)
    local res, pl = AshitaCore:GetResourceManager(), mm():GetPlayer()
    local ok, r = pcall(function()
        if kind == 'ma' then
            local sp = res:GetSpellByName(name, 0)
            return sp and pl:HasSpell(sp.Index)
        end
        local ab = res:GetAbilityByName(name, 0)
        return ab and pl:HasAbility(ab.Id)
    end)
    if ok and type(r) == 'boolean' then return r end
    return nil
end

-- Suggested skills per job. heal = the best of these the player has (highest first).
-- main = only when it is the main job (a sub job is too low for it).
local TANK_PRESETS = {
    [1]  = { hate = { { '/ja "Provoke" <t>', true } }, buffs = { { '/ja "Defender" <me>', false } } },
    [3]  = { heal = { 'ma', 50, 'Cure IV', 'Cure III', 'Cure II', 'Cure' }, hate = { { '/ma "Flash" <t>', true } } },
    [5]  = { heal = { 'ma', 50, 'Cure IV', 'Cure III', 'Cure II', 'Cure' },
             buffs = { { '/ma "Phalanx" <me>', true }, { '/ma "Stoneskin" <me>', false } } },
    [7]  = { heal = { 'ma', 50, 'Cure IV', 'Cure III', 'Cure II', 'Cure' },
             hate = { { '/ma "Flash" <t>', true }, { '/ja "Shield Bash" <t>', false } },
             low  = { { '/ja "Sentinel" <me>', 45 }, { '/ja "Rampart" <me>', 35 }, { '/ja "Invincible" <me>', 20 } },
             buffs = { { '/ma "Phalanx" <me>', true }, { '/ma "Reprisal" <me>', true }, { '/ma "Crusade" <me>', true },
                       { '/ja "Majesty" <me>', false } } },
    [8]  = { hate = { { '/ma "Stun" <t>', false } }, low = { { '/ma "Drain" <t>', 60 } } },
    [12] = { buffs = { { '/ja "Third Eye" <me>', true } } },
    [13] = { buffs = { { '/ma "Utsusemi: Ni" <me>', true, main = true }, { '/ma "Utsusemi: Ichi" <me>', true } } },
    [19] = { heal = { 'ja', 55, 'Curing Waltz III', 'Curing Waltz II', 'Curing Waltz' } },
    [22] = { hate = { { '/ma "Flash" <t>', true }, { '/ma "Foil" <me>', false } },
             buffs = { { '/ma "Phalanx" <me>', true }, { '/ma "Crusade" <me>', true }, { '/ma "Regen" <me>', false } } },
}

local WALTZ_TP = { ['curing waltz'] = 200, ['curing waltz ii'] = 350, ['curing waltz iii'] = 500,
                   ['curing waltz iv'] = 650, ['curing waltz v'] = 800, ['healing waltz'] = 200 }
local function kind_of(c) return (c:match('^/(%w+)') or ''):lower() end
local function name_of(c) return c:match('"([^"]+)"') or c:match('^/%w+%s+([^%s<]+)') or '' end

-- Add the suggested skills for the main and sub job (skipping ones already listed, or known to be missing).
function tank.load_presets()
    local mj, _, sj = job_info()
    local added, healed = 0, #cfg.tank_low > 0
    local function present(list, c) for _, e in ipairs(list) do if e.cmd == c then return true end end end
    local function usable(c)
        local k = kind_of(c)
        return has_skill((k == 'ma') and 'ma' or 'ja', name_of(c)) ~= false
    end
    local function add(list, e) if not present(list, e.cmd) and usable(e.cmd) then list[#list + 1] = e; added = added + 1 end end
    for _, job in ipairs({ mj, sj }) do
        local p = TANK_PRESETS[job]
        if p then
            if p.heal and not healed then
                local kind, hp, pick = p.heal[1], p.heal[2], nil
                for i = 3, #p.heal do
                    local h = has_skill(kind, p.heal[i])
                    if h then pick = p.heal[i]; break end
                    if h == nil then pick = p.heal[#p.heal]; break end   -- can't tell: the basic one is safest
                end
                if pick then
                    add(cfg.tank_low, { cmd = '/' .. kind .. ' "' .. pick .. '" <me>', on = true, hp = hp })
                    healed = true
                end
            end
            for _, h in ipairs(p.hate or {}) do add(cfg.tank_hate, { cmd = h[1], on = true, grab = h[2] }) end
            for _, l in ipairs(p.low or {}) do add(cfg.tank_low, { cmd = l[1], on = true, hp = l[2] }) end
            for _, b in ipairs(p.buffs or {}) do
                if not b.main or job == mj then add(cfg.tank_buffs, { cmd = b[1], on = b[2], buff = '' }) end
            end
        end
    end
    mark_dirty()
    say(string.format('Tank: added %d suggested skill%s for %s/%s. Check them on the Tank page.',
        added, added == 1 and '' or 's', JOB_NAMES[mj] or '?', JOB_NAMES[sj] or '?'))
end

-- Can we use command c right now? (status effects that block it, MP, recast)
local function tank_can(c, set, mpp, now)
    local k = kind_of(c)
    if set and (set[2] or set[7] or set[10] or set[19] or set[28]) then return false end   -- asleep / petrified / stunned / terror
    if k == 'ma' or k == 'magic' then
        if set and (set[6] or set[29]) then return false end                     -- silenced / mute
        if mpp < cfg.tank_min_mp then return false end
        if now - (tank.used[c] or 0) < 5 then return false end                  -- spell recast may not show yet
    elseif k == 'ja' or k == 'jobability' then
        if set and set[16] then return false end                                 -- amnesia
        if now - (tank.used[c] or 0) < 2 then return false end
        local w = WALTZ_TP[name_of(c):lower()]
        if w and mm():GetParty():GetMemberTP(0) < w then return false end      -- waltzes cost TP
    end
    return ability_ready(c)
end

local function tank_fire(c, target, now)
    if target and c:find('<t>') then set_target(target) end
    cmd(c)
    tank.used[c], tank.last, last_ability = now, now, now
    local k = kind_of(c)
    if k == 'ma' or k == 'magic' then tank.busy = now + cfg.tank_cast_hold end
end

-- What a mob is attacking (entity index), or 0.
function tank.target_of(i)
    local ok, t = pcall(function() return mm():GetEntity():GetTargetedIndex(i) end)
    return (ok and type(t) == 'number') and t or 0
end

-- A mob near us that is attacking a party member (not us, not our pet). Nearest first.
local function loose_mob(except)
    local me, own_pet = my_index(), pet_info() or 0
    local ent, best, bd = mm():GetEntity(), nil, 999
    for _, c in ipairs(scan()) do
        if c.index ~= except and c.claim ~= 'theirs' and c.d <= cfg.tank_grab_range and ent:GetStatus(c.index) == 1 then
            local t = tank.target_of(c.index)
            if t ~= 0 and t ~= me and t ~= own_pet and party_idx[t] and c.d < bd then best, bd = c.index, c.d end
        end
    end
    return best
end

-- Keep the buffs up. Gives up on one for 5 minutes if 3 casts don't make its status appear.
local function tank_buffs(now, set, mpp)
    for _, e in ipairs(cfg.tank_buffs) do
        if e.on and e.cmd and e.cmd ~= '' and now >= (tank.off[e.cmd] or 0) then
            local ids, nm = buff_ids(e)
            local have = false
            if ids and set then
                for _, id in ipairs(ids) do if set[id] then have = true end end
            elseif not ids then
                have = now - (tank.used[e.cmd] or -999) < 60       -- status unknown: recast once a minute
            else
                have = true                                          -- can't read our statuses: leave it
            end
            if have then
                if ids then tank.fails[e.cmd] = 0 end
            elseif tank_can(e.cmd, set, mpp, now) and now - (tank.used[e.cmd] or -999) >= 8 then
                if ids then tank.fails[e.cmd] = (tank.fails[e.cmd] or 0) + 1 end
                if (tank.fails[e.cmd] or 0) > 3 then
                    tank.fails[e.cmd], tank.off[e.cmd] = 0, now + 300
                    say(string.format('Tank: %s did not give "%s" after 3 casts. Skipping it for 5 minutes.', name_of(e.cmd), nm))
                else
                    tank_fire(e.cmd, nil, now)
                    return true
                end
            end
        end
    end
    return false
end

-- After using a hate tool on a loose mob, put the target back. True while that is pending.
local function tank_restore(now)
    if not tank.ret then return false end
    if now < tank.ret.at then return true end
    if tank.ret.idx and alive(tank.ret.idx) then set_target(tank.ret.idx) end
    tank.ret = nil
    return false
end

-- Called every fight tick. Returns true when it acted (or a spell is still casting), so the caller waits.
function tank.fight(now, hpp, mpp, target)
    tank.loose = nil
    if not cfg.tank_on then return false end
    if tank_restore(now) then return true end
    if now < tank.busy then return true end                     -- casting: don't move or we interrupt it
    if following or now - tank.last < cfg.tank_gap or now - last_ability < 1.5 or now - last_ws < 2 then return false end
    local set = status_set()

    -- 1. Low HP: cures and defensive cooldowns, in list order
    for _, e in ipairs(cfg.tank_low) do
        if e.on and e.cmd and e.cmd ~= '' and hpp < (e.hp or 50) and tank_can(e.cmd, set, mpp, now) then
            tank_fire(e.cmd, target, now); return true
        end
    end
    -- 2. Buffs
    if tank_buffs(now, set, mpp) then return true end
    -- 3. Hate
    local me = my_index()
    local lost = tank.target_of(target) ~= me and tank.target_of(target) ~= 0
    local td = dist(target)
    local near = td <= cfg.tank_grab_range                           -- hate tools can reach it
    local far = td > cfg.melee_range + 2                             -- out of melee: only the ranged ones
    local function hate_on(idx, grab_only)
        for _, e in ipairs(cfg.tank_hate) do
            if e.on and e.cmd and e.cmd ~= '' and (not grab_only or e.grab) and tank_can(e.cmd, set, mpp, now) then
                tank_fire(e.cmd, idx, now)
                return true
            end
        end
        return false
    end
    if near and lost and hate_on(target, far) then return true end        -- our mob turned to someone else: take it back
    if cfg.tank_grab then
        local m = loose_mob(target)
        tank.loose = m
        if m and hate_on(m, true) then
            tank.ret = { idx = target, at = now + 1 }                 -- back to our own mob in a moment
            return true
        end
    end
    if near and not cfg.tank_hate_lost_only and hate_on(target, far) then return true end
    return false
end

-- Between fights: keep buffs up. True while busy (so we don't run off mid-cast).
function tank.idle(now, mpp)
    if not cfg.tank_on then return false end
    if now < tank.busy then return true end
    if not cfg.tank_buff_idle or following or now - tank.last < cfg.tank_gap or now - last_ability < 1.5 then return false end
    return tank_buffs(now, status_set(), mpp)
end

local function tank_debug()
    local mj, ml, sj, sl = job_info()
    say(string.format('Jobs: %s%d / %s%d. Tank mode %s.', JOB_NAMES[mj] or '?', ml, JOB_NAMES[sj] or '?', sl, cfg.tank_on and 'on' or 'off'))
    local set = status_set()
    for _, e in ipairs(cfg.tank_buffs) do
        local ids, nm = buff_ids(e)
        local have = false
        if ids and set then for _, id in ipairs(ids) do if set[id] then have = true end end end
        say(string.format('  %s -> "%s" ids %s, on me: %s', name_of(e.cmd), nm,
            ids and table.concat(ids, ',') or 'not found', have and 'yes' or 'no'))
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

    local mystat = ent:GetStatus(me)           -- 0 idle, 1 engaged, 33 resting
    local hpp, mpp = pty:GetMemberHPPercent(0), pty:GetMemberMPPercent(0)
    local ids, now = party_ids(), os.clock()
    local waiting = healer_hold()              -- watched party member is low on MP
    care.refresh()
    if hs.on() and not anchor_active() and (not hs.spot or hs.spot.zone ~= my_zone()) then
        hs.set()
        say('Tank: holding this spot. Mobs will be brought to you.')
    end
    -- Lost HP just now: an attacker may be out of sight. (Not when a DoT is ticking: that is not an attacker.)
    if hpp < last_hpp and not care.dot then hurt_until = now + 6 end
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
        local done = (care.ignore_hp(hpp) or (hpp >= cfg.rest_stop and (not cfg.use_mp or mpp >= cfg.mp_stop) and not pet.needs_mp(mpp))) and not waiting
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

    -- Route is empty: sit and wait for respawns (and top up HP / MP) ----------------------
    if state == 'respawn' then
        if pick_target() or not active_route() then
            if mystat == 33 then cmd('/heal off'); set_state('stand') else set_state('idle') end
            return
        end
        if mystat == 1 then set_state('idle'); return end     -- something hit us
        local waited = now - ps.resp_t0
        local full = true
        if cfg.wait_full then
            local okm, mmax = pcall(function() return mm():GetPlayer():GetMPMax() end)
            local mp_full = (not cfg.use_mp) or mpp >= 100 or (okm and mmax == 0)
            full = (hpp >= 100 or care.ignore_hp(hpp)) and mp_full
        end
        if (waited >= cfg.wait_secs and full) or waited >= cfg.wait_secs + 600 then
            if mystat == 33 then cmd('/heal off') end
            set_state('stand')                                -- then back to the route, at the point we were heading for
        elseif mystat ~= 33 and now - t_state > 2 then
            cmd('/heal on'); t_state = now
        end
        return
    end

    -- Casting / shooting / using an item: don't walk off (it would interrupt it)
    if now < act.until_t and (state == 'patrol' or state == 'return' or state == 'approach') then
        stop_move()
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
        local home = hs.home()
        if home then
            -- Tank holding a spot: walk straight back (a mob on us just follows), then fight there.
            if hs.dist(home, me) <= hs.TOL then stop_move(); set_state('idle'); return end
        else
            if not anchor_active() then stop_move(); set_state('idle'); return end
            home = anchor
            local _, c = pick_target()
            -- something on us, or a target between us and home: hunt it instead of running past it
            if c == 'ours' or pick_target(on_the_way_filter(me)) then stop_move(); set_state('idle'); return end
            if anchor_dist(me) <= ANCHOR_TOL then stop_move(); set_state('idle'); return end
        end
        if now - t_state > 90 then giveup("Couldn't reach the anchor."); return end

        local st, msg = walk_step(home.x, home.z, me, now)
        if st == 'failed' then giveup(msg) end
        return
    end

    local need_rest = (hpp < cfg.rest_start or (cfg.use_mp and mpp < cfg.mp_start) or pet.needs_mp(mpp)) and not care.ignore_hp(hpp)

    -- Idle: rest or choose a target ----------------------------------------------
    if state == 'idle' then
        stop_move()                            -- never carry auto-run into the idle decision
        local t, tclaim = pick_target()
        local home = hs.home()
        if home and hs.dist(home, me) > hs.TOL and not (t and dist(t) <= cfg.melee_range + 2) then
            -- Tank off its spot (chased a caster, knocked back...): go back and let mobs follow.
            if mystat == 1 then
                if now - last_attack > 1 then cmd('/attack off'); last_attack = now end
                return
            end
            ret = { d = nil, t = now, fails = 0, good = 0, rung = 1 }
            set_state('return')
            return
        end
        if not home and tclaim ~= 'ours' and anchor_active() and anchor_dist(me) > ANCHOR_TOL then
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
        if tclaim == 'ours' then care.active = false end
        if (need_rest or waiting or care.active or care.wants(hpp, now)) and tclaim ~= 'ours' then
            -- Low HP/MP (or waiting for the healer) and nothing is attacking us: don't start another fight.
            -- Right after a kill we're still flagged engaged, so disengage and
            -- wait for that to clear before resting.
            stop_move()
            if mystat == 1 then
                if now - last_attack > 1 then cmd('/attack off'); last_attack = now end
                return
            end
            if care.tick(now, hpp, mpp) then return end             -- cure / Protect / Shell before sitting
            if need_rest or waiting then
                if pet.release_for_rest(now, mpp) then return end   -- Summoner: avatar away first (perpetuation costs MP)
                cmd('/heal on'); set_state('rest'); return
            end
        end
        if tclaim ~= 'ours' and pet.tick(now, mpp, false) then return end   -- get / heal the pet before pulling
        if tclaim ~= 'ours' and tank.idle(now, mpp) then return end         -- tank: buffs up before the next pull
        tgt = t
        if tgt then
            pulls = 0
            if cfg.pull_mode == 3 or tclaim == 'ours' or cfg.combat_style >= 2 then
                act.face = 0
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
        if cfg.wait_on and ps.passes >= cfg.wait_passes and #r.points > 1 then
            stop_move()
            say(string.format('No kills in %d passes of the route. Resting while mobs respawn.', ps.passes))
            ps.passes, ps.resp_t0 = 0, now
            cmd('/heal on')
            set_state('respawn')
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
        if tgt and state == 'fight' and (ent:GetHPPercent(tgt) <= 0 or ent:GetStatus(tgt) >= 2) then
            stats.kills = stats.kills + 1                  -- the mob we were fighting died
            ps.passes = 0                                  -- the route is producing mobs: restart the empty-pass count
        end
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
            stop_move(); tgt = t2; act.face = 0; set_state('fight'); return
        end
    end

    if state == 'approach' then
        if (need_rest or waiting) and claim == 'free' then      -- HP/MP dipped before we pulled: back off and rest
            stop_move(); tgt = nil; set_state('idle'); return
        end
        if d <= cfg.pull_range then
            if following then                           -- let the run actually stop before casting
                if now - turn_t >= TURN_HOLD then stop_move() end   -- (but a turning run gets time to finish)
                return
            end
            if not is_faced(tgt, now) then              -- spells/ranged need us facing it ("Unable to see" otherwise)
                turn_t = now
                move_to(tgt)                            -- a short run toward it turns us; stopped after TURN_HOLD
                return
            end
            if cfg.pull_mode == 2 and not ensure_ammo(now) then return end   -- equipping more ammo first
            set_target(tgt)
            cmd(cfg.pull_mode == 2 and '/ra <t>' or cfg.pull_cmd)
            pulls = pulls + 1
            act.wait_idx, act.wait_t, act.wait_d, act.wait_move = (cfg.pull_stay and cfg.pull_mode ~= 3) and tgt or nil, now, 99, now
            set_state('pull')
        elseif hs.on() then
            stop_move(); tgt = nil; set_state('idle')   -- holding a spot: don't walk out to it
        else
            move_to(tgt)
        end

    elseif state == 'pull' then
        if claim == 'ours' or ent:GetStatus(tgt) == 1 then
            act.face = 0                          -- face it as soon as the fight starts
            act.wait_t, act.wait_move, act.wait_d = now, now, 99   -- "Let it come to me" timers start now
            set_state('fight')
        elseif now - t_state > cfg.pull_wait then
            if pulls >= cfg.max_pulls then abandon() else set_state('approach') end
        end

    elseif state == 'fight' then
        if claim == 'free' and mystat ~= 1 and (need_rest or waiting) then   -- melee mode: HP dipped on the way in
            stop_move(); tgt = nil; set_state('idle'); return
        end
        if pet.tick(now, mpp, true) then return end          -- heal the pet mid-fight
        if cfg.combat_style ~= 3 and tank.fight(now, hpp, mpp, tgt) then return end   -- tank: cures, defence, buffs, hate
        -- Tank holding a spot: don't chase. Only go to a mob that keeps hitting us from out of reach (casters, archers).
        local hold = hs.on()
        if hold then
            local reach = cfg.combat_style == 2 and cfg.ranged_dist + 3 or cfg.melee_range + 1.5
            if tgt ~= tank.far_idx or d <= reach or tank.target_of(tgt) ~= me then tank.far_idx, tank.far_t = tgt, now end
            if cfg.tank_hold_chase > 0 and now - tank.far_t >= cfg.tank_hold_chase then hold = false end
            -- Off the spot with nothing in reach (knocked back, or after chasing): walk back, the mob follows.
            local home = hs.home()
            if hold and home and d > reach and not following and hs.dist(home, me) > hs.TOL then
                ret = { d = nil, t = now, fails = 0, good = 0, rung = 1 }
                set_state('return')
                return
            end
        end
        -- Pulled from range with "Let it come to me": stay put until it arrives (or the wait runs out).
        -- Big mobs stop further out, so also stop waiting once it has stopped getting closer.
        if act.wait_idx then
            if d < act.wait_d - 0.3 then act.wait_d, act.wait_move = d, now end
            if act.wait_idx ~= tgt or d <= cfg.melee_range + 2 or now - act.wait_t >= cfg.pull_stay_max
               or (now - act.wait_move > 2 and now - act.wait_t > 3) then
                act.wait_idx = nil
            else
                hold = true
            end
        end
        local busy = now < act.until_t               -- casting / shooting / using an item: stand still
        -- Melee reach depends on the mob's size. Once one of our swings goes off on it, that distance is close enough.
        local landed = act.hit_idx == tgt
        local reach = cfg.melee_range + 1.5
        if landed and act.hit_d then reach = math.max(reach, act.hit_d + 1) end
        -- Pet only style: walk to sending distance, stop, send the pet in, and stay out of the fight.
        -- If the pet is gone (died / released) this falls through and we fight it ourselves.
        if cfg.combat_style == 3 then
            if pet_job_active() == 0 then
                say('Pet only mode needs a Summoner, Beastmaster or Puppetmaster. Set the job on the Pet page. Stopping.')
                stop_all()
                return
            end
            if pet_info() then
                if following then
                    if d <= cfg.pet_dist then stop_move() end
                elseif d > cfg.pet_dist + 3 then
                    move_to(tgt)
                end
                if not following and d <= cfg.pet_dist + 3 then pet.attack(now, tgt) end
                use_abilities(now, true)                      -- Blood Pacts / Maneuvers etc. from the Combat page
                return
            end
        end
        pet.attack(now, tgt)
        -- Ranged style: close to shooting distance, then shoot or cast on repeat. Never melee.
        if cfg.combat_style == 2 then
            if busy then
                stop_move()
            elseif following then
                if (d <= cfg.ranged_dist or hold) and now - turn_t >= TURN_HOLD then stop_move() end
            elseif d > cfg.ranged_dist + 3 and not hold then
                move_to(tgt)
            end
            if not following and not busy and d <= cfg.ranged_dist + 3 and not is_faced(tgt, now) then
                turn_t = now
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

        if busy then
            stop_move()                                -- never walk into our own spell / item
        elseif following then
            -- Stop at melee range, or the moment a swing goes off (we're close enough, whatever the mob's size),
            -- or when a facing nudge has had half a second.
            if d <= cfg.melee_range or (landed and now - act.hit_t < 1) or (hold and d > reach)
               or (act.nudge and now - turn_t >= 0.5) then stop_move() end
        elseif d > reach then
            if not hold then move_to(tgt); act.nudge = false end   -- holding a spot: wait for it to come to us
        elseif mystat == 1 and now >= act.face and not (landed and now - act.hit_t < 6) then
            -- Engaged and in reach but no swing for a while: maybe not facing it. A short nudge turns us.
            move_to(tgt)
            turn_t, act.nudge = now, true
            act.face = now + 4
        end

        -- Weapon skill ------------------------------------------------------------
        use_abilities(now, mystat == 1 or cfg.combat_style == 2)

        if cfg.ws_on and mystat == 1 and not following and not busy and d <= reach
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
        { ImGuiCol_WindowBg, { C.bg_dark[1], C.bg_dark[2], C.bg_dark[3], cfg.alpha or 0.97 } }, { ImGuiCol_ChildBg, CLEAR },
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

local STYLES = { 'Melee', 'Ranged', 'Pet only' }
local RANGED_KINDS = { 'Ranged attack (/ra)', 'Spell / ability' }

local function ammo_ui()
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

local function page_attack()
    heading('Attack')
    if imgui.BeginCombo('Fighting style', STYLES[cfg.combat_style]) then
        for i, nm in ipairs(STYLES) do
            if imgui.Selectable(nm, cfg.combat_style == i) then cfg.combat_style = i; mark_dirty() end
        end
        imgui.EndCombo()
    end
    imgui.Spacing()

    if cfg.combat_style == 3 then
        note('You hunt, the pet fights. You walk to the distance below, send the pet in, and never melee. If the pet dies, you fight the mob yourself.')
        imgui.Spacing()
        slider('Send the pet from (yalms)', 'pet_dist', 5, 25)
        note('Set up summoning and pet care on the Pet page. Blood Pacts / Maneuvers go on the Combat page.')
        if pet_job() == 0 then
            imgui.TextColored(C.accent, 'No SMN / BST / PUP job found: pick one on the Pet page.')
        end
    elseif cfg.combat_style == 2 then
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
        if cfg.ranged_kind == 1 then ammo_ui() end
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
        if cfg.pull_mode == 2 then ammo_ui() end
        if cfg.pull_mode ~= 3 then
            check('Let it come to me', 'pull_stay')
            note('After the pull, stay where you are and fight it when it arrives, instead of running out to meet it.')
            if cfg.pull_stay then slider('Go to it after (seconds)', 'pull_stay_max', 3, 30) end
        end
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

    subheading('Damage over time')
    check("Don't rest while poisoned / Dia / Bio / burned etc.", 'rest_skip_dot')
    note('Stops the sit / stand cycle: no resting (HP or MP) while a DoT is on you, you carry on hunting. Below 30% HP it rests anyway, until 45%. The cure / buff options below still run.')

    subheading('Before resting (also runs when low on HP with a DoT on you)')
    if check('Cure myself before sitting down', 'care_on') then
        textbox('Cure command', 'care_cmd')
        slider('Cure until HP%', 'care_to', 30, 100)
        slider('At most this many casts', 'care_casts', 1, 6)
    end
    check('Recast Protect first if it has worn off', 'prot_on')
    if cfg.prot_on then textbox('Protect command', 'prot_cmd') end
    check('Recast Shell first if it has worn off', 'shell_on')
    if cfg.shell_on then textbox('Shell command', 'shell_cmd') end
    if cfg.care_on or cfg.prot_on or cfg.shell_on then
        slider('Only cast with MP% of at least', 'care_min_mp', 0, 95)
        note('Runs only when HP is low enough to rest. Use the command your job has, e.g. /ma "Cure III" <me>, or /ma "Cure" <me> with a sub job.')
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
    note('The anchor is where you go back to between fights. To stay put during fights too')
    note('(mobs brought to you), use Hold my spot on the Tank page.')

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
    if cfg.route_on then
        subheading('Respawn wait')
        if check('Rest when the route has no mobs left', 'wait_on') then
            slider('Empty passes before waiting', 'wait_passes', 1, 8)
            slider('Wait at least (sec)', 'wait_secs', 15, 600)
            check('Also rest to full HP / MP', 'wait_full')
            note(string.format('Empty passes so far: %d of %d. After the wait it carries on from the point it was heading for.', ps.passes, cfg.wait_passes))
        end
        imgui.Spacing()
    end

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

local function combo_pick(label, cur, items, onpick)
    if imgui.BeginCombo(label, cur) then
        for _, it in ipairs(items) do
            if imgui.Selectable(it[2], it[2] == cur) then onpick(it[1]) end
        end
        imgui.EndCombo()
    end
end

local function page_pet()
    heading('Pet')
    if cfg.combat_style == 3 then
        note('Pet only fighting style is on, so pet support is always active.')
    elseif not check('Use pet support (SMN / BST / PUP)', 'pet_on') then
        note('Summons or calls your pet, sends it in, and looks after it.')
        return
    end
    local cur = 'Auto (from my job)'
    for _, c in ipairs(PET_JOB_CHOICES) do if c[1] == cfg.pet_job then cur = c[2] end end
    combo_pick('Job', cur, PET_JOB_CHOICES, function(v) cfg.pet_job = v; mark_dirty() end)
    local job = pet_job()
    if job == 0 then
        note('Your main and sub job are not SMN, BST or PUP. Pick a job above to force one.')
        return
    end
    local pi, pn, ph = pet_info()
    if pi then imgui.Text(string.format('Pet: %s  (%d%%)', pn, ph)) else note('No pet out right now.') end

    subheading('General')
    check('Summon / call / activate when I have no pet', 'pet_summon')
    check('Wait for the pet before hunting', 'pet_required')
    check('Send the pet in to attack', 'pet_attack')
    slider('Wait after a summon (sec)', 'pet_cast_wait', 2, 15)

    if job == 15 then
        subheading('Summoner')
        combo_pick('Avatar', cfg.smn_avatar, (function() local t = {} for _, n in ipairs(AVATARS) do t[#t + 1] = { n, n } end return t end)(),
            function(v) cfg.smn_avatar = v; mark_dirty() end)
        textbox('Custom summon command', 'smn_custom')
        note('Blank = summon the avatar above. Or type a full command, e.g. /ma "Ifrit" <me>')
        slider('Only summon with MP% of at least', 'smn_summon_mp', 0, 95)
        check('Send the avatar away before resting on MP', 'smn_release_rest')
        slider('Release a hurt avatar below HP% (0 = never)', 'smn_release_hp', 0, 90)
        note('Blood Pacts: add them on the Combat page, e.g. /pet "Thunderspark" <t>')
    elseif job == 9 then
        subheading('Beastmaster (jug pets)')
        textbox('Jug (Call Beast)', 'bst_jug')
        check('Reward the pet when hurt', 'pet_heal_on')
        if cfg.pet_heal_on then
            textbox('Pet food (Reward)', 'bst_food')
            slider('Reward below pet HP%', 'pet_heal_hp', 5, 95)
        end
        note('Jug and food are swapped into the ammo slot as needed. Keep them in your inventory or a wardrobe.')
    elseif job == 18 then
        subheading('Puppetmaster')
        check('Repair the automaton when hurt', 'pet_heal_on')
        if cfg.pet_heal_on then
            textbox('Automaton oil (Repair)', 'pup_oil')
            slider('Repair below automaton HP%', 'pet_heal_hp', 5, 95)
        end
        note('Maneuvers: add them on the Combat page, e.g. /ja "Fire Maneuver" <me>')
    end
end

-- An editable list of commands: tick to switch on, remove, extra per-entry controls, and an Add box.
local new_tank = { hate = { '' }, low = { '' }, buffs = { '' } }
local function cmd_list(key, list, extra, make)
    local remove
    for idx, e in ipairs(list) do
        imgui.PushID(key .. idx)
        local on = { e.on }
        if imgui.Checkbox(e.cmd or '?', on) then e.on = on[1]; mark_dirty() end
        imgui.SameLine()
        if imgui.SmallButton('remove') then remove = idx end
        if idx > 1 then
            imgui.SameLine()
            if imgui.SmallButton('up') then list[idx], list[idx - 1] = list[idx - 1], list[idx]; mark_dirty() end
        end
        imgui.Indent(24)
        extra(e)
        imgui.Unindent(24)
        imgui.PopID()
    end
    if remove then table.remove(list, remove); mark_dirty() end
    imgui.InputText('###tnew' .. key, new_tank[key], 128)
    imgui.SameLine()
    if imgui.Button('Add###tadd' .. key) and new_tank[key][1] ~= '' then
        list[#list + 1] = make(new_tank[key][1])
        new_tank[key][1] = ''
        mark_dirty()
    end
end

local function page_tank()
    heading('Tank')
    check('Tank mode', 'tank_on')
    note('Holds hate on what you fight, pulls mobs off party members, cures you and uses')
    note('defensive abilities when HP is low, and keeps your buffs (shadows, Phalanx...) up.')
    local mj, ml, sj, sl = job_info()
    imgui.Text(string.format('Your jobs: %s%d / %s%d', JOB_NAMES[mj] or '?', ml, JOB_NAMES[sj] or '?', sl))
    imgui.SameLine()
    if imgui.SmallButton('Add suggested skills for my jobs') then tank.load_presets() end
    note('Adds Provoke, Flash, Sentinel, Utsusemi, Curing Waltz etc. for your jobs. Remove what your level lacks.')
    if cfg.combat_style == 3 then imgui.TextColored(C.muted, 'Off while the fighting style is Pet only.') end
    if running and cfg.tank_on and tank.loose then
        imgui.TextColored(C.accent, 'Loose mob: ' .. (mm():GetEntity():GetName(tank.loose) or '?'))
    end

    subheading('Hold hate')
    note('Used on your target (in list order) once off cooldown. Tick "loose mobs" for ones with range;')
    note('only those are used on a mob that is not next to you.')
    cmd_list('hate', cfg.tank_hate, function(e)
        local g = { e.grab }
        if imgui.Checkbox('Also on loose mobs', g) then e.grab = g[1]; mark_dirty() end
    end, function(c) return { cmd = c, on = true, grab = kind_of(c) == 'ma' or c:find('Provoke') ~= nil } end)
    note('e.g.  /ja "Provoke" <t>   /ma "Flash" <t>')
    check('Only when my target turns away from me', 'tank_hate_lost_only')
    check('Pull mobs off party members', 'tank_grab')
    slider('Hate tools reach (yalms)', 'tank_grab_range', 5, 25)
    note('Provoke reaches about 17, Flash about 20.')

    subheading('Stay in place')
    if check("Hold my spot: don't chase mobs, bring them to me", 'tank_hold') then
        local me = my_index()
        if anchor_active() then
            imgui.Text(string.format('Holding at the anchor, %.0f yalms away', me ~= 0 and anchor_dist(me) or 0))
        elseif hs.spot and hs.spot.zone == my_zone() then
            imgui.Text(string.format('Holding a spot %.0f yalms away', me ~= 0 and hs.dist(hs.spot, me) or 0))
        else
            note('The spot is where you start the bot (or the anchor, if you use one).')
        end
        if imgui.Button('Hold here') then
            if anchor_active() then set_anchor() else hs.set() end
        end
        slider('Go to a mob hitting me from out of reach after (s)', 'tank_hold_chase', 0, 60)
        note('0 = never. For casters and archers that never come to you; you walk back afterwards.')
        note('Mobs are brought in with the hate tools above. Free mobs are only pulled from')
        note('where you stand (Attack page: spell / ranged pull, e.g. /ja "Provoke" <t>).')
        note('With the Melee pull it only fights what the party pulls or what attacks you.')
    end

    subheading('Low HP: self cure and defensive abilities')
    note('First in the list goes first. Each fires when your HP is below its number.')
    cmd_list('low', cfg.tank_low, function(e)
        local v = { e.hp or 50 }
        if imgui.SliderInt('Use below HP%', v, 5, 95) then e.hp = v[1]; mark_dirty() end
    end, function(c) return { cmd = c, on = true, hp = 50 } end)
    note('e.g.  /ma "Cure III" <me>   /ja "Sentinel" <me>   /ja "Curing Waltz II" <me>')
    slider('Only cast spells with MP% of at least', 'tank_min_mp', 0, 90)

    subheading('Keep these buffs up')
    note('Recast whenever the status is missing. The status is worked out from the name;')
    note('type it yourself if not found (e.g. Crusade gives "Enmity Boost").')
    cmd_list('buffs', cfg.tank_buffs, function(e)
        local v = { e.buff or '' }
        if imgui.InputText('Status name (blank = auto)', v, 64) then e.buff = v[1]; mark_dirty() end
        local ids, nm = buff_ids(e)
        if ids then note('Watching "' .. nm .. '"') else imgui.TextColored(C.muted, '"' .. nm .. '" not found: recast every 60 s') end
    end, function(c) return { cmd = c, on = true, buff = '' } end)
    note('e.g.  /ma "Utsusemi: Ni" <me>   /ma "Phalanx" <me>   /ma "Reprisal" <me>')
    check('Also between fights (before pulling)', 'tank_buff_idle')

    subheading('Timing')
    slider('Seconds between tank actions', 'tank_gap', 1, 8)
    slider('Hold still after a spell (s)', 'tank_cast_hold', 1, 8)
    note('Tip: set the pull command to /ja "Provoke" <t> or /ma "Flash" <t> on the Attack page.  /lg tank checks buffs.')
end

local function page_window()
    heading('Window')
    local v = { cfg.alpha or 0.97 }
    if imgui.SliderFloat('Opacity', v, 0.2, 1.0, '%.2f') then cfg.alpha = v[1]; mark_dirty() end
    note('Applies to both the full and the compact window.')
    imgui.Spacing()
    if imgui.Button('Move window to top-left') then reset_pos = true end
    imgui.SameLine()
    if imgui.Button(cfg.compact and 'Full view' or 'Compact view') then cfg.compact = not cfg.compact; mark_dirty() end
    note('Commands: /lg resetpos   /lg compact')
end

local CATEGORIES = {
    { 'Monsters',    page_monsters },
    { 'Attack',      page_attack },
    { 'Resting',     page_resting },
    { 'Combat',      page_combat },
    { 'Camp & Home', page_camp },
    { 'Routes',      page_routes },
    { 'Pet',         page_pet },
    { 'Tank',        page_tank },
    { 'Window',      page_window },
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

-- Compact status window ---------------------------------------------------------------
local function place_window()
    if reset_pos then
        imgui.SetNextWindowPos({ 0, 0 }, ImGuiCond_Always)
        reset_pos = false
    end
end

local function set_running(on)
    if on then
        if rec then say('Finish or cancel the route recording first.') else running = true; hs.spot = nil end
    else
        stop_all()
    end
end

local function fmt_time(sec)
    sec = math.floor(sec)
    return string.format('%d:%02d:%02d', math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60)
end

-- Returns a headline and a detail line describing what the bot is doing right now.
local function activity()
    if rec then return 'Recording route', string.format('"%s" - %d points', rec.name, #rec.pts) end
    if not running then return 'Stopped', 'Press Start to begin' end
    local pty, ent, now = mm():GetParty(), mm():GetEntity(), os.clock()
    if state == 'rest' then
        return 'Resting', string.format('HP %d%%   MP %d%%', pty:GetMemberHPPercent(0), pty:GetMemberMPPercent(0))
    elseif state == 'stand' then
        return 'Standing up', ''
    elseif state == 'return' then
        local me = my_index()
        local ad = (me ~= 0 and anchor) and anchor_dist(me) or 0
        return 'Heading to anchor', string.format('%.0f yalms away', ad)
    elseif state == 'respawn' then
        return 'Waiting for respawns', string.format('%d s so far', math.floor(os.clock() - ps.resp_t0))
    elseif state == 'patrol' then
        local r = find_route(cfg.route_name)
        return 'Patrolling route', string.format('%s - point %d of %d', cfg.route_name, ps.idx or 0, r and #r.points or 0)
    elseif tgt and alive(tgt) then
        local verb = ({ approach = 'Approaching', pull = 'Pulling', fight = 'Fighting' })[state] or 'Targeting'
        return verb, ent:GetName(tgt) or '?'
    end
    if care.active then return 'Healing up', 'before resting' end
    if pet_job_active() ~= 0 and cfg.pet_summon and not pet_info() then
        return 'Getting a pet', PET_JOBS[pet_job()] or ''
    end
    if hold then return 'Waiting for ' .. cfg.watch_name, 'their MP is recovering' end
    if now < route_giveup then return 'Route paused', "couldn't walk it - retrying soon" end
    if now < anchor_giveup then return 'Anchor paused', 'hunting from here for now' end
    return 'Looking for a target', cfg.camp_mode and 'camp mode: waiting for a pull' or ''
end

local function draw_compact()
    local ncol, nvar = push_theme()
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { 8, 6 })
    nvar = nvar + 1
    place_window()
    imgui.SetNextWindowSize({ 250, 0 }, ImGuiCond_Always)
    local flags = bit.bor(ImGuiWindowFlags_NoResize, ImGuiWindowFlags_NoCollapse, ImGuiWindowFlags_NoScrollbar)
    if imgui.Begin('LuvlyGrinder###LuvlyGrinderMini', ui_open, flags) then
        local pty, ent = mm():GetParty(), mm():GetEntity()
        if imgui.Button(running and 'Stop' or 'Start', { 56, 0 }) then set_running(not running) end
        imgui.SameLine()
        if imgui.Button('Full view', { 76, 0 }) then cfg.compact = false; mark_dirty() end
        imgui.SameLine()
        imgui.TextColored(running and C.accent or C.muted, running and 'RUNNING' or 'STOPPED')
        imgui.Separator()

        local head, detail = activity()
        imgui.TextColored(C.accent, head)
        if detail ~= '' then imgui.TextWrapped(detail) end
        imgui.TextDisabled('state: ' .. state)

        if tgt and alive(tgt) then
            local hp = ent:GetHPPercent(tgt)
            imgui.PushStyleColor(ImGuiCol_PlotHistogram, C.accent_dark)
            imgui.ProgressBar(hp / 100, { 234, 12 }, string.format('%d%%   %.1fy', hp, dist(tgt)))
            imgui.PopStyleColor(1)
        end

        if pet_job_active() ~= 0 then
            local pi, pn, ph = pet_info()
            if pi then
                imgui.PushStyleColor(ImGuiCol_PlotHistogram, C.accent_darker)
                imgui.ProgressBar(ph / 100, { 234, 12 }, string.format('%s   %d%%', pn, ph))
                imgui.PopStyleColor(1)
            else
                imgui.TextDisabled('Pet: none')
            end
        end

        imgui.Separator()
        local shown = 0
        for _, m in ipairs(mobs) do
            if cfg.selected[m.name] and shown < 3 then
                imgui.Text(string.format('%s x%d (%.0fy)', m.name, m.count, m.nearest))
                shown = shown + 1
            end
        end
        if shown == 0 then imgui.TextDisabled('No ticked monsters in range') end

        imgui.Separator()
        local hrs = stats.secs / 3600
        local rate = hrs > 0.003 and (stats.kills / hrs) or 0
        imgui.Text(string.format('Kills %d  (%.0f/hr)', stats.kills, rate))
        imgui.Text('Time ' .. fmt_time(stats.secs))
        imgui.SameLine()
        if imgui.SmallButton('Reset') then stats.kills, stats.secs = 0, 0 end
        imgui.Text(string.format('HP %d%%   MP %d%%', pty:GetMemberHPPercent(0), pty:GetMemberMPPercent(0)))
    end
    imgui.End()
    imgui.PopStyleColor(ncol)
    imgui.PopStyleVar(nvar)
end

local function draw_ui()
    if not ui_open[1] then return end
    if cfg.compact then draw_compact(); return end
    local ncol, nvar = push_theme()
    place_window()
    imgui.SetNextWindowSize({ 640, 460 }, ImGuiCond_FirstUseEver)
    if imgui.Begin('LuvlyGrinder v' .. addon.version .. '###LuvlyGrinderCfg', ui_open, ImGuiWindowFlags_NoCollapse) then
        -- Always-visible status strip
        local en = { running }
        if imgui.Checkbox('Enabled', en) then
            set_running(en[1])
        end
        imgui.SameLine()
        if imgui.Button('Compact view') then cfg.compact = true; mark_dirty() end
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
    if running and stats.last then stats.secs = stats.secs + math.min(now - stats.last, 1) end
    stats.last = now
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

-- Action packets: know when we're casting (so we don't walk and interrupt it) and when our swings go off.
-- Bits are packed low bit first; pos counts from the start of the packet.
local function pbits(s, pos, len)
    local v = 0
    for k = 0, len - 1 do
        local p = pos + k
        local byte = s:byte(math.floor(p / 8) + 1) or 0
        if bit.band(byte, bit.lshift(1, p % 8)) ~= 0 then v = v + 2 ^ k end
    end
    return v
end

ashita.events.register('packet_out', 'lg_packet_out', function(e)
    if not running then return end
    local now = os.clock()
    if e.id == 0x1A and e.size >= 12 then                    -- action: 0x03 = cast a spell, 0x10 = ranged attack
        local cat = (e.data:byte(0x0B) or 0) + (e.data:byte(0x0C) or 0) * 256
        if cat == 0x03 or cat == 0x10 then act.until_t = math.max(act.until_t, now + 3) end
    elseif e.id == 0x37 then                                  -- use an item
        act.until_t = math.max(act.until_t, now + 3)
    end
end)

ashita.events.register('packet_in', 'lg_packet_in', function(e)
    if e.id ~= 0x28 or not running then return end
    local ok = pcall(function()
        local d = e.data
        local actor = d:byte(6) + d:byte(7) * 0x100 + d:byte(8) * 0x10000 + d:byte(9) * 0x1000000
        if actor ~= mm():GetParty():GetMemberServerId(0) then return end
        local now, cat = os.clock(), pbits(d, 82, 4)
        if cat == 1 then                                      -- our melee round went off: we're in reach
            act.hit_t, act.hit_idx = now, tgt
            act.hit_d = tgt and dist(tgt) or nil
        elseif cat == 8 or cat == 9 or cat == 12 then         -- spell / item / ranged: started, or interrupted
            if pbits(d, 86, 16) == 28787 then act.until_t = now + 0.3
            else act.until_t = now + 15 end                   -- started: hold until it finishes (capped)
        elseif cat == 4 or cat == 5 or cat == 2 then          -- spell / item / ranged finished
            act.until_t = now + 0.3
        end
    end)
end)

ashita.events.register('command', 'lg_command', function(e)
    local args = e.command:args()
    if #args == 0 or args[1]:lower() ~= '/lg' then return end
    e.blocked = true
    local sub = (args[2] or ''):lower()
    if sub == 'start' then
        set_running(true)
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
    elseif sub == 'compact' then
        cfg.compact = not cfg.compact; mark_dirty(); ui_open[1] = true
    elseif sub == 'resetpos' then
        reset_pos = true; ui_open[1] = true
    elseif sub == 'buffs' then
        care_debug()
    elseif sub == 'pet' then
        pet_debug()
    elseif sub == 'tank' then
        tank_debug()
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
