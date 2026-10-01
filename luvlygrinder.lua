addon.name    = 'LuvlyGrinder'
addon.author  = 'Brax'
addon.version = '0.2'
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
    pull_range  = 17,                  -- stop and cast the pull spell at this distance
    melee_range = 3.5,                 -- close to this distance once engaged
    pull_cmd    = '/ma "Stone" <t>',   -- anything you like: /ma, /ja, /ra ...
    rest_start  = 55,                  -- don't start a fight below this HP%
    rest_stop   = 90,                  -- stop resting at this HP%
    use_mp      = true,                -- also rest on MP%
    mp_start    = 25,
    mp_stop     = 80,
    pull_wait   = 8,                   -- seconds to wait for the pull to take before retrying
    max_pulls   = 3,                   -- give up on a mob after this many failed pulls
    ws_on       = false,
    ws_cmd      = '/ws "Fast Blade" <t>',
    ws_tp       = 1000,                -- fire the WS at or above this TP
    ws_min_hp   = 10,                  -- ...but not if the mob is already below this HP%
    leash_on    = false,
    leash_radius = 25,                 -- only hunt mobs this close to the anchor point
    selected    = T{},                 -- [mobName] = true
}
local cfg = settings.load(defaults)

local running  = false    -- bot on/off (never saved; always starts off)
local ui_open  = { true }
local mobs     = {}       -- grouped scan results for the UI
local blacklist = {}      -- [index] = os.clock() expiry
local anchor   = nil      -- { x, z, zone } -- not saved (it's per-spot, per-zone)

local state    = 'idle'   -- idle | rest | approach | pull | fight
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
    for j = 0, 17 do
        if pty:GetMemberIsActive(j) == 1 then
            ids[bit.band(pty:GetMemberServerId(j), 0xFFFFFF)] = true
        end
    end
    return ids
end

-- returns: 'free' | 'ours' | 'theirs'
local function claim_of(i, ids)
    local c = mm():GetEntity():GetClaimStatus(i)
    if c == 0 then return 'free' end
    return ids[bit.band(c, 0xFFFFFF)] and 'ours' or 'theirs'
end

local function alive(i)
    local ent = mm():GetEntity()
    if ent:GetHPPercent(i) <= 0 or ent:GetStatus(i) >= 2 then return false end
    local ok, flags = pcall(function() return ent:GetRenderFlags0(i) end)
    if ok and type(flags) == 'number' and bit.band(flags, 0x200) == 0 then return false end
    return true
end

-- Anchor ("stay near this spot") ------------------------------------------------
local function my_zone() return mm():GetParty():GetMemberZone(0) end

local function set_anchor()
    local pty, ent = mm():GetParty(), mm():GetEntity()
    local me = pty:GetMemberTargetIndex(0)
    if me == 0 then return end
    anchor = { x = ent:GetLocalPositionX(me), z = ent:GetLocalPositionZ(me), zone = my_zone() }
end

local function anchor_dist(i)
    if not (cfg.leash_on and anchor) or anchor.zone ~= my_zone() then return nil end
    local ent = mm():GetEntity()
    local dx, dz = ent:GetLocalPositionX(i) - anchor.x, ent:GetLocalPositionZ(i) - anchor.z
    return math.sqrt(dx * dx + dz * dz)
end

--------------------------------------------------------------------------------
-- Scanning
--------------------------------------------------------------------------------
local function scan()
    local ent, ids = mm():GetEntity(), party_ids()
    local groups, cands = {}, {}
    for i = 1, 0x3FF do
        if bit.band(ent:GetSpawnFlags(i), 0x10) ~= 0 and alive(i) then
            local name = ent:GetName(i)
            local d = dist(i)
            if name and name ~= '' and d <= cfg.scan_radius then
                local g = groups[name] or { name = name, count = 0, nearest = 999 }
                g.count = g.count + 1
                g.nearest = math.min(g.nearest, d)
                groups[name] = g
                cands[#cands + 1] = { index = i, name = name, d = d, claim = claim_of(i, ids), ad = anchor_dist(i) }
            end
        end
    end
    mobs = {}
    for _, g in pairs(groups) do mobs[#mobs + 1] = g end
    table.sort(mobs, function(a, b) return a.nearest < b.nearest end)
    return cands
end

-- Mobs already fighting us/party first (adds), then nearest unclaimed.
local function pick_target()
    local best
    local now = os.clock()
    for _, c in ipairs(scan()) do
        local in_leash = c.claim == 'ours' or c.ad == nil or c.ad <= cfg.leash_radius
        if cfg.selected[c.name] and c.claim ~= 'theirs' and in_leash and (blacklist[c.index] or 0) < now then
            local score = c.d - (c.claim == 'ours' and 1000 or 0)
            if not best or score < best.score then best = { index = c.index, score = score, claim = c.claim } end
        end
    end
    if not best then return nil end
    return best.index, best.claim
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

    -- Resting -----------------------------------------------------------------
    if state == 'rest' then
        local done = hpp >= cfg.rest_stop and (not cfg.use_mp or mpp >= cfg.mp_stop)
        if done then
            if mystat == 33 then cmd('/heal off') end
            set_state('idle')
        elseif mystat == 1 then
            set_state('idle')                  -- something hit us; go deal with it
        elseif mystat ~= 33 and now - t_state > 2 then
            cmd('/heal on'); t_state = now
        end
        return
    end

    local need_rest = hpp < cfg.rest_start or (cfg.use_mp and mpp < cfg.mp_start)

    -- Idle: rest or choose a target ----------------------------------------------
    if state == 'idle' then
        local t, tclaim = pick_target()
        if need_rest and tclaim ~= 'ours' then
            -- Low HP/MP and nothing is attacking us: don't start another fight.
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
        if tgt then pulls = 0; set_state('approach') end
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

    if state == 'approach' then
        if need_rest and claim == 'free' then      -- HP/MP dipped before we pulled: back off and rest
            stop_move(); tgt = nil; set_state('idle'); return
        end
        if d <= cfg.pull_range then
            if following then stop_move(); return end   -- let the run actually stop before casting
            set_target(tgt)
            cmd(cfg.pull_cmd)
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
        if mystat ~= 1 and now - last_attack > 2 then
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
        if cfg.ws_on and mystat == 1 and not following and d <= cfg.melee_range + 1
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

local function draw_ui()
    if not ui_open[1] then return end
    imgui.SetNextWindowSize({ 420, 0 }, ImGuiCond_FirstUseEver)
    if imgui.Begin('LuvlyGrinder', ui_open, ImGuiWindowFlags_AlwaysAutoResize) then
        local en = { running }
        if imgui.Checkbox('Enabled', en) then
            if en[1] then running = true else stop_all() end
        end
        imgui.SameLine(); imgui.Text('State: ' .. state)
        imgui.Separator()

        imgui.Text('Nearby monsters (tick to hunt)')
        if #mobs == 0 then imgui.TextDisabled('none in range') end
        for _, m in ipairs(mobs) do
            local c = { cfg.selected[m.name] == true }
            local label = string.format('%s  x%d  (nearest %.1fy)###mob_%s', m.name, m.count, m.nearest, m.name)
            if imgui.Checkbox(label, c) then cfg.selected[m.name] = c[1] or nil; mark_dirty() end
        end
        imgui.Separator()

        slider('Scan radius', 'scan_radius', 5, 50)
        slider('Pull range', 'pull_range', 5, 20)
        textbox('Pull command', 'pull_cmd')
        imgui.Separator()

        slider('Rest below HP%', 'rest_start', 5, 95)
        slider('Rest until HP%', 'rest_stop', 10, 100)
        if check('Also rest on MP', 'use_mp') then
            slider('Rest below MP%', 'mp_start', 0, 95)
            slider('Rest until MP%', 'mp_stop', 10, 100)
        end
        imgui.Separator()

        if check('Use weapon skill', 'ws_on') then
            textbox('WS command', 'ws_cmd')
            slider('WS at TP', 'ws_tp', 1000, 3000)
            slider('Skip WS if mob HP% below', 'ws_min_hp', 0, 90)
        end
        imgui.Separator()

        if check('Stay near a spot', 'leash_on') then
            slider('Radius from anchor', 'leash_radius', 5, 60)
            if imgui.Button('Set anchor here') then set_anchor() end
            imgui.SameLine()
            if anchor and anchor.zone == my_zone() then
                imgui.Text(string.format('anchor: %.0f, %.0f', anchor.x, anchor.z))
            else
                imgui.TextDisabled('no anchor set (limit is ignored)')
            end
        end
    end
    imgui.End()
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
    else
        ui_open[1] = not ui_open[1]
    end
end)

ashita.events.register('unload', 'lg_unload', function()
    stop_move()
    settings.save()
end)