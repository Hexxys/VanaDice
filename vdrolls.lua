-- Horizon levels and lucky pairs: https://horizonffxi.wiki/Phantom_Roll
-- Action IDs are from incoming 0x028, not resource IDs with the JA offset.
local R = { list = {}, byId = {} }
local jobs = {'WAR','MNK','WHM','BLM','RDM','THF','PLD','DRK','BST','BRD','RNG',
    'SAM','NIN','DRG','SMN','BLU','COR','PUP','DNC','SCH','GEO','RUN'}

local function add(id, buff, level, name, effect, lucky, unlucky, job)
    local roll = { id = id, buff = buff, level = level, name = name .. ' Roll',
        effect = effect, lucky = lucky, unlucky = unlucky, job = job, jobName = jobs[job] }
    roll.search = (roll.name .. ' ' .. effect):lower():gsub('%W','')
    R.list[#R.list+1], R.byId[id] = roll, roll
end

add(110,322, 5,"Ninja's",   'Evasion',                 4,8,13)
add(108,320, 8,"Hunter's",  'Accuracy / ranged acc.',  4,8,11)
add(105,317,11,'Chaos',     'Attack',                  4,8, 8)
add(113,325,14,"Magus's",   'Magic defense',           2,6,16)
add(100,312,17,"Healer's",  'Resting MP',              3,7, 3)
add(115,327,20,'Puppet',    'Pet magic attack / acc.', 3,7,18)
add(107,319,23,'Choral',    'Spell interruption down', 2,6,10)
add( 99,311,26,"Monk's",    'Subtle Blow',             3,7, 2)
add(106,318,31,'Beast',     'Pet attack',              4,8, 9)
add(109,321,34,'Samurai',   'Store TP',                2,6,12)
add(104,316,37,"Gallant's", 'Defense',                 3,7, 7)
add(112,324,40,"Evoker's",  'Refresh MP',              5,9,15)
add(103,315,43,"Rogue's",   'Critical hit rate',       5,9, 6)
add(102,314,46,"Warlock's", 'Magic accuracy',          4,8, 5)
add( 98,310,49,"Fighter's", 'Double Attack',           5,9, 1)
add(111,323,52,'Drachen',   'Pet accuracy',            4,8,14)
add(101,313,55,"Wizard's",  'Magic attack',            5,9, 4)
add(114,326,75,"Corsair's", 'Experience points',       5,9)

-- Additional retail rolls. Never infer a Horizon level for these.
add(116,328,nil,"Dancer's",     'Regen',                3, 7,19)
add(117,329,nil,"Scholar's",    'Conserve MP',          2, 6,20)
add(118,330,nil,"Bolter's",     'Movement speed',       3, 9)
add(119,331,nil,"Caster's",     'Fast Cast',            2, 7)
add(120,332,nil,"Courser's",    'Snapshot',             3, 9)
add(121,333,nil,"Blitzer's",    'Weapon delay down',    4, 9)
add(122,334,nil,"Tactician's",  'Regain',               5, 8)
add(302,335,nil,"Allies'",      'Skillchain damage',    3,10)
add(303,336,nil,"Miser's",      'Save TP',              5, 7)
add(304,337,nil,"Companion's",  'Pet regen / regain',   2,10)
add(305,338,nil,"Avenger's",    'Counter',              4, 8)
add(390,339,nil,"Naturalist's", 'Enhancing duration',   3, 7,21)
add(391,600,nil,"Runeist's",    'Magic evasion',        4, 8,22)

function R.match(roll, query, retail)
    if not retail and not roll.level then return false end
    local key = query:lower():gsub('%W','')
    return roll.search:find(key,1,true) ~= nil or
        (retail and roll.jobName and roll.jobName:lower() == key)
end

function R.kind(roll, n)
    if n > 11 then return 'bust' end
    if n == 11 then return 'eleven' end
    if n == roll.lucky then return 'lucky' end
    if n == roll.unlucky then return 'unlucky' end
    return 'normal'
end

-- Non-bust is a threshold, not a measurement of buff strength.
function R.forecast(roll, total, snake, retail)
    if total < 1 or total >= 11 then return end
    local f = { faces = {}, safe = 0, bust = 0, snake = snake,
        possibleXI = snake and retail and total >= 5 and total < 10 }
    local count = snake and 1 or 6
    for die = 1, count do
        local n = total + die
        local kind = R.kind(roll,n)
        f.faces[die] = { total = n, kind = kind }
        if kind == 'bust' then f.bust = f.bust + 1 end
    end
    f.safe = count - f.bust
    local function percent(n)
        return (('%.1f'):format(100*n/count):gsub('%.0$','')) .. '%'
    end
    f.safeText, f.bustText = percent(f.safe), percent(f.bust)
    return f
end

return R
