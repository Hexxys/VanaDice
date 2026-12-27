-- From the repository root: luajit tests/run.lua
local R = require('vdrolls')
local S = require('vdstate')
local chaos = R.byId[105]
local cases = 0
local function eq(actual,expected)
    cases = cases+1
    assert(actual == expected, ('expected %s, got %s'):format(tostring(expected),tostring(actual)))
end

local horizon = {
    [98]='49/5/9',[99]='26/3/7',[100]='17/3/7',[101]='55/5/9',[102]='46/4/8',[103]='43/5/9',
    [104]='37/3/7',[105]='11/4/8',[106]='31/4/8',[107]='23/2/6',[108]='8/4/8',[109]='34/2/6',
    [110]='5/4/8',[111]='52/4/8',[112]='40/5/9',[113]='14/2/6',[114]='75/5/9',[115]='20/3/7',
}
local buffs = {}
eq(#R.list,31)
for _,roll in ipairs(R.list) do
    eq(R.byId[roll.id],roll)
    eq(buffs[roll.buff],nil)
    buffs[roll.buff] = true
    if horizon[roll.id] then
        eq(table.concat({roll.level,roll.lucky,roll.unlucky},'/'),horizon[roll.id])
        horizon[roll.id] = nil
    else eq(roll.level,nil) end
    for n=1,10 do
        local f = R.forecast(roll,n,false,false)
        eq(#f.faces,6)
        eq(f.bust,math.max(0,n-5))
        eq(f.safe+f.bust,6)
        for die,face in ipairs(f.faces) do
            local t = n+die
            eq(face.total,t)
            eq(face.kind,t > 11 and 'bust' or t == 11 and 'eleven' or t == roll.lucky and 'lucky'
                or t == roll.unlucky and 'unlucky' or 'normal')
        end
        local snake = R.forecast(roll,n,true,false)
        eq(#snake.faces,1)
        eq(snake.faces[1].total,n+1)
        eq(snake.safeText,'100%')
        eq(snake.possibleXI,false)
        eq(R.forecast(roll,n,true,true).possibleXI,n>=5 and n<10)
    end
    eq(R.forecast(roll,11,false),nil)
end
eq(next(horizon),nil)
eq(R.forecast(chaos,7,false).safeText,'66.7%')
eq(R.forecast(chaos,7,false).bustText,'33.3%')
eq(R.forecast(chaos,10,false).bustText,'83.3%')
eq(R.match(R.byId[108],'hunters',false),true)
eq(R.match(R.byId[108],'Ranged',false),true)
eq(R.match(R.byId[117],'',false),false)
eq(R.match(R.byId[117],'SCH',true),true)

-- Construct binary action fixtures with independent field offsets. Include
-- both optional effects before the primary result and multiple party targets.
local me = 0x12345678
local function packet(id,n,msg,actor,category)
    local bytes = {}
    local function put(pos,bits,value)
        for i=pos,pos+bits-1 do
            local k = math.floor(i/8)+1
            bytes[k] = (bytes[k] or 0) + (value%2)*2^(i%8)
            value = math.floor(value/2)
        end
    end
    put(40,32,actor or me)
    put(72,10,3)
    put(82,4,category or 6)
    put(86,16,id)
    local function target(pos,sid,total,message,extra)
        put(pos,32,sid)
        put(pos+32,4,1)
        put(pos+63,17,total)
        put(pos+80,10,message)
        if extra then
            put(pos+121,1,1)
            put(pos+159,1,1)
            return pos+194
        end
        return pos+123
    end
    local pos = target(150,me+1,0,421,true)
    pos = target(pos,me,n,msg)
    pos = target(pos,me+2,0,421)
    local out = {}
    for i=1,math.ceil(pos/8) do out[i] = string.char(bytes[i] or 0) end
    return table.concat(out)
end
local initial = packet(105,3,420)
local double = packet(105,7,424)
local busted = packet(105,0,426)
eq(S.decode(initial,me).total,3)
eq(S.decode(double,me).initial,false)
eq(S.decode(busted,me).bust,true)
eq(S.decode(initial,me+1),nil)
eq(S.decode(packet(105,3,420,me,3),me),nil)
eq(S.decode(packet(90,3,420),me),nil)
for _,msg in ipairs({421,422,423,425,427,428,429}) do eq(S.decode(packet(105,4,msg),me),nil) end
for i=0,#initial-1 do eq(S.decode(initial:sub(1,i),me),nil) end

local s = S.new()
local function apply(data,now) return S.apply(s,S.decode(data,me),now) end
apply(initial,10)
S.poll(s,{},10.5)
eq(s.current.deadline,55)
S.poll(s,{317,308,357},11)
eq(s.snake,true)
apply(packet(123,4,424),12)
S.poll(s,{317,308,357},12.1)
eq(s.snake,false)
S.poll(s,{317,308},13)
apply(double,15)
apply(double,16)
eq(s.current.sequence,'3 + 1 + 3')
eq(#s.active,1)
eq(s.current.deadline,55)
S.tick(s,55)
eq(s.current,nil)
eq(#s.active,1)
apply(packet(108,5,420),60)
S.poll(s,{317,320,308},61)
eq(#s.active,2)
apply(packet(108,11,424),62)
eq(s.current.finished,true)
S.poll(s,{317,320},63)
S.tick(s,65)
eq(s.current,nil)
eq(#s.active,2)
S.poll(s,{320},66)
eq(#s.active,1)
apply(initial,70)
apply(double,71)
apply(busted,72)
eq(s.current.total,nil)
eq(s.current.bust,true)
eq(#s.active,1)
S.tick(s,75)
eq(s.current,nil)
S.poll(s,{},76)
eq(#s.active,0)
apply(double,80)
eq(s.current.deadline,nil)
S.poll(s,{317,308},81)
S.poll(s,{317},82)
eq(s.current,nil)
apply(initial,90)
S.poll(s,{},93)
eq(s.current,nil)
eq(#s.active,0)
eq(apply(packet(105,0,420),94),nil)
apply(initial,95)
apply(packet(105,12,424),96)
eq(s.current.bust,true)
eq(#s.active,0)
local party = {
    GetMemberServerId=function() return me end,
    GetMemberIsActive=function(_,i) assert(i<=5); return i==1 and 1 or 0 end,
    GetMemberMainJob=function(_,i) return i==0 and 17 or 8 end,
}
eq(S.partyJob(party,8),'in party')
eq(S.partyJob(party,11),'absent')

-- Smoke-test Ashita callbacks, menu pages and draw-list layout outside FFXI.
local log, hooks, cfg, onChange, now, clicks = {}, {}, nil, nil, 100, {}
local function yes() return true end
local function noop() end
local function click(label)
    if clicks[label] then clicks[label]=nil; return true end
    return false
end
local width,height,stack = 0,0,0
local function push() stack=stack+1 end
local function pop(n) stack=stack-(n or 1); assert(stack>=0) end
local function point(p)
    assert(p[1]>=0 and p[1]<=width and p[2]>=0 and p[2]<=height,table.concat(p,','))
end
local fonts = {16}
local function fontSize() return fonts[#fonts] end
local function pushFont(_,value) push(); fonts[#fonts+1]=value end
local function popFont() pop(); table.remove(fonts) end
local function size(s) return #s*fontSize()/2,fontSize() end
local box, badgeText
local draw = {
    AddText=function(_,p,_,str)
        point(p)
        local w,h = size(str)
        point({p[1]+w,p[2]+h})
        if #fonts == 3 then
            local a,b = box[1],box[2]
            assert(p[1]>=a[1] and p[2]>=a[2] and p[1]+w<=b[1] and p[2]+h<=b[2])
            assert(math.abs(2*p[1]+w-a[1]-b[1])<0.01 and math.abs(2*p[2]+h-a[2]-b[2])<0.01)
            assert(h>fonts[2]*1.5)
            badgeText = str
        end
        log[str]=true
    end,
    AddCircleFilled=function(_,p) point(p) end,
    AddRectFilled=function(_,p,q) point(p); point(q); box={p,q} end,
}
local im = {
    Begin=yes, End=noop, BeginChild=yes, EndChild=noop, SameLine=noop, Separator=noop,
    GetFont=noop, GetFontSize=fontSize, GetTextLineHeight=fontSize,
    GetTextLineHeightWithSpacing=function() return 20 end, CalcTextSize=size, GetColorU32=function(c) assert(c); return 1 end,
    PushFont=pushFont, PopFont=popFont, PushStyleColor=push, PopStyleColor=pop, PushStyleVar=push, PopStyleVar=pop,
    SetNextWindowSize=function(sizes) width,height=unpack(sizes) end, SetNextWindowPos=noop,
    GetCursorScreenPos=function() return 10,8 end, GetWindowDrawList=function() return draw end,
    InvisibleButton=noop, IsItemClicked=noop, IsItemActive=noop, IsAnyItemActive=noop,
    SetNextItemWidth=noop, Button=click, Checkbox=noop, TextUnformatted=function(str) log[str]=true end,
    SliderInt=noop,SliderFloat=noop,BeginCombo=yes,EndCombo=noop,Selectable=click,
    TextColored=noop, InputTextWithHint=noop, ColorButton=noop, ColorEdit4=noop,
    PushID=push,PopID=pop,BeginPopup=noop,
}
for _,name in ipairs({'WindowFlags_NoDecoration','WindowFlags_NoMove','WindowFlags_NoSavedSettings',
    'WindowFlags_NoFocusOnAppearing','WindowFlags_NoNav','WindowFlags_NoInputs','WindowFlags_AlwaysAutoResize',
    'Col_WindowBg','Col_Button','StyleVar_WindowPadding','StyleVar_WindowRounding','StyleVar_WindowBorderSize',
    'Cond_Always','SliderFlags_AlwaysClamp','ColorEditFlags_AlphaBar','ColorEditFlags_NoPicker',
    'ColorEditFlags_NoSmallPreview'}) do _G['ImGui'..name]=1 end
addon = {}
T = function(t) return t end
ashita = {events={register=function(event,_,fn) hooks[event]=fn end}}
local player = {GetIsZoning=function() return 0 end, GetBuffs=function() return {317,308} end}
local mem = {GetPlayer=function() return player end, GetParty=function() return party end}
AshitaCore = {GetMemoryManager=function() return mem end}
package.loaded.common = true
package.loaded.imgui = im
package.loaded.settings = {logged_in=true,load=function(t) cfg=t; return t end,save=noop,
    register=function(_,_,fn) onChange=fn end}
package.loaded.chat = {}
package.loaded.socket = {gettime=function() return now end}
dofile('vanadice.lua')
eq(addon.version,'1.0.0')
eq(addon.author,'Hexxys')
local function frame()
    log = {}
    hooks.d3d_present()
    eq(stack,0)
end
local function command(text)
    local e = {command=text}
    hooks.command(e)
    eq(e.blocked,true)
    frame()
end
command('/vd preview')
eq(log.PREVIEW,true)
eq(log['Bust  33.3%'],true)
command('/vanadice rolls')
clicks["Evoker's Roll"]=true
frame()
eq(log["Evoker's Roll"],true)
clicks.Colors=true
frame()
clicks.Display,clicks.Retail=true,true
frame()
eq(cfg.retail,true)
hooks.packet_in({id=0x028,data=initial,injected=true})
frame()
eq(log.PREVIEW,true)
hooks.packet_in({id=0x028,data=initial})
frame()
eq(log.PREVIEW,nil)
eq(log['Chaos Roll'],true)
eq(log['DRK  in party'],true)
eq(log['Double-Up 45s'],true)
now=111
hooks.packet_in({id=0x028,data=double})
frame()
eq(log['Double-Up 34s'],true)
eq(log['3 + 4'],true)
eq(log['Lucky: 4'],true)
eq(log['Unlucky: 8'],true)
eq(log['Safe  66.7%'],true)
eq(log['Bust  33.3%'],true)
player.GetBuffs=function() return {317,308,357} end
now=112
frame()
eq(log['Snake Eye'],true)
eq(log['Unlucky: 8'],true)
eq(log['Safe  100%'],true)
eq(log['Bust  0%'],true)
command('/vd hide')
eq(log['Chaos Roll'],nil)
command('/vd show')
eq(log['Chaos Roll'],true)
command('/vd lock')
eq(cfg.locked,true)
hooks.packet_in({id=0x028,data=busted})
frame()
eq(log.BUST,true)
eq(log['Unlucky: 8'],true)
hooks.packet_in({id=0x00A})
frame()
eq(log['Chaos Roll'],nil)
onChange(cfg)
frame()
eq(next(log),nil)
local ui = require('vdmenu').new()
local hud = require('vdhud')
ui.preview,cfg.active=true,true
for _,scale in ipairs({0.75,1,2}) do
    cfg.scale = scale
    for _,n in ipairs({1,10,11}) do
        ui.total,log,badgeText = n,{},nil
        hud.render(ui,cfg,{},now)
        eq(badgeText,tostring(n))
        eq(log['Lucky: 4'],true)
        eq(log['Unlucky: 8'],true)
        eq(log['Lucky* 4'],nil)
        eq(log['Unlucky! 8'],nil)
        eq(#fonts,1)
    end
end
cfg.scale = 1
for _,roll in ipairs(R.list) do
    ui.example=roll
    for n=1,11 do
        for _,snake in ipairs({false,true}) do
            ui.total,ui.snake=n,snake
            hud.render(ui,cfg,{},now)
            eq(stack,0)
        end
    end
end
cfg.retail = false
ui.total,ui.snake,ui.example = 4,false,chaos
log = {}
hud.render(ui,cfg,{},now)
eq(log['No higher buff on the next die'],true)
ui.total,ui.example = 5,R.byId[112]
log = {}
hud.render(ui,cfg,{},now)
eq(log['Only a 6 can improve this roll'],true)
ui.snake = true
log = {}
hud.render(ui,cfg,{},now)
eq(log['No higher buff on the next die'],true)
hooks.unload()
print(('VanaDice: %d checks passed'):format(cases))
