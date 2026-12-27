local rolls = require('vdrolls')
local S = {}
local WINDOW, LINGER, GRACE = 45, 3, 2

-- Decode only a local job ability result. Party-wide roll packets contain
-- multiple targets, but the total is reported once in the primary message.
function S.decode(data, actor)
    if type(data) ~= 'string' or #data < 35 or not actor or actor == 0 then return end
    local pos, limit = 40, #data * 8
    local function take(n)
        if pos+n > limit then pos = limit+1; return 0 end
        local start, offset = math.floor(pos/8)+1, pos%8
        local value = 0
        for i = math.floor((pos+n-1)/8)+1, start, -1 do
            value = value*256 + data:byte(i)
        end
        pos = pos+n
        return math.floor(value / 2^offset) % 2^n
    end
    if take(32) ~= actor then return end
    local targets = take(10)
    local category = take(4)
    if targets == 0 or (category ~= 6 and category ~= 14 and category ~= 15) then return end
    local id = take(16)
    if not rolls.byId[id] and id ~= 123 then return end
    pos = pos+48
    local result
    for i=1,targets do
        local target, actions = take(32), take(4)
        for j=1,actions do
            pos = pos+27
            local n, msg = take(17), take(10)
            pos = pos+31
            if take(1) == 1 then pos = pos+37 end
            if take(1) == 1 then pos = pos+34 end
            if pos > limit then return end
            if target ~= 0 and (msg == 420 or msg == 424 or msg == 426) then
                if not result or target == actor then
                    result = {id = id, total = n, initial = msg == 420, bust = msg == 426}
                end
            end
        end
        if pos > limit then return end
    end
    return result
end

function S.new()
    return { active = {}, snake = false }
end

local function remove(s, id)
    for i=#s.active,1,-1 do
        if s.active[i].roll.id == id then table.remove(s.active,i) end
    end
end

-- A Double-Up reports the cumulative total. Never restart the original clock.
function S.apply(s, event, now)
    local prev = s.current
    local id, n = event.id, event.total
    if id == 123 and prev and not event.initial and not prev.finished then id = prev.roll.id end
    local roll = rolls.byId[id]
    if not roll then return end
    if not event.bust and (n < 1 or n > 17 or (event.initial and n > 6)) then return end
    local bust = event.bust or n > 11
    local continuation = prev and prev.roll == roll and not event.initial and not prev.finished
    if continuation and not bust and n <= prev.total then return end
    if prev and prev.roll == roll and not event.initial and prev.finished then return end

    local r = {roll = roll, total = n, updated = now, bust = bust}
    if continuation then
        r.deadline, r.seenChance = prev.deadline, prev.seenChance
        r.seenBuff = prev.seenBuff
    elseif event.initial then
        r.deadline = now + WINDOW
    end
    if bust then
        -- A Bust message need not include the final die or total.
        if n < 12 or n > 17 then r.total = nil end
    end
    if continuation and r.total and n - prev.total <= 6 then
        r.sequence = prev.sequence .. ' + ' .. (n - prev.total)
    else
        r.sequence = r.total and tostring(n) or ''
    end
    r.finished = bust or n == 11
    remove(s,id)
    if not bust then table.insert(s.active,1,r) end
    s.current = r
    -- The client may still have Snake Eye for a few frames after consuming it.
    if s.snake then s.consumed = true end
    s.snake = false
    return true
end

function S.poll(s, buffs, now)
    if not buffs then return end
    local up = {}
    for i=1,32 do
        local id = buffs[i]
        if id and id > 0 and id ~= 255 then up[id] = true end
    end
    if not up[357] then s.consumed = nil end
    s.snake = up[357] == true and not s.consumed
    for i=#s.active,1,-1 do
        local r = s.active[i]
        if up[r.roll.buff] then
            r.seenBuff = true
        elseif r.seenBuff or now-r.updated >= GRACE then
            table.remove(s.active,i)
            if s.current == r and not r.finished then s.current = nil end
        end
    end
    local r = s.current
    if r and not r.finished then
        if up[308] then
            r.seenChance = true
        elseif r.seenChance or now-r.updated >= GRACE then
            s.current = nil
        end
    end
end

function S.tick(s, now)
    local r = s.current
    if not r then return end
    if (r.finished and now >= r.updated + LINGER) or
       (not r.finished and r.deadline and now >= r.deadline) then
        s.current = nil
    end
end

function S.partyJob(party, job)
    local unknown = false
    for i=0,5 do
        if i == 0 or party:GetMemberIsActive(i) == 1 then
            local main = party:GetMemberMainJob(i)
            if main == job then return 'in party' end
            if not main or main == 0 then unknown = true end
        end
    end
    return unknown and 'unknown' or 'absent'
end

return S
