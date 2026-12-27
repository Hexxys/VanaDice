local im = require('imgui')
local bit = require('bit')
local rolls = require('vdrolls')
local M = {}
local palette = {
    {'background','Background',{0.040,0.063,0.095,0.94}},
    {'tile','Dice and total',{0.11,0.16,0.22,1}},
    {'normal','Text and dice',{0.94,0.96,1,1}},
    {'muted','Secondary text',{0.68,0.76,0.84,1}},
    {'lucky','Lucky / safe',{0.38,0.94,0.73,1}},
    {'unlucky','Unlucky',{1,0.76,0.33,1}},
    {'eleven','Eleven',{0.81,0.66,1,1}},
    {'bust','Bust',{1,0.46,0.46,1}},
}
local function copy(t) return T{unpack(t)} end

function M.defaults()
    local cfg = T{visible=true, locked=false, x=30, y=260, scale=1, history=true,
        active=false, retail=false, party=true, colors=T{}}
    for _,v in ipairs(palette) do cfg.colors[v[1]] = copy(v[3]) end
    return cfg
end

function M.new()
    return {open={false},shown={true},page='Display',query={''},preview=false,
        example=rolls.byId[105],total=7,snake=false}
end

local function check(ui, obj, key, label)
    local v = {obj[key]}
    if im.Checkbox(label,v) then
        obj[key] = v[1]
        if obj ~= ui then ui.dirty = true end
    end
end

local function swatch(label, color, flags)
    im.BeginGroup()
    im.TextUnformatted(label)
    local clicked = im.ColorButton(label, color, flags, { 88, 28 })
    im.EndGroup()
    return clicked
end

local function editColor(ui, colors, entry)
    local key, label, default = unpack(entry)
    local flags = ImGuiColorEditFlags_AlphaBar
    -- Ashita may share newly merged settings with its defaults. Replace on edit.
    local value = copy(colors[key])
    im.PushID(key)
    if im.ColorButton('##preview', value, flags) then
        ui.original = copy(value)
        im.OpenPopup('picker')
    end
    im.SameLine()
    im.SetNextItemWidth(175)
    local changed = im.ColorEdit4(label, value, bit.bor(flags, ImGuiColorEditFlags_NoPicker,
        ImGuiColorEditFlags_NoSmallPreview))
    if im.BeginPopup('picker') then
        im.TextUnformatted(label)
        im.SetNextItemWidth(280)
        if im.ColorPicker4('##picker', value, bit.bor(flags, ImGuiColorEditFlags_NoSidePreview,
            ImGuiColorEditFlags_NoLabel, ImGuiColorEditFlags_NoSmallPreview)) then
            changed = true
        end
        swatch('Current', value, flags)
        im.SameLine()
        if swatch('Original', ui.original, flags) then value, changed = copy(ui.original), true end
        im.SameLine()
        if swatch('Default', default, flags) then value, changed = copy(default), true end
        im.EndPopup()
    end
    if changed then colors[key], ui.dirty = value, true end
    im.PopID()
end

local function display(ui,cfg)
    check(ui,cfg,'visible','Show HUD while rolling')
    check(ui,cfg,'active','Keep my active rolls visible between rolls')
    check(ui,cfg,'history','Show roll sequence and result')
    check(ui,cfg,'locked','Lock position and let clicks pass through')
    if not cfg.locked then im.TextUnformatted('Drag the HUD to move it. Right-click for settings.') end
    local scale = {cfg.scale}
    im.SetNextItemWidth(190)
    if im.SliderFloat('HUD scale',scale,0.75,2,'%.2fx',ImGuiSliderFlags_AlwaysClamp) then
        cfg.scale, ui.dirty = scale[1],true
    end
    if im.Button('Reset position') then cfg.x,cfg.y,ui.dirty = 30,260,true end
    im.Separator()
    im.SetNextItemWidth(190)
    if im.BeginCombo('Rules',cfg.retail and 'Retail' or 'HorizonXI') then
        for i,name in ipairs({'HorizonXI','Retail'}) do
            if im.Selectable(name,cfg.retail == (i==2)) then
                cfg.retail,ui.dirty = i==2,true
                if not cfg.retail and not ui.example.level then ui.example = rolls.byId[105] end
            end
        end
        im.EndCombo()
    end
    if cfg.retail then
        check(ui,cfg,'party','Show matching main job in party')
        im.TextUnformatted('Job presence alone does not confirm a bonus.')
    else
        im.TextUnformatted('HorizonXI has no matching party job bonus.')
    end
    im.Separator()
    im.TextUnformatted('Pips show the next die. Below each die is the new total.')
    im.TextUnformatted('* Lucky     ! Unlucky     XI Eleven     BUST Over 11')
    im.TextUnformatted('Safe means 11 or less. The buff can still get weaker.')
end

local function reference(ui, cfg)
    im.SetNextItemWidth(290)
    im.InputTextWithHint('##filter',cfg.retail and 'Find a roll, effect or job...' or 'Find a roll or effect...',ui.query,80,0)
    im.SameLine()
    if im.Button('Clear') then ui.query[1] = '' end
    im.TextUnformatted('Select a roll to preview it on the HUD.')
    local step = im.CalcTextSize('M')
    local function entry(name,level,lucky,unlucky,effect,roll)
        im.TextUnformatted(tostring(level))
        im.SameLine(step*6)
        if roll then
            if im.Selectable(name,ui.preview and ui.example == roll,0,{step*19,0}) then
                ui.example,ui.preview = roll,true
            end
        else im.TextUnformatted(name) end
        im.SameLine(step*26)
        im.TextColored(cfg.colors.lucky,tostring(lucky))
        im.SameLine(step*33)
        im.TextColored(cfg.colors.unlucky,tostring(unlucky))
        im.SameLine(step*42)
        im.TextUnformatted(effect)
    end
    entry('Roll',cfg.retail and 'Job' or 'Lv.','Lucky','Unlucky','Effect')
    if im.BeginChild('##rolls',{step*69,im.GetTextLineHeightWithSpacing()*12},0) then
        local found = false
        for _,roll in ipairs(rolls.list) do
            if rolls.match(roll,ui.query[1],cfg.retail) then
                local level = cfg.retail and (roll.jobName or '-') or roll.level
                entry(roll.name,level,roll.lucky,roll.unlucky,roll.effect,roll)
                found = true
            end
        end
        if not found then im.TextUnformatted('No matching rolls.') end
    end
    im.EndChild()
end

function M.render(ui,cfg)
    if im.Begin('VanaDice  /  Settings###vanadice_settings',ui.open,ImGuiWindowFlags_AlwaysAutoResize) then
        for i,page in ipairs({'Display','Rolls','Colors'}) do
            if i > 1 then im.SameLine() end
            if ui.page == page then im.PushStyleColor(ImGuiCol_Button,{0.09,0.35,0.35,1}) end
            local clicked = im.Button(page,{90,0})
            if ui.page == page then im.PopStyleColor() end
            if clicked then ui.page = page end
        end
        im.SameLine()
        check(ui,ui,'preview','Preview HUD')
        if ui.preview then
            local sample = {ui.total}
            im.SetNextItemWidth(145)
            if im.SliderInt('Sample total',sample,1,11,'%d',ImGuiSliderFlags_AlwaysClamp) then
                ui.total = sample[1]
            end
            im.SameLine()
            check(ui,ui,'snake','Snake Eye')
            im.TextUnformatted('Previewing ' .. ui.example.name .. '. Choose another in Rolls.')
        end
        im.Separator()
        if ui.page == 'Display' then display(ui,cfg)
        elseif ui.page == 'Rolls' then reference(ui,cfg)
        else
            for _,entry in ipairs(palette) do editColor(ui,cfg.colors,entry) end
            if im.Button('Restore default colors') then
                cfg.colors,ui.dirty = M.defaults().colors,true
            end
        end
    end
    im.End()
    if not ui.open[1] then ui.preview = false end
end

return M
