addon.name = 'vanadice'
addon.author = 'Hexxys'
addon.version = '1.0.0'
addon.desc = 'Phantom Roll totals, lucky numbers and Double-Up odds for Corsair.'

require('common')
local settings = require('settings')
local clock = require('socket').gettime
local chat = require('chat')
local im = require('imgui')
local tracker = require('vdstate')
local hud = require('vdhud')
local menu = require('vdmenu')
local cfg = settings.load(menu.defaults())
local ui, state = menu.new(), tracker.new()
local nextPoll = 0

local function save()
    settings.save()
    ui.dirty = false
end

settings.register('settings','vanadice_settings',function(nextCfg)
    cfg, ui, state = nextCfg, menu.new(), tracker.new()
    nextPoll = 0
end)

ashita.events.register('command','vanadice_command',function(e)
    local name,args = e.command:lower():match('^%s*(%S+)%s*(.-)%s*$')
    if name ~= '/vanadice' and name ~= '/vd' then return end
    e.blocked = true
    if not settings.logged_in then return end
    if args == '' or args == 'settings' then
        ui.open[1], ui.preview, ui.page = not ui.open[1], false, 'Display'
    elseif args == 'rolls' then
        ui.open[1], ui.page = true, 'Rolls'
    elseif args == 'preview' then
        ui.open[1], ui.preview = true, not ui.preview
    elseif args == 'hide' or args == 'show' then
        cfg.visible, ui.preview, ui.dirty = args == 'show', false, true
    elseif args == 'lock' or args == 'unlock' then
        cfg.locked, ui.dirty = args == 'lock', true
    elseif args == 'resetpos' then
        cfg.x, cfg.y, ui.dirty = 30,260,true
    else
        print(chat.header('VanaDice'):append(chat.message(
            '/vd [settings | rolls | preview | show | hide | lock | unlock | resetpos]')))
    end
end)

local function character()
    local mem = AshitaCore:GetMemoryManager()
    local player, party = mem:GetPlayer(), mem:GetParty()
    if not player or not party then return end
    local zoning = player:GetIsZoning()
    if zoning == 1 or zoning == true then return end
    local actor = party:GetMemberServerId(0)
    if not actor or actor == 0 then return end
    return actor, player, party
end

ashita.events.register('packet_in','vanadice_action',function(e)
    if e.injected or e.blocked then return end
    if e.id == 0x00A or e.id == 0x00B then
        state = tracker.new()
        return
    end
    if e.id ~= 0x028 or not settings.logged_in then return end
    local actor = character()
    if not actor then return end
    local event = tracker.decode(e.data,actor)
    if not event then return end
    if state.actor ~= actor then state = tracker.new() end
    state.actor = actor
    if tracker.apply(state,event,clock()) then
        nextPoll, state.job = 0,nil
        ui.preview = false
    end
end)

ashita.events.register('d3d_present','vanadice_present',function()
    if not settings.logged_in then return end
    if not state.actor and not ui.open[1] and not ui.dirty then return end
    local now = clock()
    if state.actor then
        tracker.tick(state,now)
        if not state.current and #state.active == 0 then
            state = tracker.new()
        elseif now >= nextPoll or nextPoll-now > 1 then
            nextPoll = now+0.10
            local actor,player,party = character()
            if state.actor ~= actor then
                state = tracker.new()
            else
                tracker.poll(state,player:GetBuffs(),now)
                local roll = state.current and state.current.roll
                if cfg.retail and cfg.party and roll and roll.job then
                    state.job = tracker.partyJob(party,roll.job)
                end
            end
        end
    end
    if ui.open[1] then menu.render(ui,cfg) end
    hud.render(ui,cfg,state,now)
    if ui.dirty and not ui.drag and (not ui.open[1] or not im.IsAnyItemActive()) then save() end
end)

ashita.events.register('unload','vanadice_unload',function()
    if settings.logged_in and ui.dirty then save() end
end)
