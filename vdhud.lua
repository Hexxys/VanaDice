local im = require('imgui')
local bit = require('bit')
local rolls = require('vdrolls')
local H = {}
local flags = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_NoMove,
    ImGuiWindowFlags_NoSavedSettings, ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav)

local pips = {
    {{0,0}},
    {{-1,-1},{1,1}},
    {{-1,-1},{0,0},{1,1}},
    {{-1,-1},{1,-1},{-1,1},{1,1}},
    {{-1,-1},{1,-1},{0,0},{-1,1},{1,1}},
    {{-1,-1},{1,-1},{-1,0},{1,0},{-1,1},{1,1}},
}
local labels = {normal='', lucky='Lucky', unlucky='Unlucky', eleven='XI', bust='Bust'}

local function faceText(face)
    if face.kind == 'bust' then return 'BUST' end
    if face.kind == 'eleven' then return 'XI' end
    local mark = face.kind == 'lucky' and '*' or face.kind == 'unlucky' and '!' or ''
    return face.total .. mark
end

local function drawForecast(draw, c, x, y, w, line, f)
    local function text(px, py, key, label)
        draw:AddText({px,py}, im.GetColorU32(c[key]), label)
    end
    local gap = math.ceil(line * 0.28)
    local cell = (w - gap*5) / 6
    local h = line*3
    for die,face in ipairs(f.faces) do
        local left = x + (die-1)*(cell+gap)
        local mid, ink = left+cell/2, im.GetColorU32(c[face.kind])
        draw:AddRectFilled({left,y},{left+cell,y+h},im.GetColorU32(c.tile),4)
        for _, p in ipairs(pips[die]) do
            draw:AddCircleFilled({mid+p[1]*line*.39, y+line*(.90+p[2]*.39)},line*.125,ink,12)
        end
        local label = faceText(face)
        text(mid-im.CalcTextSize(label)/2, y+line*1.78, face.kind, label)
    end
    if f.snake then
        local face = f.faces[1]
        local outcome = 'Next total  ' .. face.total
        if f.possibleXI then outcome = outcome .. '  or XI with merits'
        elseif face.kind ~= 'normal' then outcome = outcome .. '  ' .. labels[face.kind] end
        text(x+cell+gap*3,y+line*.35,'lucky','Snake Eye')
        text(x+cell+gap*3,y+line*1.63,face.kind,outcome)
    end
    local by = y+h+gap*2
    local boundary = x+w*f.safe/#f.faces
    if f.safe > 0 then draw:AddRectFilled({x,by},{boundary,by+gap},im.GetColorU32(c.lucky),2) end
    if f.bust > 0 then draw:AddRectFilled({boundary,by},{x+w,by+gap},im.GetColorU32(c.bust),2) end
    local risk = 'Bust  ' .. f.bustText
    text(x,by+gap*2,'lucky','Safe  ' .. f.safeText)
    text(x+w-im.CalcTextSize(risk),by+gap*2,f.bust > 0 and 'bust' or 'muted',risk)
end

local badgeScale = 1.7
local function drawBadge(draw, c, x, y, width, height, badge)
    draw:AddRectFilled({x,y},{x+width,y+height},im.GetColorU32(c.tile),5)
    im.PushFont(im.GetFont(), im.GetFontSize()*badgeScale)
    local tw,th = im.CalcTextSize(badge.text)
    draw:AddText({x+(width-tw)/2,y+(height-th)/2},im.GetColorU32(c[badge.kind]),badge.text)
    im.PopFont()
end

local function sample(ui, now)
    local r = {roll=ui.example, total=ui.total, sequence=tostring(ui.total),
        finished=ui.total==11, deadline=now+32}
    return {current=r, snake=ui.snake, active={r,
        {roll=rolls.byId[ui.example.id == 108 and 105 or 108], total=4}}}
end

function H.render(ui, cfg, state, now)
    if ui.preview then state = sample(ui,now)
    elseif not cfg.visible then ui.drag = nil; return end
    local r = state.current
    local extras = {}
    if cfg.active then
        for _,a in ipairs(state.active) do
            if a ~= r then extras[#extras+1] = a end
        end
    end
    if not r and #extras == 0 then ui.drag = nil; return end

    im.PushFont(im.GetFont(), im.GetFontSize()*cfg.scale)
    local c, line = cfg.colors, im.GetTextLineHeight()
    local gap = math.ceil(line*.28)
    local badgeHeight = 2*line+gap
    local badgeWidth = math.ceil(math.max(badgeHeight,im.CalcTextSize('10')*badgeScale+gap*2))
    local indent = badgeWidth+gap*2
    local w = math.ceil(math.max(im.CalcTextSize('BUST')*6+gap*17,
        im.CalcTextSize("Companion's Roll   Double-Up 45s")+math.max(line*4,indent),
        im.CalcTextSize('Lucky: 5   Unlucky: 10')+indent))
    local rows, h, badge = {}, 0
    local function row(left, ink, right, accent, inset)
        rows[#rows+1] = {top=h, left=left, ink=ink, right=right, accent=accent, inset=inset}
        h = h+line+gap
    end
    if ui.preview then row('PREVIEW','eleven') end
    if r then
        local roll = r.roll
        local kind = r.bust and 'bust' or rolls.kind(roll,r.total)
        local status = r.finished and '' or labels[kind]
        local seconds = r.deadline and math.max(0,math.ceil(r.deadline-now))
        local timer = 'Double-Up ' .. (seconds and seconds .. 's' or '?')
        badge = {top=h, text=r.bust and 'X' or tostring(r.total), kind=kind}
        local title = r.finished and (r.bust and 'BUST' or 'XI  /  Perfect') or timer
        local color = r.finished and kind or (seconds and seconds <= 5 and 'unlucky' or 'muted')
        row(roll.name,'normal',title,color,indent)
        row('Lucky: ' .. roll.lucky,'lucky','Unlucky: ' .. roll.unlucky,'unlucky',indent)
        h = h+gap
        if cfg.history and not r.bust then
            local seq = r.sequence
            if im.CalcTextSize(seq)+im.CalcTextSize(status)+gap*3 > w then
                seq = '... ' .. seq:sub(-21)
            end
            row(seq,'muted',status,kind)
        end
        if kind == 'lucky' and not cfg.retail then
            -- A lucky roll is second only to XI. This comparison needs no
            -- job, level or equipment potency table.
            local reachable = not state.snake and r.total == 5
            row(reachable and 'Only a 6 can improve this roll' or 'No higher buff on the next die','lucky')
        end
        if cfg.retail and cfg.party and roll.job then
            row('Matching job','muted',roll.jobName .. '  ' .. (state.job or 'unknown'),'normal')
        end
        if not r.finished then
            if r.snake ~= state.snake or r.retail ~= cfg.retail or not r.forecast then
                r.snake, r.retail = state.snake, cfg.retail
                r.forecast = rolls.forecast(roll,r.total,state.snake,cfg.retail)
            end
            h = h+gap
            rows[#rows+1] = {top=h, forecast=r.forecast}
            h = h+line*4+gap*5
        end
    end
    if #extras > 0 then
        if r then h = h+gap end
        row('ACTIVE ROLLS','muted')
        for _,a in ipairs(extras) do
            local kind = rolls.kind(a.roll,a.total)
            local value = labels[kind] .. '  ' .. a.total
            if kind == 'lucky' or kind == 'unlucky' then value = labels[kind] .. ': ' .. a.total end
            row(a.roll.name,'normal',value,kind)
        end
    end

    im.PushStyleColor(ImGuiCol_WindowBg,c.background)
    im.PushStyleVar(ImGuiStyleVar_WindowPadding,{10,8})
    im.PushStyleVar(ImGuiStyleVar_WindowRounding,8)
    im.PushStyleVar(ImGuiStyleVar_WindowBorderSize,0)
    im.SetNextWindowPos({cfg.x,cfg.y},ImGuiCond_Always)
    im.SetNextWindowSize({w+20,math.ceil(h+16)},ImGuiCond_Always)
    if im.Begin('VanaDice##hud',ui.shown,cfg.locked and bit.bor(flags,ImGuiWindowFlags_NoInputs) or flags) then
        local x,y = im.GetCursorScreenPos()
        local draw = im.GetWindowDrawList()
        if badge then drawBadge(draw,c,x,y+badge.top,badgeWidth,badgeHeight,badge) end
        for _,v in ipairs(rows) do
            local top, left = y+v.top, x+(v.inset or 0)
            if v.forecast then
                drawForecast(draw,c,x,top,w,line,v.forecast)
            else
                draw:AddText({left,top},im.GetColorU32(c[v.ink]),v.left)
                if v.right then
                    draw:AddText({x+w-im.CalcTextSize(v.right),top},im.GetColorU32(c[v.accent]),v.right)
                end
            end
        end
        im.InvisibleButton('##move',{w,h})
        if not cfg.locked and im.IsItemClicked(1) then ui.open[1] = true end
        if not cfg.locked and im.IsItemActive() then
            local mx,my = im.GetMousePos()
            if not ui.drag then ui.drag = {mx-cfg.x,my-cfg.y} end
            cfg.x, cfg.y = math.max(0,math.floor(mx-ui.drag[1])), math.max(0,math.floor(my-ui.drag[2]))
            ui.dirty = true
        else ui.drag = nil end
    end
    im.End()
    im.PopStyleVar(3)
    im.PopStyleColor()
    im.PopFont()
end

return H
