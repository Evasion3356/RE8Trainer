-- RE8 Trainer for REFramework.
-- Menu: press Insert. Its window opens together with REFramework's.
--
-- Threading: UI and hotkeys run on the render thread, so they only change cfg or
-- queue work. Everything that calls into the game runs from UpdateBehavior.

if reframework:get_game_name() ~= "re8" then return end

local CFG_PATH = "re8_trainer.json"

-- The Mercenaries' abilities: { setting, app.MercenariesAbility hash, the game's name, tip }.
-- A character's own abilities need its status class. Left out are those that need that mode's
-- manager: health, speed, exploding or slowed enemies, and guarding.
local abilities = {
    stopped = false, -- after an error
    player = nil,    -- who the running abilities belong to
    active = {},     -- setting -> its effects (app.AbilityElementBase)
    cards = {
        { title = "Any character", list = {
            { "ability_no_brainer", 472714240, "No Brainer", "Headshots do more damage." },
            { "ability_infighter", 3431026299, "Infighter", "Close-combat attacks do more damage." },
            { "ability_out_of_reach", 1321985305, "Out of Reach", "Long-distance attacks do more damage." },
            { "ability_blade_master", 3966818920, "Blade Master", "Knives do five times more damage." },
            { "ability_pistol_master", 2188279462, "Pistol Master", "Handguns do more damage." },
            { "ability_shotgun_master", 3687367203, "Shotgun Master", "Shotguns do more damage." },
            { "ability_break_shot", 1123524012, "Break Shot", "The first attack on an enemy with full health does more damage." },
            { "ability_fickle_shooter", 1238556926, "Fickle Shooter", "Attack increases when switching between enemies." },
            { "ability_execution", 2141349438, "Execution", "Much more damage to enemies below 30% health." },
            { "ability_masamune", 704095583, "Masamune", "Knife attacks are 10 times stronger, other weapons much weaker." },
            { "ability_thick_skinned", 2104675100, "Thick Skinned", "You take less damage." },
            { "ability_gruesome_gourmet", 2355803760, "Gruesome Gourmet", "Recover a little health when an enemy is defeated." },
            { "ability_adrenaline", 1660066251, "Adrenaline", "Recover a little health when attacking with a gun." },
            { "ability_magic_magazine", 2714506647, "Magic Magazine", "Ammo capacity doubles." },
        } },
        { title = "Chris (Mercenaries)", status = "app.PlayerStatusPl2001", character = 3, list = {
            { "ability_followup_shot", 1919962540, "Followup Shot", "After a left hook, the next shot does more damage." },
            { "ability_energized_punch", 166129363, "Energized Punch", "Straight punches fill the Onslaught gauge." },
            { "ability_energized_hook", 55465925, "Energized Hook", "Left hooks fill the Onslaught gauge." },
            { "ability_energized_guns", 1906534543, "Energized Guns", "Killing with a gun fills the Onslaught gauge a little." },
            { "ability_finishing_reload", 2453517673, "Finishing Reload", "Killing with a straight punch reloads your gun." },
            { "ability_headshot_boost", 4199011127, "Headshot Boost", "Headshot kills during Onslaught fill the gauge." },
            { "ability_auto_onslaught", 3079449289, "Auto Onslaught", "The Onslaught gauge fills over time." },
            { "ability_absolute_onslaught", 3524731863, "Absolute Onslaught", "Onslaught lasts longer." },
        } },
        { title = "Heisenberg", status = "app.Pl4000Status", character = 4, list = {
            { "ability_iron_will", 3110813234, "Iron Will", "No flinching while slamming the hammer or charging projectiles." },
            { "ability_electro_static_shuffle", 591549576, "Electro-static Shuffle", "Much faster movement, except while Magnetic Field is active." },
            { "ability_speedy_swing", 224434091, "Speedy Swing", "The hammer swings faster." },
            { "ability_sos", 1950878214, "S.O.S.", "Shorter wait between Soldat Jets." },
            { "ability_charging_slam", 2089719235, "Charging Slam", "Hitting three or more enemies with a slam charges the hammer." },
            { "ability_electromagnetic_boost", 204297090, "Electromagnetic Boost", "Projectiles charge faster while Magnetic Field is active." },
            { "ability_healing_hammer", 3471206259, "Healing Hammer", "Recover a little health when attacking with the hammer." },
            { "ability_razor_ricochet", 3205755856, "Razor Ricochet", "Sawblades ricochet." },
        } },
        { title = "Lady Dimitrescu", status = "app.PlayerStatusPl6000", character = 5, list = {
            { "ability_slam_tastic", 3552531082, "Slam-tastic", "Slamming an enemy into others raises Power and Thrill." },
            { "ability_vigorous_vanity", 2166505823, "Vigorous Vanity", "Hitting three or more enemies with a vanity shortens the wait for the next." },
            { "ability_thrill_keeper", 589350774, "Thrill Keeper", "Thrill lasts longer." },
            { "ability_lady_scissorhands", 259406322, "Lady Scissorhands", "Slicing with the nails does more damage." },
            { "ability_entomophobia", 1635556807, "Entomophobia", "More damage to enemies swarmed by flies." },
            { "ability_thrilling_quick_step", 2495538053, "Thrilling Quick Step", "Faster movement, even more with a full Thrill gauge." },
            { "ability_blood_sacrifice", 1844909633, "Blood Sacrifice", "Every kill shortens the wait for summoning a daughter." },
            { "ability_dicing_demise", 880518029, "Dicing Demise", "Two-handed slices do much more damage to enemies at half health or less." },
        } },
    },
    keys = { "onslaught_ready" },
}

local cfg = {
    god_mode = false,
    no_hit_reaction = false,
    infinite_mag = false,
    infinite_items = false,
    free_craft = false,
    no_recoil = false,
    no_spread = false,
    crosshair = 1,         -- index into files.crosshair.labels
    crosshair_look = 1,    -- index into files.crosshair.looks
    crosshair_fixed = false, -- always crosshair_size wide
    crosshair_size = 0.0,  -- 0: as when aiming, 1: the widest
    crosshair_width = 1.0, -- stretch the game's crosshairs
    crosshair_height = 1.0,
    -- The custom crosshair, in pixels on a screen 1080 high.
    crosshair_length_x = 12.0,
    crosshair_length_y = 12.0,
    crosshair_thickness = 2.0,
    crosshair_gap = 6.0,
    crosshair_dot = 0.0,
    crosshair_circle = 0.0, -- radius
    crosshair_outline = 1.0,
    crosshair_spread = 14.0, -- added to the gap when not aiming
    crosshair_kick = 8.0,    -- and for a moment after a shot
    crosshair_no_top = false,
    crosshair_color = false, -- use the three below, 0 to 1
    crosshair_r = 0.0,
    crosshair_g = 1.0,
    crosshair_b = 1.0,
    crosshair_rave = false, -- a random color each frame
    one_hit_kill = false,
    damage_mult = 1.0,
    fire_rate = 1.0,
    merc_time = false,
    merc_combo = false,
    merc_goal = false,
    merc_score = 1.0,
    move_speed = 1.0,
    game_speed = 1.0,
    character = 1,         -- index into CHARACTERS
    normal_size = false,   -- Lady Dimitrescu as tall as everyone else
    character_all = false, -- also in the prologue, Chris's section and the ending
    esp = false,
    esp_box = true,
    esp_name = true,
    esp_health = true,
    esp_line = false,
    esp_animals = true,
    esp_distance = 60.0,   -- metres
    aimbot = false,
    aim_always = false,    -- false: only while aiming a gun
    aim_visible = true,
    aim_circle = true,
    aim_point = 1,         -- index into AIM_POINTS
    aim_fov = 15.0,        -- degrees from the crosshair
    aim_smooth = 2.0,      -- 0 snaps
    aim_animals = false,   -- aimbot and triggerbot
    aim_silent = false,    -- turn the shots, not the view
    triggerbot = false,
    trigger_always = false, -- false: only while aiming a gun
    onslaught_ready = false, -- Mercenaries Chris
    thrill_ready = false, -- Lady Dimitrescu
    hotkeys_enabled = true,
    show_window = true,
    language = "auto",     -- or a code in lang.LIST
    keys = {
        god_mode = 0x61,       -- Numpad 1
        infinite_mag = 0x62,   -- Numpad 2
        infinite_items = 0x63, -- Numpad 3
        one_hit_kill = 0x64,   -- Numpad 4
        freeze_enemies = 0x65, -- Numpad 5
        heal = 0x66,           -- Numpad 6
        save_pos = 0x67,       -- Numpad 7
        load_pos = 0x68,       -- Numpad 8
        esp = 0x69,            -- Numpad 9
        aimbot = 0x60,         -- Numpad 0
        triggerbot = 0x6E,     -- Numpad .
    },
}

for _, card in ipairs(abilities.cards) do
    for _, a in ipairs(card.list) do
        cfg[a[1]] = false
        abilities.keys[#abilities.keys + 1] = a[1]
    end
end

do
    local ok, loaded = pcall(json.load_file, CFG_PATH)
    if ok and type(loaded) == "table" then
        for k, v in pairs(loaded) do
            if k ~= "keys" and type(v) == type(cfg[k]) then cfg[k] = v end
        end
        if type(loaded.keys) == "table" then
            for k, v in pairs(loaded.keys) do
                if cfg.keys[k] and type(v) == "number" then cfg.keys[k] = math.floor(v) end
            end
        end
    end
end

local function save_cfg() json.dump_file(CFG_PATH, cfg) end
save_cfg() -- create the file on first run, and add any new settings

-- Not persisted: surprising to find on after a restart.
local freeze_enemies = false

local KEY_ITEM_CATEGORY = 290592539 -- app.ItemCategory.KeyItemHash
local WEAPON_CATEGORY = 778879675 -- app.ItemCategory.WeaponHash
local SUBWEAPON_CATEGORY = 4025304392 -- app.ItemCategory.SubWeaponHash

-- Story items. IDs are the app.ObjectNames constants of the ri codes.
local SPAWNABLE = {
    { "Handgun ammo",       1179972000 }, -- ri2010
    { "Shotgun ammo",       1731811000 }, -- ri2020
    { "Rifle ammo",         3188868396 }, -- ri2041
    { "Sniper rifle ammo",  3919597625 }, -- ri2040
    { "Magnum ammo",        2182652875 }, -- ri2043
    { "Rocket pistol ammo", 2275184395 }, -- ri2050
    { "Explosive rounds",   1927571624 }, -- ri2042
    { "Flashbang",          1583016682 }, -- ri2030
    { "First aid med",      1429493426 }, -- ri1020
    { "Pipe bomb",          1042576120 }, -- ri3044
    { "Mine",               3213662355 }, -- ri3051
    { "Lockpick",           2549049308 }, -- ri2045
    { "Herb",               1166469749 }, -- ri4000
    { "Rusted scrap",       1394398957 }, -- ri4001
    { "Metal scrap",        3397831806 }, -- ri4002
    { "Chem fluid",         526649991 }, -- ri4003
    { "Gunpowder",          3461208890 }, -- ri4004
}
-- Crafting materials are hidden items: they are kept outside the case.
local MATERIALS = {
    [1166469749] = true, -- ri4000
    [1394398957] = true, -- ri4001
    [3397831806] = true, -- ri4002
    [526649991] = true, -- ri4003
    [3461208890] = true, -- ri4004
}
local spawn_labels = {}
for i, e in ipairs(SPAWNABLE) do spawn_labels[i] = e[1] end

---------------------------------------------------------------- state
local player = nil          -- { go, container, damage, damage_addr, order, inventory, status }
local enemy_damage = {}     -- set of enemy DamageController addresses
local frozen = {}           -- enemy GameObjects we changed the time scale of
local view = { items = {}, guns = {} } -- snapshot for the UI
local saved_pos = nil
local speed_applied, game_speed_applied = false, false
local next_slow_tick = 0
local jobs = {}
local open_menu = nil           -- { name, is_open, close } while a game menu we opened is up
local hook_status = {}
local last_error, last_message = nil, nil

local function queue(fn) jobs[#jobs + 1] = fn end

local function guarded(what, fn, ...)
    local ok, res = pcall(fn, ...)
    if ok then return res end
    last_error = what .. ": " .. tostring(res)
    log.error("[re8_trainer] " .. last_error)
    return nil
end

local function try_call(obj, name, ...)
    if obj == nil then return nil end
    local ok, res = pcall(obj.call, obj, name, ...)
    if ok then return res end
    return nil
end

local function each(list, fn)
    if not list then return end
    for i = 0, (list:call("get_Count") or 0) - 1 do
        local e = list:call("get_Item", i)
        if e then fn(e) end
    end
end

---------------------------------------------------------------- language
-- All texts are written in English here and looked up by it in re8_trainer/lang/<code>.lua. What is
-- missing there stays English.
local lang = {
    texts = {}, active = "en", packs = {}, failed = {},
    -- Code, name, and the English name for the fonts of Arabic and Thai, which have no other scripts. REFramework's has not those two.
    LIST = { { "auto", "Same as the game" }, { "en", "English" }, { "fr", "Français" }, { "it", "Italiano" }, { "de", "Deutsch" },
        { "es", "Español (España)" }, { "es_419", "Español (Latinoamérica)" }, { "pt_br", "Português (Brasil)" }, { "pl", "Polski" },
        { "ru", "Русский", "Russian" }, { "ar", "Arabic" }, { "th", "Thai" }, { "ja", "日本語", "Japanese" }, { "ko", "한국어", "Korean" },
        { "zh_cn", "简体中文", "Simplified Chinese" }, { "zh_tw", "繁體中文", "Traditional Chinese" } },
    OF_GAME = { [0] = "ja", [2] = "fr", [3] = "it", [4] = "de", [5] = "es", [6] = "ru", [7] = "pl", [10] = "pt_br", [11] = "ko",
        [12] = "zh_tw", [13] = "zh_cn", [21] = "ar", [26] = "th", [32] = "es_419" }, -- via.Language
    FONTS = { ar = "re8_trainer_arabic.ttf", th = "re8_trainer_thai.ttf" }, loaded_fonts = {},
}

-- All are loaded now, as REFramework before 2026-10-10 finds files next to a script only while the script starts.
for _, entry in ipairs(lang.LIST) do
    local code = entry[1]
    if code ~= "auto" and code ~= "en" then
        local ok, pack = pcall(require, "re8_trainer.lang." .. code)
        if ok then lang.packs[code] = pack else lang.failed[code] = pack end
    end
end

-- The font of the stable release (1.5.9.1) has only Latin letters. Builds with font sizes have one for all languages here.
function lang.supported() return imgui.push_font_size ~= nil end

-- With more arguments, text is a format.
local function tr(text, ...)
    text = lang.texts[text] or text
    if select("#", ...) > 0 then return string.format(text, ...) end
    return text
end

-- For widgets. The English label stays behind "##", where imgui does not show it but tells widgets apart by it.
function lang.label(label)
    local plain = label:match("^(.-)##") or label
    local text = lang.visual(lang.texts[plain] or plain)
    return text ~= plain and text .. "##" .. label or label
end

-- imgui draws characters one by one from left to right, and Arabic letters change with their neighbors. So turn a
-- line into the characters to draw, just before it is drawn or measured. Everything else works with the plain text.
lang.FORMS, lang.VISUAL = {}, {}
do
    local next_form, letter = 0xFE80, 0x621
    -- How many forms each letter has: alone, at the end, at the start, in the middle. 0 is not a letter.
    for n in ("122224242444442222444444440000004444444224"):gmatch("%d") do
        n = tonumber(n)
        if n > 0 then lang.FORMS[letter] = { first = next_form, count = n } end
        next_form, letter = next_form + n, letter + 1
    end
    lang.FORMS[0x640] = { first = 0x640, count = 4, stretch = true }
end
lang.LAM_ALEF = { [0x622] = 0xFEF5, [0x623] = 0xFEF7, [0x625] = 0xFEF9, [0x627] = 0xFEFB }
lang.MIRROR = { ["("] = ")", [")"] = "(", ["["] = "]", ["]"] = "[", ["«"] = "»", ["»"] = "«" }

-- Thai marks above a letter have no width and stand in one place. The font has copies of them in other places (see
-- tools/make_fonts.py): lower when nothing is below them, and further left next to a tall letter.
-- U+200B in the translations shows where a line may break, as Thai has no spaces between words.
function lang.visual_thai(text)
    local done = lang.VISUAL[text]
    if done then return done end
    if not text:find("\xE0[\xB8\xB9]") or not utf8.len(text) then return text end
    local out, chars = {}, {}
    for _, c in utf8.codes(text) do
        if c == 0xE33 then -- am: a ring above and aa, with a tone mark between them
            local tone = chars[#chars]
            local has_tone = tone and tone >= 0xE48 and tone <= 0xE4B
            if has_tone then chars[#chars] = 0xE4D chars[#chars + 1] = tone else chars[#chars + 1] = 0xE4D end
            chars[#chars + 1] = 0xE32
        elseif c ~= 0x200B then
            chars[#chars + 1] = c
        end
    end
    local tall, above = false, false
    for i, c in ipairs(chars) do
        local upper = c == 0xE31 or c >= 0xE34 and c <= 0xE37 or c == 0xE47 or c == 0xE4D
        if upper then
            out[i] = utf8.char(tall and 0xF700 + (c - 0xE30) or c)
            above = true
        elseif c >= 0xE48 and c <= 0xE4C then
            out[i] = utf8.char((above and (tall and 0xF750 or 0xF740) or tall and 0xF730 or 0xF720) + (c - 0xE48))
        else
            out[i] = utf8.char(c)
            if c < 0xE38 or c > 0xE3A then tall, above = c == 0xE1B or c == 0xE1D or c == 0xE1F or c == 0xE2C, false end
        end
    end
    done = table.concat(out)
    lang.VISUAL[text] = done
    return done
end

function lang.visual(text)
    if lang.active == "th" then return lang.visual_thai(text) end
    if lang.active ~= "ar" then return text end
    local done = lang.VISUAL[text]
    if done then return done end
    if not text:find("[\xD8\xD9]") or not utf8.len(text) then return text end
    local chars = {}
    for _, c in utf8.codes(text) do -- without vowel signs and direction marks
        if not (c >= 0x64B and c <= 0x65F or c == 0x670 or c >= 0x200B and c <= 0x200F or c >= 0x202A and c <= 0x202E) then chars[#chars + 1] = c end
    end
    local out, i, joined = {}, 1, false -- joined: the letter before reaches to this one
    while i <= #chars do
        local c, form = chars[i], lang.FORMS[chars[i]]
        if form then
            local alef = c == 0x644 and lang.LAM_ALEF[chars[i + 1]]
            if alef then
                out[#out + 1] = utf8.char(alef + (joined and 1 or 0))
                i, joined = i + 1, false
            else
                local after = lang.FORMS[chars[i + 1]]
                local reaches = form.count == 4 and after ~= nil and after.count > 1
                local n = (joined and form.count > 1 and 1 or 0) + (reaches and 2 or 0)
                out[#out + 1] = utf8.char(form.stretch and c or form.first + n)
                joined = reaches
            end
        else
            -- Numbers, formats and Latin words keep their order, with what stands between them.
            local last = nil
            if c < 0x80 and utf8.char(c):find("[%w%%+]") then
                for k = i, #chars do
                    if lang.FORMS[chars[k]] then break end
                    if chars[k] < 0x80 and utf8.char(chars[k]):find("[%w%%+]") then last = k end
                end
            end
            out[#out + 1] = last and utf8.char(table.unpack(chars, i, last)) or lang.MIRROR[utf8.char(c)] or utf8.char(c)
            i, joined = last or i, false
        end
        i = i + 1
    end
    for a = 1, #out // 2 do out[a], out[#out + 1 - a] = out[#out + 1 - a], out[a] end
    done = table.concat(out)
    lang.VISUAL[text] = done
    return done
end

-- Runs fn with the font of the language: REFramework's has no Arabic or Thai.
function lang.with_font(fn)
    local file = lang.FONTS[lang.active]
    if not file then fn() return end
    local size = imgui.get_default_font_size()
    lang.loaded_fonts[file] = lang.loaded_fonts[file] or imgui.load_font(file, size)
    imgui.push_font(lang.loaded_fonts[file], size)
    local ok, err = pcall(fn)
    imgui.pop_font()
    if not ok then error(err, 0) end
end

-- Called regularly, as the language can be changed in the game's options at any time.
function lang.update()
    local game = sdk.find_type_definition("via.gui.GUISystem"):get_method("get_MessageLanguage"):call(nil)
    if game ~= lang.game then
        lang.game = game
        lang.forget_names()
    end
    local wanted = cfg.language
    if wanted == "auto" then wanted = lang.OF_GAME[game] or "en" end
    if not lang.supported() then wanted = "en" end
    if wanted == lang.active then return end
    lang.active, lang.texts, lang.VISUAL = wanted, lang.packs[wanted] or {}, {}
    lang.forget_names() -- some have a translated part
    if lang.failed[wanted] then error(lang.failed[wanted], 0) end -- once: active is set
end

---------------------------------------------------------------- player
-- Every playable character has its own updater class, all derived from
-- PlayerUpdaterBase, so match on the base type.
local PL1000, PL2000 = 0x70F86523, 0x460AEF10 -- app.ObjectName hashes of Ethan and Chris
local function resolve_player()
    local props = sdk.get_managed_singleton("app.PropsManager")
    local go = props and props:call("get_Player")
    -- While loading, this can be a destroyed object. Calls on it throw in the engine.
    if not go or not go:call("get_Valid") then player = nil return end
    if player and player.go == go then return end
    player = nil

    local components = go:call("get_Components")
    -- While loading, this can be something that is not a list yet.
    if not components or not components.get_elements then return end
    for _, c in ipairs(components:get_elements()) do
        if c:get_type_definition():is_a("app.PlayerUpdaterBase") then
            local container = c:call("get_playerContainer")
            local damage = container and container:call("get_damageController")
            if not damage then return end -- still being set up, retry next frame
            local folder = go:call("get_Folder")
            local path = folder and folder:call("get_Path") or ""
            local stand_in = nil -- { wanted, own }: whom the story looks for, and who is there
            if path:find("trainer_", 1, true) then
                for _, other in ipairs(components:get_elements()) do
                    if other:get_type_definition():is_a("app.ObjectDefinition") then
                        local wanted = path:find("_c03_1", 1, true) and PL2000 or PL1000
                        local own = other:call("get_objectName"):call("get_nameHash")
                        if own ~= wanted then stand_in = { wanted = wanted, own = own } end
                        break
                    end
                end
            end
            local can_damage = damage:get_field("CanDamageEvaluatorList")
            player = {
                go = go,
                -- Chris from the Mercenaries, played in the story
                merc_chris = path:find("trainer_mercchris", 1, true) ~= nil,
                swapped = path:match("trainer_(%a+)_"), -- which of our characters
                stand_in = stand_in,
                container = container,
                damage = damage,
                damage_addr = damage:get_address(),
                can_damage_addr = can_damage and can_damage:get_address(),
                order = container:call("get_characterOrder"),
                status = container:call("get_characterStatus"),
                inventory = container:call("get_inventory"),
            }
            return
        end
    end
end

local function heal()
    if player then player.damage:call("recoveryHealthAll", player.damage:call("get_maxHealth")) end
end

local function save_position()
    if not player then return end
    saved_pos = player.go:call("get_Transform"):call("get_Position")
    last_message = "Position saved"
end

local function load_position()
    if not player or not saved_pos then return end
    player.go:call("get_Transform"):call("set_Position", saved_pos)
    -- Without warp() the character controller drags the player back.
    local cc = player.go:call("getComponent(System.Type)", sdk.typeof("via.physics.CharacterController"))
    if cc then cc:call("warp") end
    last_message = "Position loaded"
end

---------------------------------------------------------------- hooks
local function hook(type_name, method_name, pre, post)
    local label = type_name:gsub("^app%.", "") .. "." .. method_name:gsub("%(.*", "")
    local td = sdk.find_type_definition(type_name)
    local m = td and td:get_method(method_name)
    if not m then
        hook_status[#hook_status + 1] = { label, false }
        log.error("[re8_trainer] method not found: " .. label)
        return
    end
    sdk.hook(m, pre, post)
    hook_status[#hook_status + 1] = { label, true }
end

local function store_this(args)
    thread.get_hook_storage().this = sdk.to_int64(args[2])
end

-- NOTE: a post hook that returns nil makes the game see 0, so always return.
local FALSE, TRUE = sdk.to_ptr(0), sdk.to_ptr(1)

-- createDamageRecord turns one hit into lost health. canDamage, calcDamage, canSubHealth and
-- canDie are compiled into it, so hooks on those never run. Returning no record is what it does
-- itself for a hit that must not count.
hook("app.DamageController", "createDamageRecord", function(args)
    local storage = thread.get_hook_storage()
    local this = sdk.to_int64(args[2])
    local hits_player = player ~= nil and this == player.damage_addr
    if hits_player and cfg.no_hit_reaction then
        storage.ignored = true
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
    if not hits_player and not enemy_damage[this] then return end
    if not hits_player then storage.enemy = sdk.to_managed_object(args[2]) end
    local info = sdk.to_managed_object(args[3])
    local damage = info and info:get_field("Damage") or 0.0
    if damage <= 0.0 then return end
    local wanted = damage * abilities.rate(hits_player, info, damage)
    if not hits_player then wanted = cfg.one_hit_kill and 1000000.0 or wanted * cfg.damage_mult end
    if wanted ~= damage then
        info:set_field("Damage", wanted)
        storage.info, storage.damage = info, damage
    end
end, function(ret)
    local storage = thread.get_hook_storage()
    if storage.ignored then return FALSE end
    -- The game reads the hit again afterwards, and may use the object for another one.
    if storage.info then storage.info:set_field("Damage", storage.damage) end
    if storage.enemy and sdk.to_int64(ret) ~= 0 then abilities.hit(ret) end
    return ret
end)

-- Asked with one of three lists: may this hit count, may it take health, may it kill.
hook("app.DamageController", "checkEvaluationList", function(args)
    thread.get_hook_storage().refused = cfg.god_mode and player ~= nil
        and sdk.to_int64(args[2]) == player.damage_addr
        and sdk.to_int64(args[4]) ~= player.can_damage_addr
end, function(ret)
    if thread.get_hook_storage().refused then return FALSE end
    return ret
end)

-- The game's own infinite ammo check...
hook("app.WeaponGunCore", "get_isLoadNumInfinity", store_this, function(ret)
    if not cfg.infinite_mag then return ret end
    local gun = sdk.to_managed_object(thread.get_hook_storage().this)
    if gun and gun:call("get_isPlayerEquip") then return TRUE end
    return ret
end)

-- ...and a refund, in case the check above is inlined into the caller.
hook("app.WeaponGunCore", "expendBullet", function(args)
    if not cfg.infinite_mag then return end
    local gun = sdk.to_managed_object(args[2])
    if not gun or not gun:call("get_isPlayerEquip") then return end
    local work = gun:call("get_work")
    if not work then return end
    local s = thread.get_hook_storage()
    s.work = work
    s.main = work:call("get_includeStackSize")
    s.sub = work:call("get_includeStackSizeSub")
end, function(ret)
    local s = thread.get_hook_storage()
    if s.work then
        if s.work:call("get_includeStackSize") < s.main then s.work:call("set_includeStackSize", s.main) end
        if s.work:call("get_includeStackSizeSub") < s.sub then s.work:call("set_includeStackSizeSub", s.sub) end
    end
    return ret
end)

-- The player's shoot() fires the bullet and applies the recoil, reading these values
-- directly from the gun's spec. Specs are shared by every gun of that model, so they
-- are only changed for the duration of the call, which keeps this to the player.
local last_shot = nil -- { player_gun, gun, time }, only tracked while the fire rate is raised

local function on_pre_shoot(args)
    if not cfg.no_recoil and not cfg.no_spread and cfg.fire_rate <= 1.0 then return end
    local player_gun = sdk.to_managed_object(args[2])
    local gun = player_gun:call("get_weaponGun")
    if gun and cfg.fire_rate > 1.0 then
        last_shot = { player_gun = player_gun, gun = gun, time = os.clock() }
    end
    local spec = gun and gun:call("get_spec")
    local weapon = spec and spec:call("get_weapon")
    local gun_spec = weapon and weapon:call("get_gun")
    if not gun_spec then return end

    local saved = {}
    local s = thread.get_hook_storage()
    s.gun_spec, s.saved = gun_spec, saved
    local function override(field, value)
        saved[field] = gun_spec:get_field(field)
        gun_spec:set_field(field, value)
    end
    if cfg.no_recoil then
        override("RecoilXAngle", 0.0)
        override("RecoilYAngle", 0.0)
    end
    if cfg.no_spread then
        override("Radius", 0.0)
        override("DiffusionRadius", 0.0001) -- pellets; not 0 so directions stay distinct
    end
end

local function on_post_shoot(ret)
    local s = thread.get_hook_storage()
    if s.saved then
        for field, value in pairs(s.saved) do s.gun_spec:set_field(field, value) end
    end
    return ret
end

-- One class per playable character; the last two inherit shoot() from a generic base.
for _, name in ipairs({ "PlayerGun", "PlayerGunPl2001", "PlayerGunPl4000", "PlayerGunPl6000",
    "PlayerGunPl1001", "pl3000.PlayerGunPl3000" }) do
    hook("app." .. name, "shoot", on_pre_shoot, on_post_shoot)
end

-- Seconds between two shots. Every player gun asks for it here, automatic or not.
hook("app.WeaponGunCore", "get_shootableTime", store_this, function(ret)
    if cfg.fire_rate == 1.0 then return ret end
    local gun = sdk.to_managed_object(thread.get_hook_storage().this)
    if not gun or not gun:call("get_isPlayerEquip") then return ret end
    return sdk.float_to_ptr(sdk.to_float(ret) / cfg.fire_rate)
end)

-- The shooting animation also holds back the next shot. Let go of it once the shortened
-- interval is over, and only for a moment, so it does not cut into reloading.
local function update_fire_rate()
    if not last_shot then return end
    local waited = os.clock() - last_shot.time
    if cfg.fire_rate <= 1.0 or waited > 1.0 then last_shot = nil return end
    if waited < last_shot.gun:call("get_shootableTime") then return end
    last_shot.gun:call("setReadyShootBySequence", true)
    try_call(last_shot.player_gun, "set_isAttackAccepted", true)
end

---------------------------------------------------------------- play as
-- The game keeps the folder with a chapter's player in SceneActiveController.Scenes
-- under "Player". startPlayer activates it, then the loading screen waits for it.
-- Our copy of the Blank scene, unused on PC, lists the other characters as inactive
-- folders (tools/make_player_scenes.py). Before startPlayer runs, one takes that place.
local CHARACTERS = {
    { "Ethan (normal)" },
    { "Chris (story)", "chris" },
    { "Chris (Mercenaries)", "mercchris" },
    { "Heisenberg", "heisenberg" },
    { "Lady Dimitrescu", "dimitrescu" },
}
local CHARACTER_LABELS = {}
for i, c in ipairs(CHARACTERS) do CHARACTER_LABELS[i] = c[1] end
local INDEX_WAIT, LOAD_WAIT = 10, 60 -- seconds until the usual character loads instead

local swap = nil          -- { sac, addr, original, folder, name, leaving, deadline } from startPlayer until loaded
local unloading = false   -- our characters were told to go with the chapter
local loading = nil       -- { chapter, chris }: whose data the player being loaded needs
local swap_files = nil    -- are the scenes there? nil until checked
local check_until = nil   -- set while the menu waits for that answer

local function blank_folder()
    local scene = sdk.find_type_definition("via.SceneManager"):get_method("get_MainScene"):call(nil)
    return scene and scene:call("findFolder", "Blank")
end

-- -> folder, or nil and whether it is worth asking again later
local function character_folder(name)
    local blank = blank_folder()
    if not blank then return nil, false end
    if not blank:call("get_Active") then
        if not blank:call("get_Activating") then blank:call("activate(System.Boolean)", false) end
        return nil, true
    end
    local folder = blank:call("get_Child")
    while folder do
        if folder:call("get_Name") == name then
            return folder:call("get_Exist") and folder or nil, false
        end
        folder = folder:call("get_Next")
    end
    return nil, false
end

-- Changing the view or the chapter unloads the chapter's folder with its player in it. Our
-- characters are not in there, so the last one can be left standing around.
-- -> true while another one than "keep" is still loaded
local function others_loaded(keep, stop)
    local blank = blank_folder()
    if not blank or not blank:call("get_Active") then return false end
    local loaded = false
    local folder = blank:call("get_Child")
    while folder do
        local name = folder:call("get_Name")
        if name ~= keep and name:find("^trainer_") and folder:call("get_Active") then
            if stop then folder:call("deactivate") end
            loaded = true
        end
        folder = folder:call("get_Next")
    end
    return loaded
end

local function chapter_of(folder)
    return folder:call("get_Name"):lower():match("^(c%d+[_%d]*)_player$")
end

-- Loading a save in the same chapter keeps the controller, and with it the folder put
-- there by the last swap. The usual one is still next to the controller, where the game
-- itself found it.
local function usual_player(sac, current)
    if chapter_of(current) then return current end
    local parent = sac:call("get_GameObject"):call("get_Folder")
    local folder = parent and parent:call("get_Child")
    while folder do
        if chapter_of(folder) then return folder end
        folder = folder:call("get_Next")
    end
    return nil
end

local function swap_name(original)
    local character = CHARACTERS[cfg.character]
    local chapter = chapter_of(original)
    if not character or not character[2] or not chapter then return nil end
    if chapter ~= "c02" and not cfg.character_all then return nil end
    if chapter == "c03_1" and character[2] == "chris" then return nil end
    local third_person = original:call("get_Path"):find("TPS") and "_tps" or ""
    return "trainer_" .. character[2] .. "_" .. chapter .. third_person
end

-- Puts the usual character back, and says why.
local function swap_failed(why)
    last_error = "play as: " .. why
    log.error("[re8_trainer] " .. last_error)
    local s = swap
    s.name = nil
    if loading then loading.chris = false end
    if s.folder then
        s.folder:call("deactivate")
        s.sac:get_field("Scenes"):call("set_Item", "Player", s.original)
    end
end

-- true when startPlayer has to wait
-- Game data files. create_userdata returns at once with an empty object, and the game fills it
-- in the background. get() returns nil until its list has something in it.
local files = {}
function files.get(type_name, path, list)
    local file = files[path]
    if not file then
        local object = sdk.create_userdata(type_name, path)
        file = { object = object and object:add_ref(), deadline = os.clock() + INDEX_WAIT }
        files[path] = file
    end
    if file.ready then return file.object end
    local content = file.object and file.object:get_field(list)
    file.ready = content ~= nil and content:call("get_Count") > 0
    if file.ready then return file.object end
    if not file.failed and os.clock() > file.deadline then
        file.failed = true
        last_error = "file did not load: " .. path
        log.error("[re8_trainer] " .. last_error)
    end
    return nil
end

-- The Mercenaries characters create their HUD when they load: Mercenaries Chris the bar of his
-- Onslaught gauge, without which it fails, and Lady Dimitrescu her Thrill gauge. The story does
-- not know those until this list is registered. By the name of our folders: app.GUIName
files.bars = {
    mercchris = 0xE2E93FE2,  -- RogueAwakeningGauge
    dimitrescu = 2170532026, -- RogueTensionGauge
    heisenberg = 3654631011, -- RogueReticle; his other displays come with his scene
}

function files.gauge_bar_ready(id)
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local bar = manager:call("findGUIData", id)
    if not bar then
        local holder = files.get("app.GUIPrefabHolder",
            "_GE/GameFlow/Mercenaries/System/UserData/GUIPrefabHolderRogueGE.user", "Units")
        if not holder then return false end
        manager:call("register(app.GUIPrefabHolder)", holder)
        bar = manager:call("findGUIData", id)
        if not bar then error("it is not in its file") end
    end
    local prefab = bar:call("get_prefab")
    if prefab:call("get_Ready") then return true end
    prefab:call("set_Standby", true)
    return false
end

-- -> the name of one of his items whose files have not arrived, or nil. Until all have, his body never
-- loads, the game waits for it forever, and there is nobody to play.
function files.missing_weapon(kit)
    files.register_items(true)
    if not files.items_ready then return "the list of weapons" end
    local specs = sdk.get_managed_singleton("app.ItemSpecification")
    local missing = nil
    for _, item in ipairs(kit) do
        local prefab = specs:call("findPrefab", item[1])
        if not prefab then return item[2] end
        if not prefab:call("get_Ready") then
            prefab:call("set_Standby", true)
            missing = missing or item[2]
        end
    end
    return missing
end

local function prepare_swap(sac)
    local addr = sac:get_address()
    if not swap or swap.addr ~= addr then
        local scenes = sac:get_field("Scenes")
        if not scenes or not scenes:call("ContainsKey", "Player") then return false end
        local current = scenes:call("get_Item", "Player")
        local original = current and usual_player(sac, current)
        if not original then return false end
        if original ~= current then scenes:call("set_Item", "Player", original) end
        local name = swap_name(original)
        -- Both versions of Chris have the same player ID, so both read his saved data.
        loading = { chapter = chapter_of(original), chris = name ~= nil and name:find("^trainer_%a*chris_") ~= nil,
            unarmed = name ~= nil and (name:find("heisenberg", 1, true) or name:find("dimitrescu", 1, true)) ~= nil }
        swap = { sac = sac, addr = addr, original = original, name = name, deadline = os.clock() + INDEX_WAIT }
        -- After unloading, even the same character has to be gone before it loads again.
        swap.keep = not unloading and name or nil
        swap.leaving = others_loaded(swap.keep, true)
        unloading = false
    end
    if swap.leaving then
        if others_loaded(swap.keep) and os.clock() < swap.deadline then return true end
        swap.leaving, swap.deadline = false, os.clock() + INDEX_WAIT
    end
    if not swap.name or swap.folder then return false end
    local bar = files.bars[swap.name:match("^trainer_(%a+)_")]
    if bar and not swap.bar_done then
        local ok, ready = pcall(files.gauge_bar_ready, bar)
        if ok and not ready and os.clock() < swap.deadline then return true end
        if not ok or not ready then
            last_error = "no gauge on the HUD: " .. (ok and "it did not load" or tostring(ready))
            log.error("[re8_trainer] " .. last_error)
        end
        swap.bar_done, swap.deadline = true, os.clock() + INDEX_WAIT
    end
    local kit = files.kits[swap.name:match("^trainer_(%a+)_")]
    if kit and not swap.kit_done then
        local ok, missing = pcall(files.missing_weapon, kit)
        if ok and missing and os.clock() < swap.deadline + 10 then return true end
        if not ok or missing then
            swap_failed(string.format("weapon files did not load (%s), so you get the usual character. "
                .. "Restart the game to fix it", tostring(missing)))
            return false
        end
        swap.kit_done, swap.deadline = true, os.clock() + INDEX_WAIT
    end
    local folder, wait = character_folder(swap.name)
    if wait and os.clock() < swap.deadline then return true end
    swap_files = folder ~= nil
    if not folder then swap_failed("character files not found, loading the usual character") return false end
    sac:get_field("Scenes"):call("set_Item", "Player", folder)
    swap.folder, swap.deadline = folder, os.clock() + LOAD_WAIT
    return false
end

hook("app.SceneActiveController", "startPlayer", function(args)
    local sac = sdk.to_managed_object(args[2])
    local ok, wait = pcall(prepare_swap, sac)
    if ok and wait then return sdk.PreHookResult.SKIP_ORIGINAL end
    if not ok then
        last_error = "play as: " .. tostring(wait)
        log.error("[re8_trainer] " .. last_error)
        swap = nil
    end
end, function(ret) return ret end)

-- The main menu has no player to load, so the character has to go together with the chapter.
-- These run when the game is about to unload it.
local function unload_characters()
    guarded("play as, unloading", function()
        swap = nil
        if others_loaded(nil, true) then unloading = true end
    end)
end

hook("app.SceneTransitionManager", "deleteAllScene", unload_characters, function(ret) return ret end)
hook("app.GlobalService", "msgPreChangeViewDeactivateWorkFolder", unload_characters, function(ret) return ret end)

-- Saves keep position, camera, weapon and health twice: for Ethan, and for Chris
-- ("Pl2000"). The game reads the one that belongs to the character, which is empty when
-- the save was made with the other. The character in the save decides which one is copied.
-- Set both just before the game copies the saved data.
local function share_saved_player(info)
    if not loading or not info then return end
    local saved_by_chris = info:call("get_savePlayerID") == PL2000
    if loading.chris and not saved_by_chris then
        info:call("set_savePositionPl2000", info:call("get_savePosition"))
        info:call("set_saveCameraDirPl2000", info:call("get_saveCameraDir"))
        info:call("set_saveEquipWpRightIDPl2000", info:call("get_saveEquipWpRightID"))
        info:call("set_saveHealthPl2000", info:call("get_saveHealth"))
        -- Without this the game copies only Ethan's values, and Chris starts at 0, 0, 0.
        info:call("set_savePlayerID", PL2000)
    elseif saved_by_chris and not loading.chris and (loading.chapter == "c01" or loading.chapter == "c02") then
        -- Chris is never in these chapters by himself, so the save was made with "Play as".
        info:call("set_savePosition", info:call("get_savePositionPl2000"))
        info:call("set_saveCameraDir", info:call("get_saveCameraDirPl2000"))
        info:call("set_saveEquipWpRightID", info:call("get_saveEquipWpRightIDPl2000"))
        info:call("set_saveHealth", info:call("get_saveHealthPl2000"))
        info:call("set_savePlayerID", PL1000)
    end
    -- They cannot use Ethan's guns, and the hammer only appears in empty hands.
    if loading.unarmed then info:call("set_saveEquipWpRightID", 0) end
end

hook("app.PlayerInfoProxy", "ProxyToProxy", function(args)
    guarded("play as, saved data", share_saved_player, sdk.to_managed_object(args[3]))
end, function(ret) return ret end)

-- Scripted scenes look up their target by name. Without this, a scene for Ethan finds nobody
-- while another character is played, and never takes control of the player. When nobody has
-- the name, look for the current character instead.
hook("app.GameObjectManager", "findObjects", function(args)
    local stand_in = player and player.stand_in
    if not stand_in or stand_in.busy or sdk.to_int64(args[3]) & 0xFFFFFFFF ~= stand_in.wanted then return end
    stand_in.busy = true -- the call below comes back here
    local ok, found = pcall(function()
        return sdk.to_managed_object(args[2]):call("findObjects", stand_in.wanted, nil):call("get_Count")
    end)
    stand_in.busy = nil
    if ok and found == 0 then args[3] = sdk.to_ptr(stand_in.own) end
end, function(ret) return ret end)

-- The story injures Ethan's hands and leg by switching to other parts of his model. Other
-- characters do not have those parts, so theirs disappear. After every update, switch the
-- uninjured parts back on, whatever changed them. { mesh, { part = shown } }, as the game
-- sets them for someone without injuries.
files.body = {
    { "LArmMesh", { [0] = true, [2] = true, [3] = false, [4] = false } },
    { "UpperBodyMesh", { [4] = false, [5] = true, [6] = false } },
    { "LowerBodyMesh", { [3] = true, [4] = false, [5] = false, [6] = false } },
}

function files.restore()
    if not player or not player.swapped or player.no_parts then return end
    local controller = player.container:call("get_playerMeshController")
    if not controller then return end
    if not controller:get_type_definition():get_field("LArmMesh") then player.no_parts = true return end
    if controller:get_field("IsAimSniperRifle") then return end -- the scope hides the whole body
    for _, entry in ipairs(files.body) do
        for _, name in ipairs({ entry[1], (entry[1]:gsub("Mesh$", "ShadowMesh")) }) do
            local mesh = controller:get_field(name)
            for part, shown in pairs(mesh and entry[2] or {}) do
                if mesh:call("getPartsEnable", part) ~= shown then
                    mesh:call("setPartsEnable", part, shown)
                    log.info(string.format("[re8_trainer] %s part %d %s", name, part, shown and "shown" or "hidden"))
                end
            end
        end
    end
end

re.on_application_entry("LateUpdateBehavior", function() guarded("play as, body parts", files.restore) end)

local function update_swap()
    if check_until then
        local folder, wait = character_folder("trainer_chris_c02")
        if not wait or os.clock() > check_until then swap_files, check_until = folder ~= nil, nil end
    end
    if not swap then return end
    if swap.leaving or (swap.name and not swap.folder) then
        swap.sac:call("startPlayer") -- the hook above decides whether it goes through now
    elseif not swap.folder or swap.folder:call("get_Active") then
        swap = nil
    elseif os.clock() > swap.deadline then
        swap_failed("the character did not load, loading the usual one")
        swap.sac:call("startPlayer")
        swap = nil
    end
end

local function choose_character(index)
    cfg.character = index
    save_cfg()
    if CHARACTERS[index][2] then swap_files, check_until = nil, os.clock() + INDEX_WAIT end
end

---------------------------------------------------------------- The Mercenaries
local MAX_SCORE = 9999999
local merc_remain = nil -- time left at the last check

local function merc_manager(getter)
    local manager = sdk.find_type_definition("app.MercenariesUtility"):get_method(getter):call(nil)
    return manager and manager:call("get_Valid") and manager or nil
end

-- An ability is a list of effects, built by the game from the file the mode uses. The effects
-- need nothing else from the mode, so they also work in the story. Building them directly
-- instead of through MercenariesAbilityContainer keeps them out of the player's records.
-- Returns nil while the file is loading.
function abilities.build(hash)
    if not abilities.builder then
        local data = files.get("app.AbilityParamUserData",
            "_GE/GameFlow/Mercenaries/Ability/UserData/GEAbilityParamUserData.user", "abilityDatas")
        if not data then return nil end
        abilities.container = sdk.create_instance("app.MercenariesAbilityParamContainer", true):add_ref()
        abilities.container:set_field("Data", data)
        abilities.builder = sdk.create_instance("app.GEAbilityBuilder", true):add_ref()
    end
    local data = abilities.container:call("findAbilityData", hash)
    if not data then error("unknown ability " .. hash) end
    local elements = {}
    each(abilities.builder:call("createElementList", data, abilities.container), function(element)
        elements[#elements + 1] = element:add_ref()
    end)
    return elements
end

-- Same rule as for targeting: do not repeat an error that may come from inside the engine.
function abilities.guarded(fn, ...)
    if abilities.stopped then return nil end
    local ok, res = pcall(fn, ...)
    if ok then return res end
    abilities.stopped = true
    abilities.enemy, abilities.own, abilities.damaged, abilities.dead = nil, nil, nil, nil
    last_error = "abilities: " .. tostring(res)
    log.error("[re8_trainer] " .. last_error)
    return nil
end

function abilities.of_type(type_name)
    local found = {}
    for _, elements in pairs(abilities.active) do
        for _, element in ipairs(elements) do
            if element:get_type_definition():is_a(type_name) then found[#found + 1] = element end
        end
    end
    return found[1] and found or nil
end

function abilities.end_all(elements)
    for _, element in ipairs(elements) do element:call("onDestroy") end
end

function abilities.sync()
    if player ~= abilities.player then
        -- The old player object is gone, and what the abilities had set with it.
        abilities.player, abilities.active = nil, {}
        abilities.enemy, abilities.own, abilities.damaged, abilities.dead = nil, nil, nil, nil
        -- The effects ask for the player this way, and do nothing when it is too early.
        if not player or not sdk.find_type_definition("app.PlayerUtility"):get_method("getPlayerStatus"):call(nil) then
            return
        end
        abilities.player = player
        abilities.in_mode = merc_manager("get_CacheAbilityManager") ~= nil -- has its own
    end
    if not player or abilities.in_mode then return end

    local changed = false
    for _, card in ipairs(abilities.cards) do
        local usable = not card.status or player.status:get_type_definition():is_a(card.status)
        for _, a in ipairs(card.list) do
            local key, elements = a[1], abilities.active[a[1]]
            if usable and cfg[key] and not elements then
                elements = abilities.build(a[2])
                for _, element in ipairs(elements or {}) do
                    if element:get_type_definition():is_a("app.ImmediatelyAbilityElement") then
                        element:call("set_isActive", true)
                        element:call("startImmediately")
                    end
                end
                abilities.active[key] = elements
                changed = elements ~= nil or changed
            elseif elements and not cfg[key] then
                abilities.active[key] = nil
                abilities.end_all(elements)
                changed = true
            end
        end
    end
    if changed then
        abilities.enemy = abilities.of_type("app.DamageAdjustAbilityElement")
        abilities.own = abilities.of_type("app.PlayerDamageAdjustAbilityElement")
        abilities.damaged = abilities.of_type("app.OnDamageAbilityElement")
        abilities.dead = abilities.of_type("app.OnDeadAbilityElement")
    end

    if cfg.onslaught_ready and player.status:get_type_definition():is_a("app.PlayerStatusPl2001") then
        local gauge = player.status:call("get_gaugeSystem")
        if gauge and not gauge:get_field("IsUsingGauge") then
            local full = gauge:get_field("MaxGaugeUpperLimit")
            if gauge:get_field("CurrentGaugeValue") < full then gauge:call("addGaugeValue", full) end
        end
    end
end

-- What a hit is multiplied by.
function abilities.rate(hits_player, info, damage)
    local list = hits_player and abilities.own or not hits_player and abilities.enemy or nil
    if not list then return 1.0 end
    local method = hits_player and "adjustPlayerDamage" or "adjustDamage"
    return abilities.guarded(function()
        local rate = 1.0
        for _, element in ipairs(list) do rate = rate * element:call(method, info, damage) end
        return rate
    end) or 1.0
end

-- An enemy lost health, and maybe its life.
function abilities.hit(ret)
    if not abilities.damaged and not abilities.dead then return end
    abilities.guarded(function()
        local record = sdk.to_managed_object(ret)
        for _, element in ipairs(abilities.damaged or {}) do element:call("startAbilityOnEnemyDamage", record) end
        if not abilities.dead or not thread.get_hook_storage().enemy:call("get_isDead") then return end
        for _, element in ipairs(abilities.dead or {}) do element:call("startAbilityOnEnemyDead", record) end
    end)
end

local function add_merc_time(seconds)
    local time = merc_manager("get_CacheTimeController")
    if not time then last_message = "Only works in The Mercenaries" return end
    time:set_field("AdjustTimeSec", time:get_field("AdjustTimeSec") + seconds)
end

local function max_merc_score()
    local manager = merc_manager("get_CacheScoreManager")
    local container = manager and manager:get_field("ScoreContainer")
    if not container then last_message = "Only works in The Mercenaries" return end
    container:call("setTotalScore", MAX_SCORE)
    last_message = tr("Score set to %d", MAX_SCORE)
end

local function update_mercenaries()
    local time = cfg.merc_time and merc_manager("get_CacheTimeController")
    if time then
        -- Give back what ran out, so time won from orbs still counts. A big drop is the
        -- game setting a new time.
        local remain = time:call("get_remainTimeSec")
        local lost = merc_remain and merc_remain - remain or 0.0
        if lost > 0.0 and lost < 5.0 then
            time:set_field("AdjustTimeSec", time:get_field("AdjustTimeSec") + lost)
        else
            merc_remain = remain
        end
    else
        merc_remain = nil
    end
    local combo = cfg.merc_combo and merc_manager("get_CacheComboManager")
    local timer = combo and combo:call("get_comboCount") > 0 and combo:get_field("ComboTimer")
    if timer and timer:call("get_isSet") and not timer:call("get_isOver") then
        timer:call("set_timerSec", timer:call("get_timeSec"))
    end
end

local function read_scores(container)
    return {
        total = container:call("get_totalScore"),
        area = container:call("get_currentAreaScore"),
        time = container:call("get_currentAreaTimeScore"),
        money = container:call("get_currentAreaEarnedMoneyScore"),
    }
end

-- Every score award goes through here. It adds to the first two and replaces the others.
hook("app.MercenariesScoreManager.ScoreDataContainer", "execute", function(args)
    if cfg.merc_score == 1.0 then return end
    local s = thread.get_hook_storage()
    s.container = sdk.to_managed_object(args[2])
    s.before = read_scores(s.container)
end, function(ret)
    local s = thread.get_hook_storage()
    if not s.container then return ret end
    local before, now = s.before, read_scores(s.container)
    local function scaled(from, to)
        if to == from then return to end
        return math.max(to, math.min(math.floor(from + (to - from) * cfg.merc_score), MAX_SCORE))
    end
    s.container:call("set_totalScore", scaled(before.total, now.total))
    s.container:call("set_currentAreaScore", scaled(before.area, now.area))
    if now.time ~= before.time then s.container:call("set_currentAreaTimeScore", scaled(0, now.time)) end
    if now.money ~= before.money then s.container:call("set_currentAreaEarnedMoneyScore", scaled(0, now.money)) end
    return ret
end)

-- A hidden goal waits for this many kills. Only changed while the check runs.
hook("app.MercenariesGoalController.HideState", "update", function(args)
    if not cfg.merc_goal then return end
    local owner = sdk.to_managed_object(args[2]):call("get_owner")
    if not owner then return end
    local s = thread.get_hook_storage()
    s.owner, s.kills = owner, owner:get_field("AvailableEnemyCount")
    owner:set_field("AvailableEnemyCount", 0)
end, function(ret)
    local s = thread.get_hook_storage()
    if s.owner then s.owner:set_field("AvailableEnemyCount", s.kills) end
    return ret
end)

-- The game has 12 crosshairs (app.ReticleTypes), and each weapon's spec names one. The spec is
-- shared, so it is only changed while the crosshair is set up. The Mercenaries class calls the
-- normal one and then looks at the spec again, so both are hooked.
files.crosshair = {
    applied = "1 1 false false", -- the settings the crosshair was last set up with
    labels = { -- Type0 to Type9 after the first, named after how they look in play
        "Game default",
        "Cross, dot when aiming",
        "Side arcs, circle when aiming",
        "Three lines, with a dot when aiming",
        "Ring of 12 lines",
        "Three lines and an arc, with a dot when aiming",
        "Diagonal cross, dot when aiming",
        "Arcs and diagonals, small arcs when aiming",
        "Thick ring with lines, ring when aiming",
        "Double ring",
        "Thick ring with lines, double when aiming",
        "Custom",
    },
    hashes = { -- Type0 to Type9
        1858937131, 3128450696, 3963529169, 2384002380, 1783881791, 2806242467,
        1608119504, 2438217788, 2717798626, 347229856 },
    -- What may be replaced: also Type11, which only The Mercenaries can show. Not Type10, the
    -- sign that a mine cannot be placed.
    known = { [1190280554] = true },
    looks = { "Game default", "Always aiming", "Always not aiming" },
    states = { false, "setHolding", "setRoughHolding" }, -- what plays each look
    -- How much wider Type0 to Type9 are when not aiming, measured on screenshots for Type2, 4, 6,
    -- 7 and 9. The dots and circles are guesses.
    ratios = { 2.0, 2.0, 2.0, 1.0, 2.0, 2.0, 2.8, 1.0, 1.0, 1.0 },
    ratio = {}, -- by hash
    type = nil, -- hash of the type on screen, nil for the mine sign
    steady = "setHolding", -- the look on screen
    scale = 1.0,
}
for i, hash in ipairs(files.crosshair.hashes) do
    files.crosshair.known[hash] = true
    files.crosshair.ratio[hash] = files.crosshair.ratios[i]
end

-- The custom crosshair is drawn by the trainer. Type7 to Type9 stay, as they show a charge, and so
-- do Type11 and the mine sign.
function files.crosshair.is_custom() return cfg.crosshair == #files.crosshair.labels end

function files.crosshair.is_replaced()
    local c = files.crosshair
    if not c.is_custom() then return false end
    for i = 1, 7 do if c.hashes[i] == c.type then return true end end
    return false
end

for _, name in ipairs({ "GUIReticle", "GUIRogueReticle" }) do
    hook("app." .. name, "setupTypePanel", function(args)
        local wanted = files.crosshair.hashes[cfg.crosshair - 1]
        local spec = sdk.to_managed_object(args[3])
        local weapon = spec and spec:call("get_weapon")
        local own = weapon and weapon:get_field("ReticleTypeHash")
        files.crosshair.type = files.crosshair.known[own or 0] and (wanted or own) or nil
        if not wanted or not files.crosshair.type then return end -- none, or the mine sign
        local s = thread.get_hook_storage()
        s.weapon, s.own = weapon, own
        weapon:set_field("ReticleTypeHash", wanted)
    end, function(ret)
        local s = thread.get_hook_storage()
        if s.weapon then s.weapon:set_field("ReticleTypeHash", s.own) end
        return ret
    end)
end

-- The crosshair does not follow the real spread: it plays an animation per state. A fixed look or
-- size also leaves out the kick when firing.
function files.crosshair.state(name)
    local c = files.crosshair
    if name == "setFiring" then c.fired = os.clock() end
    if not c.type then return name end
    local look = c.states[cfg.crosshair_look]
    if name ~= "setFiring" then
        c.steady = look or name
        return c.steady
    end
    return (look or cfg.crosshair_fixed) and c.steady or name
end

for _, name in ipairs({ "setHolding", "setRoughHolding", "setFiring" }) do
    hook("app.GUIReticleOrder", name, function(args)
        local state = files.crosshair.state(name)
        if state == name then return end
        sdk.to_managed_object(args[2]):call(state, sdk.to_int64(args[3]) & 0xFFFFFFFF)
        return sdk.PreHookResult.SKIP_ORIGINAL
    end, function(ret) return ret end)
end

-- Both looks get the same width: the one for not aiming is drawn wider, so it is scaled down.
function files.crosshair.wanted_scale()
    local ratio = files.crosshair.ratio[files.crosshair.type or 0]
    if not cfg.crosshair_fixed or not ratio then return 1.0 end
    local aiming = 1.0 + math.max(0.0, math.min(1.0, cfg.crosshair_size)) * ((ratio > 1.0 and ratio or 2.0) - 1.0)
    return files.crosshair.steady == "setRoughHolding" and aiming / ratio or aiming
end

function files.crosshair.colored() return cfg.crosshair_color or cfg.crosshair_rave end

function files.crosshair.wanted_color()
    if not files.crosshair.type then return 1.0, 1.0, 1.0 end -- the mine sign
    if cfg.crosshair_rave then return math.random(), math.random(), math.random() end
    if cfg.crosshair_color then return cfg.crosshair_r, cfg.crosshair_g, cfg.crosshair_b end
    return 1.0, 1.0, 1.0
end

-- The panel around all types: the game's animations for aiming and firing are on those inside.
function files.crosshair.style(order, width, height, r, g, b, alpha)
    local driver = order and order:call("get_driver")
    local panel = driver and driver:call("get_typeMainPanel")
    if not panel then return end
    panel:call("set_Scale", Vector3f.new(width, height, 1.0))
    panel:call("set_ColorScale", Vector4f.new(r, g, b, alpha))
end

-- The color from the game's options is an animation: RED, GREEN, BLUE, or DEFAULT for white. Ours
-- is multiplied with it, so it needs white. Only the crosshair calls getStringValue.
hook("app.GameOptionManager", "getStringValue", nil, function(ret)
    if not files.crosshair.colored() then return ret end
    local c = files.crosshair
    c.white = c.white or sdk.create_managed_string("DEFAULT"):add_ref()
    return sdk.to_ptr(c.white:get_address())
end)

-- A visible crosshair is set up again, with its aiming state, when the weapon differs from the
-- one the game remembers. A hidden one is not: the game just remembers the weapon. So that one
-- is asked directly. Without a crosshair, the next one is set up anyway.
function files.crosshair.update()
    local c = files.crosshair
    local settings = cfg.crosshair .. " " .. cfg.crosshair_look .. " " .. tostring(cfg.crosshair_fixed)
        .. " " .. tostring(c.colored())
    -- Once on, keep going to set it back.
    c.styled = c.styled or cfg.crosshair_fixed or c.colored() or c.is_custom()
        or cfg.crosshair_width ~= 1.0 or cfg.crosshair_height ~= 1.0
    if not player or (c.applied == settings and not c.styled) then return end
    local controller = player.container:call("get_playerReticleController")
    if not controller then return end
    local order = controller:call("reticleHandleOrder")
    if c.applied ~= settings then
        c.applied = settings
        local weapon = controller:get_field("WeaponID")
        if order and weapon ~= 0 then order:call("setWeaponID", weapon) end
        controller:set_field("WeaponID", 0)
    end
    if c.styled then
        -- Eased, as the game also fades from one look to the other.
        local now = os.clock()
        c.scale = c.scale + (c.wanted_scale() - c.scale) * math.min(1.0, (now - (c.time or 0)) * 15.0)
        c.time = now
        local width, height = 1.0, 1.0
        if c.type and not c.is_custom() then width, height = cfg.crosshair_width, cfg.crosshair_height end
        local r, g, b = c.wanted_color()
        c.style(order, c.scale * width, c.scale * height, r, g, b, c.is_replaced() and 0.0 or 1.0)
    end
end

-- Free crafting. The craft menu asks getTotalStackSize for every material, so that is
-- faked, but only for materials and only while the menu's own code runs: the shop and
-- the rest of the game keep seeing the real amounts.
local craft_depth = 0
for _, name in ipairs({ "canCompound", "applyDescription", "applyHasMaterial", "compoundImplement" }) do
    hook("app.GUIInventoryCraft", name, function()
        craft_depth = craft_depth + 1
    end, function(ret)
        craft_depth = math.max(craft_depth - 1, 0)
        return ret
    end)
end

-- getItemCompoundList is a list of app.ItemCompoundData files, each with its own recipes.
local function each_recipe(fn)
    each(sdk.get_managed_singleton("app.ItemSpecification"):call("getItemCompoundList"), function(data)
        each(data:call("get_units"), fn)
    end)
end

local function build_materials()
    local materials = {}
    each_recipe(function(recipe)
        each(recipe:call("get_materialUnits"), function(m) materials[m:call("get_itemID")] = true end)
    end)
    if not next(materials) then error("no crafting materials found", 0) end
    return materials
end

local function is_material(id)
    if not player then return false end
    if not player.materials then player.materials = guarded("material list", build_materials) end
    return player.materials ~= nil and player.materials[id] == true
end

hook("app.Inventory", "getTotalStackSize", function(args)
    thread.get_hook_storage().fake = cfg.free_craft and craft_depth > 0
        and is_material(sdk.to_int64(args[3]) & 0xFFFFFFFF)
end, function(ret)
    if not thread.get_hook_storage().fake then return ret end
    return sdk.to_ptr(math.max(sdk.to_int64(ret) & 0xFFFFFFFF, 99))
end)

-- Using, crafting, throwing and reloading all go through reduceItem. Asking it to
-- remove 0 keeps its non-null Result object, which skipping the call would not.
-- Key items are left alone so story progress still consumes them, and so is
-- anything that happens inside the Duke's shop.
local function in_shop()
    if open_menu and open_menu.name == "shop" then return true end
    return player ~= nil and try_call(player.status, "get_isInShop") == true
end

hook("app.Inventory", "reduceItem(app.ItemCore.InstanceWork, System.Int32, System.Boolean)", function(args)
    if not cfg.infinite_items or in_shop() then return end
    local work = sdk.to_managed_object(args[3])
    if not work or work:call("get_itemCategoryHash") == KEY_ITEM_CATEGORY then return end
    args[4] = sdk.to_ptr(0)
end, function(ret) return ret end)

hook("app.Inventory", "reduceItem(System.UInt32, System.Int32, System.Boolean, System.Boolean)", function(args)
    if cfg.free_craft and craft_depth > 0 then
        args[4] = sdk.to_ptr(0)
        return
    end
    if not cfg.infinite_items or in_shop() then return end
    local inventory = sdk.to_managed_object(args[2])
    local found = inventory and inventory:call("findItems", sdk.to_int64(args[3]) & 0xFFFFFFFF, true, false)
    if not found or found:call("get_Count") == 0 then return end
    local work = found:call("get_Item", 0):call("get_work")
    if not work or work:call("get_itemCategoryHash") == KEY_ITEM_CATEGORY then return end
    args[4] = sdk.to_ptr(0)
end, function(ret) return ret end)

-- The ammo counter then shows the infinity symbol for the reserve: the game draws it for -1.
for _, method in ipairs({ "updateInfo", "updateSubInfo" }) do -- stackCount, maxStackCount, allStackCount
    hook("app.GUIRemainAmmo", method, function(args)
        if cfg.infinite_items then args[5] = sdk.to_ptr(0xFFFFFFFF) end -- -1 as an Int32
    end, function(ret) return ret end)
end

---------------------------------------------------------------- game thread
local function unfreeze_all()
    for go in pairs(frozen) do try_call(go, "set_TimeScale", 1.0) end
    frozen = {}
end

local function refresh_enemies()
    local set, objects = {}, {}
    local manager = sdk.get_managed_singleton("app.EnemyManager")
    each(manager and manager:get_field("EnemyList"), function(e)
        -- Not getReferenceContainer: that one creates a new, empty container.
        local damage = try_call(try_call(e, "get_references"), "get_damageController")
        if damage then set[damage:get_address()] = true end
        if freeze_enemies then
            local go = try_call(e, "get_GameObject")
            if go then
                go:call("set_TimeScale", 0.0)
                objects[go] = true
            end
        end
    end)
    enemy_damage = set
    if freeze_enemies then frozen = objects elseif next(frozen) then unfreeze_all() end
end

local item_names = nil
local function item_name(id)
    if not item_names then
        item_names = {}
        for _, f in ipairs(sdk.find_type_definition("app.ObjectNames"):get_fields()) do
            local name = f:get_name()
            if f:is_static() and name:match("^ri%d") then
                local ok, v = pcall(f.get_data, f, nil)
                if ok and type(v) == "number" then item_names[v & 0xFFFFFFFF] = name end
            end
        end
        for _, e in ipairs(SPAWNABLE) do item_names[e[2]] = e[1] end
    end
    return item_names[id] or string.format("Item %08X", id)
end

local display_names = {}
function lang.forget_names()
    display_names = {}
    if player then player.weapons, player.parts = nil, nil end
end
local function display_name(id, basic)
    if not display_names[id] then
        local get_message = sdk.find_type_definition("via.gui.message"):get_method("get(System.Guid)")
        local ok, name = pcall(get_message.call, get_message, nil, basic:call("get_nameMessageID"))
        display_names[id] = ok and type(name) == "string" and name ~= "" and name or item_name(id)
    end
    return display_names[id]
end

-- Order is fixed by app.ItemCore.InstanceWork.makeCustomParameter: list index 0 is
-- power, 1 burst speed, 2 charge speed, 3 magazine size. Level 0 is stock and level
-- N uses cost unit N-1, so the highest level is the number of cost units.
local UPGRADE_NAMES = { "Power", "Rate of fire", "Reload speed", "Ammo capacity" }

-- The gear of the Mercenaries characters is upgraded too, with stats of its own. Names as in the game.
files.stats = {
    [2259141504] = { "Straight punch", "Left hook" },             -- fists
    [3043969894] = { "Power" },                                   -- knife of Mercenaries Chris
    [118356972]  = { "Power", "Electric charge rate" },           -- hammer
    [4086444265] = { "Power", "Projectiles", "Charge rate" },     -- scrap launcher
    [60032368]   = { "Power", "Charge rate" },                    -- sawblades
    [2585510061] = { "Power", "Thrill value" },                   -- claws
    [1315928764] = { "Power", "Thrill value" },                   -- insects
    [113467120]  = { "Power", "Thrill value", "Cooldown time" },  -- vanity
}

-- Attachments by the ID of the gun they fit. Mode copies without a prefab are skipped.
local function build_parts()
    local specs = sdk.get_managed_singleton("app.ItemSpecification")
    local parts, seen = {}, {}
    each(specs:call("get_itemSpecsList"), function(data)
        each(data:get_field("SpecUnits"), function(spec)
            local id, attachment = spec:call("get_itemID"), spec:call("get_attachment")
            local target = attachment and attachment:call("get_equipTarget")
            local gun_id = target and target:call("get_itemID") or 0
            if gun_id == 0 or seen[id] or spec:call("get_isDummy") or not specs:call("findPrefab", id) then return end
            seen[id] = true
            parts[gun_id] = parts[gun_id] or {}
            table.insert(parts[gun_id], { id = id, name = display_name(id, spec:call("get_basic")) })
        end)
    end)
    return parts
end

local function has_part(work, id)
    local found = false
    each(work:call("get_customPartsWork"), function(p) found = found or p:call("get_itemID") == id end)
    return found
end

local function read_parts(work)
    if not player.parts then player.parts = guarded("attachment list", build_parts) or {} end
    local parts = {}
    for _, p in ipairs(player.parts[work:call("get_itemID")] or {}) do
        parts[#parts + 1] = { id = p.id, name = p.name, attached = has_part(work, p.id) }
    end
    return parts
end

local function read_upgrades(item, work)
    local spec = item:call("get_spec")
    local weapon = spec and spec:call("get_weapon")
    local names, gear = files.stats[work:call("get_itemID")], nil
    if names then
        gear = sdk.get_managed_singleton("app.ItemSpecification"):call("findCustomSpec", work:call("get_itemID"))
        if not gear then return nil end
    elseif not weapon or not weapon:call("get_IsGunSpec") then
        return nil
    end
    local performance = gear or weapon:call("get_performance")
    local costs = performance and performance:call("get_customCostUnits")
    names = names or UPGRADE_NAMES
    local levels = work:call("get_customParameterWork")
    if not costs or not levels then return nil end

    local stats = {}
    for i = 0, math.min(costs:call("get_Count"), levels:call("get_Count"), #names) - 1 do
        local units = costs:call("get_Item", i):call("get_units")
        local max = units and units:call("get_Count") or 0
        if max > 0 then
            stats[#stats + 1] = {
                index = i,
                name = names[i + 1],
                level = levels:call("get_Item", i):call("get_customizedLevel"),
                max = max,
            }
        end
    end
    local parts = gear and {} or read_parts(work)
    -- IsGunSpec is also true for crafting materials, so check what the item really is.
    if #stats == 0 and #parts == 0 and not item:get_type_definition():is_a("app.WeaponGunCore") then return nil end
    return {
        name = display_name(work:call("get_itemID"), spec:call("get_basic")),
        id = work:call("get_itemID"), work = work, stats = stats, parts = parts, gear = gear,
    }
end

local function clamp_magazine(work)
    local capacity = work:call("getMaxIncludeStackSize")
    if capacity > 0 and work:call("get_includeStackSize") > capacity then
        work:call("set_includeStackSize", capacity)
    end
end

-- pick(stat) returns the wanted level for each stat, or nil to leave it alone.
local function set_upgrades(work, pick)
    if not player or not player.inventory then return end
    local item = player.inventory:call("findItemCore", work, false)
    local gun = item and read_upgrades(item, work) -- re-read, the UI copy may be stale
    if not gun then
        last_message = "That gun is no longer in the inventory"
        return
    end
    local levels, changed = work:call("get_customParameterWork"), false
    for _, stat in ipairs(gun.stats) do
        local want = pick(stat)
        want = want and math.max(0, math.min(stat.max, want))
        if want and want ~= stat.level then
            levels:call("get_Item", stat.index):call("set_customizedLevel", want)
            changed = true
        end
    end
    if not changed then return end
    if gun.gear then
        -- The game skips stats at level 0 and would leave them upgraded.
        for _, stat in ipairs(gun.stats) do
            if stat.index == 0 then item:call("set_parameter_0", gun.gear:call("get_baseSpec_0"))
            elseif stat.index == 1 then item:call("set_parameter_1", gun.gear:call("get_baseSpec_1"))
            else item:call("set_parameter_2", gun.gear:call("get_baseSpec_2")) end
        end
    end
    item:call("makeCustomParameter") -- what the shop calls: recalculates and applies
    if not gun.gear then clamp_magazine(work) end
    last_message = tr("Upgrades changed: %s", gun.name)
end

-- The game has separate copies of the same gun for each mode, all with the same name.
-- Keyed by item code (app.ObjectNames ri####). Anything not listed is a story weapon.
local WEAPON_MODES = {
    ri3112 = "Chris", ri3113 = "Chris", ri3114 = "Chris", ri3117 = "Chris",
    ri3135 = "Shadows of Rose", ri3147 = "Shadows of Rose",
}
for _, n in ipairs({ 3081, 3082, 3083, 3084, 3085, 3086, 3087, 3093, 3094, 3128, 3129, 3130, 3133, 3134,
                     3136, 3138, 3139, 3140, 3141, 3142, 3143, 3146, 3150, 3151 }) do
    WEAPON_MODES["ri" .. n] = "Mercenaries"
end
local UNUSED_WEAPONS = { ri3037 = true } -- leftover W870 TAC, the story one is ri3021

local function label_weapons(weapons)
    local labels, count = {}, {}
    for i, w in ipairs(weapons) do
        labels[i] = w.mode and (w.name .. " (" .. tr(w.mode) .. ")") or w.name
        count[labels[i]] = (count[labels[i]] or 0) + 1
    end
    for i, w in ipairs(weapons) do
        if count[labels[i]] > 1 then labels[i] = labels[i] .. " [" .. item_name(w.id) .. "]" end
    end
    return { list = weapons, labels = labels }
end

-- Lists the weapons the running game knows about, with its own localized names.
-- Only those with a prefab can be created; which ones exist depends on the mode.
local function build_weapons()
    local specs = sdk.get_managed_singleton("app.ItemSpecification")
    if not specs then return nil end
    local weapons, seen = {}, {}
    each(specs:call("get_itemSpecsList"), function(data)
        each(data:get_field("SpecUnits"), function(spec)
            local id = spec:call("get_itemID")
            if seen[id] or spec:call("get_isDummy") then return end
            local category = spec:call("categoryOf")
            category = category and category:call("get_hash")
            if category ~= WEAPON_CATEGORY and category ~= SUBWEAPON_CATEGORY then return end
            local basic, weapon = spec:call("get_basic"), spec:call("get_weapon")
            -- Stackable ones are throwables, which "Add to inventory" covers.
            if not basic or not weapon or basic:call("get_maxStackSize") > 1 then return end
            if not specs:call("findPrefab", id) then return end
            seen[id] = true
            local code, name = item_name(id), display_name(id, basic)
            -- The game names cut items "<COLOR FF0000>#Rejected#</COLOR> ...".
            if UNUSED_WEAPONS[code] or name:find("#Rejected#", 1, true) then return end

            local entry = { id = id, name = name, mode = WEAPON_MODES[code], ammo_id = 0, ammo_count = 0 }
            if weapon:call("get_IsGunSpec") then
                local includable = weapon:call("get_includableItems")
                if includable and includable:call("get_Count") > 0 then
                    local ammo = includable:call("get_Item", 0)
                    entry.ammo_id = ammo:call("get_itemID")
                    entry.ammo_count = ammo:call("get_maxIncludeStackSize")
                end
            end
            weapons[#weapons + 1] = entry
        end)
    end)
    if #weapons == 0 then return nil end -- tables not loaded yet, retry later

    table.sort(weapons, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    local story = {}
    for _, w in ipairs(weapons) do
        if not w.mode then story[#story + 1] = w end
    end
    return { story = label_weapons(story), all = label_weapons(weapons) }
end

local function add_weapon(weapon, deadline)
    if not player or not player.inventory then return end
    if player.inventory:call("hasItem", weapon.id, true, false) then
        last_message = tr("You already have %s", weapon.name)
        return
    end
    local prefab = sdk.get_managed_singleton("app.ItemSpecification"):call("findPrefab", weapon.id)
    if not prefab then
        last_message = tr("%s is not available here", weapon.name)
        return
    end
    -- Prefabs load in the background, so ask for it and try again next frame.
    if not prefab:call("get_Ready") then
        deadline = deadline or os.clock() + 5
        if os.clock() > deadline then
            last_message = tr("%s did not load in time", weapon.name)
            return
        end
        prefab:call("set_Standby", true)
        last_message = tr("Loading %s...", weapon.name)
        queue(function() add_weapon(weapon, deadline) end)
        return
    end
    sdk.get_managed_singleton("app.InventoryManager")
        :call("createAndAddItem", weapon.id, 1, weapon.ammo_id, weapon.ammo_count)
    last_message = player.inventory:call("hasItem", weapon.id, true, false) and tr("Added %s", weapon.name)
        or tr("Could not add %s (inventory full?)", weapon.name)
end

-- createAndAddItem wants a free slot even for things the game keeps outside the case,
-- such as materials. Those must be marked hidden first, as compoundImplement does.
-- The item's prefab must be ready.
local function create_item(id, count)
    local spec = sdk.get_managed_singleton("app.ItemSpecification"):call("findItemSpec", id)
    local category = spec and spec:call("categoryOf")
    if category and spec:call("isHidable", category:call("get_hash")) then
        local work = sdk.create_instance("app.ItemCore.InstanceWork"):add_ref()
        work:call("set_itemID", id)
        work:call("set_stackSize", count)
        work:call("set_isHidden", true)
        player.inventory:call("addItem", work, false, true, true)
    else
        sdk.get_managed_singleton("app.InventoryManager"):call("createAndAddItem", id, count, 0, 0)
    end
end

-- Same steps as app.GUIShopBuy.onEquipDecideDialog: the part stays in the inventory as
-- a hidden item, and the gun gets a CustomPartsWork that refers to it.
local function attach_part(work, part, deadline, added)
    if not player or not player.inventory then return end
    local inventory = player.inventory
    local gun = inventory:call("findItemCore", work, false)
    if not gun then
        last_message = "That gun is no longer in the inventory"
        return
    end
    if has_part(work, part.id) then return end

    local item
    each(inventory:call("findItems", part.id, true, false), function(i) item = item or i end)
    local item_work = item and item:call("get_work")
    if not item_work then
        deadline = deadline or os.clock() + 5
        if os.clock() > deadline then
            last_message = tr("Could not add %s (inventory full?)", part.name)
            return
        end
        if not added then
            local prefab = sdk.get_managed_singleton("app.ItemSpecification"):call("findPrefab", part.id)
            if prefab:call("get_Ready") then
                create_item(part.id, 1)
                added = true
            else
                prefab:call("set_Standby", true)
            end
        end
        queue(function() attach_part(work, part, deadline, added) end)
        return
    end

    local parts_work = sdk.create_instance("app.ItemCore.InstanceWork.CustomPartsWork"):add_ref()
    parts_work:call("set_itemID", part.id)
    parts_work:call("set_isActive", true)
    item_work:call("set_isHidden", true)
    work:call("get_customPartsWork"):call("Add", parts_work)
    gun:call("makeCustomParameter")
    gun:call("onAttachment", item)
    last_message = tr("Attached %s", part.name)
end

-- The game never removes parts, but it rebuilds the model and stats from the parts list
-- every time, so taking the part off the list and rebuilding is enough.
local function detach_part(work, part)
    if not player or not player.inventory then return end
    local inventory = player.inventory
    local gun = inventory:call("findItemCore", work, false)
    if not gun then
        last_message = "That gun is no longer in the inventory"
        return
    end
    -- DLC parts are separate objects that the gun keeps using.
    if gun:call("get_isAttachmentSpecialItem") and gun:call("get_specialAttachmentItemId") == part.id then
        last_message = tr("%s cannot be removed", part.name)
        return
    end

    local parts, removed = work:call("get_customPartsWork"), false
    for i = parts:call("get_Count") - 1, 0, -1 do
        if parts:call("get_Item", i):call("get_itemID") == part.id then
            parts:call("RemoveAt", i)
            removed = true
        end
    end
    if not removed then return end
    gun:call("makeCustomParameter")
    clamp_magazine(work)

    local hidden = {}
    each(inventory:call("findItems", part.id, true, false), function(item)
        local item_work = item:call("get_work")
        if item_work and item_work:call("get_isHidden") then hidden[#hidden + 1] = item_work end
    end)
    for _, item_work in ipairs(hidden) do inventory:call("removeItem", item_work, true) end
    last_message = tr("Removed %s", part.name)
end

-- Opening game menus from anywhere. Both follow the game's own callers: pause, open,
-- then release the pause once the menu reports that it is done.
local OPERATION_FINISHED = 2238269272 -- app.OperationResultBase operation "Finished"
local SHOP_GUI = 4030750821           -- app.GUIName.ShopHash
local DEFAULT_SHOP = 3294197828       -- what OpenShopMenuAction uses when none is active

local function static_value(type_name, field)
    return sdk.find_type_definition(type_name):get_field(field):get_data(nil)
end

local function set_pause(on)
    local service, pause = sdk.find_type_definition("app.GlobalService"), static_value("app.PauseType", "InGamePartialNoMenu")
    if on then
        service:get_method("requestPause"):call(nil, pause, true)
    else
        service:get_method("requestReleasePause"):call(nil, pause)
    end
end

-- open() returns a function that tells whether the menu is still up, and for some menus one
-- that closes it.
local function open_game_menu(name, open)
    if not player or not player.inventory then
        last_message = "Load a save first"
        return
    end
    if open_menu or in_shop() or sdk.find_type_definition("app.PauseProxy"):get_method("get_isPause"):call(nil) then
        last_message = "Close the game's current menu first"
        return
    end
    set_pause(true)
    local ok, is_open, close = pcall(open)
    if not ok then
        set_pause(false)
        error(is_open, 0)
    end
    open_menu = { name = name, is_open = is_open, close = close }
    last_message = name == "shop" and "Shop opened. Close this window to use it."
        or "Save menu opened. Close this window to use it."
end

local function update_open_menu()
    if not open_menu then return end
    local ok, still_open = pcall(open_menu.is_open)
    if ok and still_open then return end
    local close = open_menu.close
    open_menu = nil
    set_pause(false)
    if ok and close then close() end -- as OpenShopMenuAction.end does
    if not ok then error(still_open, 0) end
end

local function close_shop()
    if open_menu and open_menu.close then open_menu.close() end
end

-- app.OpenShopMenuAction
local function open_shop()
    open_game_menu("shop", function()
        local assortment = sdk.get_managed_singleton("app.ShopAssortmentManager")
        if assortment:call("get_shopAssortment") == 0 then assortment:call("activateShop", DEFAULT_SHOP) end
        local handle = sdk.get_managed_singleton("app.GUIManager"):call("createGUI", SHOP_GUI, false):add_ref()
        local result = sdk.create_instance("app.GUIShop.OperationResult"):add_ref()
        result:set_field("contentsID", 2315527539) -- app.GUIShopMode.MenuHash
        handle:call("get_driver"):call("get_order")
            :call("openShop", static_value("app.GUIShopMode", "Menu"), 0, true, result)
        return function()
            return result:call("get_operation") ~= OPERATION_FINISHED and handle:call("isValid")
        end, function()
            -- GUIShop.onHide also hides the page that is open, and sets the result to finished.
            if handle:call("isValid") then
                handle:call("get_driver"):call("get_order"):call("hide", false, true, true, "")
            end
        end
    end)
end

-- app.InteractManualSave
local function open_typewriter()
    local flow = sdk.get_managed_singleton("app.SaveLoadFlowManager")
    if flow:call("get_isExecute") then
        last_message = "The game is already saving or loading"
        return
    end
    open_game_menu("save", function()
        flow:call("requestSlotSaveData")
        return function() return flow:call("get_isExecute") end
    end)
end

-- WeaponGunCore.get_isPlayerEquip is no use here: it is true for every gun the player owns.
local function in_hand(item)
    local equip = player.container:call("get_equipController")
    for _, hand in ipairs({ "get_equipWeaponRight", "get_equipWeaponLeft" }) do
        local weapon = equip and equip:call(hand)
        if weapon and weapon:get_address() == item:get_address() then return true end
    end
    return false
end

-- app.GUIInventory.onContextDiscard
local function discard_item(work, name)
    if not player or not player.inventory then return end
    local item = player.inventory:call("findItemCore", work, false)
    if not item then return end
    if in_hand(item) then
        last_message = tr("Put %s away first", name)
        return
    end
    player.inventory:call("removeItem", work, true)
    last_message = tr("Discarded %s", name)
end

-- The Duke's permanent upgrades. IDs are the app.StatusUp hashes.
local BOOSTS = {
    { "Max health 1",     3522779904 },
    { "Max health 2",     3721463955 },
    { "Max health 3",     3133428765 },
    { "Guard strength 1", 1003293312 },
    { "Guard strength 2", 1008347626 },
    { "Move speed",       4216644824 },
}
local BAGGAGE, MAX_BAGGAGE = 269218988, 3 -- ri5067 "Extra Baggage"

local function buy_boost(boost)
    if not player or not player.order then return end
    -- Applying move speed twice would add its bonus twice.
    if not player.status:call("isApplyCustomize", boost[2]) then
        player.order:call("customLevelUp", boost[2])
    end
    last_message = player.status:call("isApplyCustomize", boost[2]) and tr("%s unlocked", tr(boost[1]))
        or tr("%s is not available for this character", tr(boost[1]))
end

local CP_PRICE = 1948795948 -- app.CPPriceType.NormalHash

-- Only what the shop sells for CP. The "Free" entries come with DLC or story progress.
local function unlock_extras()
    local cp = sdk.get_managed_singleton("app.CPManager")
    if not cp then return end
    local added, owned, total = 0, 0, 0
    each(cp:call("assortments"), function(unit)
        if unit:call("get_priceTypeHash") ~= CP_PRICE then return end
        total = total + 1
        local id = unit:call("get_galleryID")
        if cp:call("hasItem", id) then owned = owned + 1 return end
        cp:call("open", id)
        cp:call("unlock", id)
        cp:call("buy", id, true, 0) -- true: free of charge; 0: not tied to a DLC
        if cp:call("hasItem", id) then added = added + 1 end
    end)
    local failed = total - owned - added
    if total == 0 then
        last_message = "The extra content list is not loaded yet"
    elseif owned == total then
        last_message = tr("You already own all %d extra content items", total)
    else
        last_message = failed > 0 and tr("Extra content: %d unlocked, %d already owned, %d FAILED", added, owned, failed)
            or tr("Extra content: %d unlocked, %d already owned", added, owned)
    end
end

local function add_item(name, id, count, deadline)
    if not player or not player.inventory then return end
    local specs = sdk.get_managed_singleton("app.ItemSpecification")
    local prefab, spec = specs:call("findPrefab", id), specs:call("findItemSpec", id)
    local basic = spec and spec:call("get_basic")
    if not prefab or not basic then
        last_message = tr("%s is not available here", name)
        return
    end
    if not prefab:call("get_Ready") then
        deadline = deadline or os.clock() + 5
        if os.clock() > deadline then
            last_message = tr("%s did not load in time", name)
            return
        end
        prefab:call("set_Standby", true)
        queue(function() add_item(name, id, count, deadline) end)
        return
    end
    local function total() return player.inventory:call("getTotalStackSize", id, true, false) end
    -- One full stack at a time, until done or the inventory takes no more.
    local start = total()
    local stack, have = math.max(basic:call("get_maxStackSize"), 1), start
    while have - start < count do
        create_item(id, math.min(stack, count - (have - start)))
        local now = total()
        if now <= have then break end
        have = now
    end
    local added = have - start
    last_message = added >= count and tr("Added %s x%d", name, added)
        or tr("No room: added %d of %d %s", added, count, name)
end

local EMPTY_ID = 2180083513 -- hash of an empty name; recipes that need no unlock use this or 0

local function add_all_recipes()
    if not player then return end
    local files = sdk.get_managed_singleton("app.FileManager")
    local specs = sdk.get_managed_singleton("app.ItemSpecification")
    local found, added = 0, 0
    each_recipe(function(recipe)
        local id = recipe:call("get_keyItemID")
        if id == 0 or id == EMPTY_ID or not specs:call("findPrefab", recipe:call("get_itemID")) then return end
        found = found + 1
        if not files:call("hasRecipe", id) then
            files:call("addRecipe", id)
            if files:call("hasRecipe", id) then added = added + 1 end
        end
    end)
    last_message = found == 0 and "No recipes found here"
        or added == 0 and "You already have every recipe"
        or tr("Added %d recipes", added)
end

local function baggage_count()
    return player.inventory:call("getTotalStackSize", BAGGAGE, true, false)
end

local function buy_baggage(deadline)
    if not player or not player.inventory then return end
    local before = baggage_count()
    if before >= MAX_BAGGAGE then
        last_message = "The inventory is already at its largest"
        return
    end
    local prefab = sdk.get_managed_singleton("app.ItemSpecification"):call("findPrefab", BAGGAGE)
    if not prefab then
        last_message = "Extra Baggage is not available here"
        return
    end
    if not prefab:call("get_Ready") then
        deadline = deadline or os.clock() + 5
        if os.clock() > deadline then
            last_message = "Extra Baggage did not load in time"
            return
        end
        prefab:call("set_Standby", true)
        queue(function() buy_baggage(deadline) end)
        return
    end
    local function level() return player.inventory:call("get_extendLevel"):call("get_value") end
    local old_level = level()
    create_item(BAGGAGE, 1)
    if baggage_count() <= before then
        last_message = "Could not add Extra Baggage"
        return
    end
    -- The game recounts the bags on load; until then the item's own hook has to grow the case.
    if level() == old_level then player.inventory:call("addExtendLevel") end
    last_message = "Inventory space increased"
end

-- Only characters with upgrade levels can be asked about them. For the others the game's
-- lists are empty and isApplyCustomize throws.
local function has_boosts()
    if not player.order or not player.status then return false end
    local core = player.container:call("get_characterCore")
    local work = core and core:call("get_customizeWork")
    if not work then return false end
    for _, name in ipairs({ "healthCustomWork", "guardCustomWork", "agilityCustomWork" }) do
        local levels = work:get_field(name)
        if not levels or levels:call("get_Count") == 0 then return false end
    end
    return true
end

local function refresh_view()
    local v = { items = {}, guns = {} }
    if player then
        if not player.weapons then player.weapons = guarded("weapon list", build_weapons) end
        v.weapons = player.weapons
        v.health = player.damage:call("get_health")
        v.max_health = player.damage:call("get_maxHealth")
        if has_boosts() then
            v.boosts = {}
            for i, boost in ipairs(BOOSTS) do
                v.boosts[i] = player.status:call("isApplyCustomize", boost[2])
            end
        end
        if player.inventory then
            v.baggage = baggage_count()
            v.money = player.inventory:call("get_money")
            each(player.inventory:call("get_items"), function(item)
                local work = item:call("get_work")
                if work and (not work:call("get_isHidden") or MATERIALS[work:call("get_itemID")]) then
                    v.guns[#v.guns + 1] = read_upgrades(item, work)
                    local id, spec = work:call("get_itemID"), item:call("get_spec")
                    local basic = spec and spec:call("get_basic")
                    v.items[#v.items + 1] = {
                        work = work,
                        name = basic and display_name(id, basic) or item_name(id),
                        stack = work:call("get_stackSize"),
                        key = work:call("get_itemCategoryHash") == KEY_ITEM_CATEGORY,
                    }
                end
            end)
        end
    end
    local cp = sdk.get_managed_singleton("app.CPManager")
    v.cp = cp and cp:call("get_cpPoint")
    view = v
end

---------------------------------------------------------------- ESP and aimbot
local AIM_POINTS = { "Head", "Body", "Nearest" }
local HEAD_JOINTS = { "head", "head_0", "neck_1", "neck_0", "neck" }
local BODY_JOINTS = { "spine_2", "spine_1", "chest", "spine_0", "spine", "hips", "hip", "cog" }

-- By the em#### code that starts the object's name. Only the ones confirmed by what the
-- enemy's class does in the game's code; the rest show their code.
local ENEMY_NAMES = {
    ["1000"] = "Lady Dimitrescu",
    ["1030"] = "Soldat", -- Eins and Zwei share this one
    ["1031"] = "Soldat Panzer",
    ["1032"] = "Soldat Jet",
    ["1040"] = "Sturm",
    ["1060"] = "Urias",
    ["1061"] = "Urias",
    ["1062"] = "Urias",
    ["1230"] = "Lady Dimitrescu",
    ["1240"] = "Lycan",
    ["1250"] = "Moroaica",
    ["1251"] = "Hauler",
    ["1260"] = "Bela",
    ["1261"] = "Cassandra",
    ["1262"] = "Daniela",
    ["1270"] = "Samca",
    ["1280"] = "Varcolac",
    ["1301"] = "Moreau",
    ["1302"] = "Moreau",
    ["1310"] = "Heisenberg",
    ["1320"] = "Mother Miranda",
    ["1370"] = "Angie",
    ["1372"] = "Doll",
    ["1373"] = "Doll",
    ["1374"] = "Doll",
    ["1375"] = "Doll",
    ["1380"] = "The Baby",
    ["3000"] = "Crow",
    ["3020"] = "Pig",
    ["3070"] = "Chicken",
    ["3080"] = "Goat",
    ["3090"] = "Fish",
    ["3100"] = "Fish",
}

local function enemy_name(object_name)
    return ENEMY_NAMES[object_name:match("^[eE]m(%d%d%d%d)")] or object_name
end

-- Animals are in the game's enemy list too. Their codes start with 3, but
-- em3081 has a punch attack, so it counts as an enemy.
local function is_animal(object_name)
    local code = object_name:match("^[eE]m(3%d%d%d)")
    return code ~= nil and code ~= "3081"
end

local targets = {}      -- living enemies: { key, go, transform, damage, name, animal, head, body }
local active_enemies = 0
local aim_target = nil  -- the entry of targets the aimbot is following
local last_aim = 0
local esp_view = nil    -- snapshot for drawing: { fov, enemies }
local cast_ray, cast_query, cast_result, bullet_filter, damage_filter
local trigger = nil     -- while the triggerbot is on an enemy: { pressed, since }
local fire_ids = nil    -- the input ids of the fire button

-- Enemies do not share one skeleton, so look for the usual names, then fall back to
-- the points the game's own aim assist uses.
local function find_joints(target, container)
    local by_name = {}
    local joints = target.transform:call("get_Joints")
    if not joints then return end
    for _, joint in ipairs(joints:get_elements()) do
        local name = joint:call("get_Name")
        if name then by_name[name:lower()] = joint end
    end
    local function first(names)
        for _, name in ipairs(names) do
            if by_name[name] then return by_name[name] end
        end
    end
    local assist = nil
    each(try_call(try_call(container, "get_aimAssist"), "get_units"), function(unit)
        assist = assist or unit:get_field("joint")
    end)
    target.head = first(HEAD_JOINTS) or assist
    target.body = first(BODY_JOINTS) or assist
end

local function refresh_targets()
    local old, list, still_active = {}, {}, false
    for _, t in ipairs(targets) do old[t.key] = t end
    active_enemies = 0
    local manager = (cfg.esp or cfg.aimbot or cfg.triggerbot) and player and sdk.get_managed_singleton("app.EnemyManager")
    each(manager and manager:call("getActiveEnemy()"), function(e)
        local go = e:call("get_GameObject")
        -- The Duke is in the game's enemy list. ESP, aimbot and triggerbot always ignore him.
        local object_name = go and go:call("get_Name") or ""
        if object_name:find("^[eE]m4070") then return end
        active_enemies = active_enemies + 1
        local container = try_call(e, "get_references")
        local damage = try_call(container, "get_damageController")
        if not go or not damage or damage:call("get_isDead") then return end
        local key = e:get_address()
        local t = old[key]
        if not t or t.go ~= go then
            t = { key = key, go = go, transform = go:call("get_Transform"), damage = damage,
                name = enemy_name(object_name), animal = is_animal(object_name) }
        end
        if not t.head and not t.body then find_joints(t, container) end
        list[#list + 1] = t
        still_active = still_active or t == aim_target
    end)
    targets = list
    if not still_active then aim_target = nil end
end

local function is_alive(t)
    return t.go:call("get_Valid") and not t.damage:call("get_isDead")
end

local function target_points(t)
    local root = t.transform:call("get_Position")
    local head = t.head and t.head:call("get_Position")
    local body = t.body and t.body:call("get_Position")
    local fallback = Vector3f.new(root.x, root.y + 1.0, root.z)
    return head or body or fallback, body or head or fallback, root
end

-- Position and axes of the camera. Cameras look along their negative Z axis.
local function camera_pose()
    local camera = sdk.get_primary_camera()
    if not camera then return nil end
    local m = camera:call("get_WorldMatrix")
    return Vector3f.new(m[3].x, m[3].y, m[3].z), Vector3f.new(-m[2].x, -m[2].y, -m[2].z), camera
end

-- The engine does not check the object behind a hit: when it was just destroyed, its address leads
-- nowhere and REFramework raises "is not a managed object". Such a hit counts as nothing there.
-- Any other error is passed on, see targeting().
function files.hit_object(index)
    local ok, hit, root = pcall(function()
        local collidable = cast_result:call("getContactCollidable", index)
        local go = collidable and collidable:call("get_GameObject")
        if not go or not go:call("get_Valid") then return nil end
        local transform = go:call("get_Transform")
        return go, transform and transform:call("get_Root")
    end)
    if ok then return hit, root end
    if not tostring(hit):find("is not a managed object", 1, true) then error(hit, 0) end
    return nil
end

-- The same filter the game's aim assist uses to check that a target can be hit. Do not use
-- app.CollisionManager.castRay for this: its castResult is a ref parameter, and passing the
-- object itself makes the engine write the hit over its own type information.
-- Calls visit(object, its root transform, index) for everything the ray hits except the
-- player, nearest first, until it returns something other than nil.
local function cast(from, to, filter, visit)
    cast_query:call("set_FilterInfo", filter)
    cast_query:call("setRay(via.vec3, via.vec3)", from, to)
    cast_result:call("clear")
    cast_ray:call(nil, cast_query, cast_result)
    local own = player.go:call("get_Transform")
    for i = 0, math.min(cast_result:call("get_NumContactPoints"), 16) - 1 do
        local hit, root = files.hit_object(i)
        if hit and hit ~= player.go and root ~= own then
            local result = visit(hit, root, i)
            if result ~= nil then return result end
        end
    end
    return nil
end

local function prepare_cast()
    if cast_ray then return end
    bullet_filter = sdk.find_type_definition("app.PlayerDefine.PlayerCastFilter")
        :get_method("get_EffectCheckBullet"):call(nil)
    damage_filter = static_value("app.CollisionManager.Filter", "DamageCheckDefault")
    cast_result = sdk.create_instance("via.physics.CastRayResult"):add_ref()
    cast_query = sdk.create_instance("via.physics.CastRayQuery"):add_ref()
    cast_query:call("clearOptions")
    cast_query:call("enableAllHits")
    cast_query:call("enableNearSort")
    cast_ray = sdk.find_type_definition("via.physics.System")
        :get_method("castRay(via.physics.CastRayQuery, via.physics.CastRayResult)")
end

local function can_see(from, to, t)
    prepare_cast()
    -- The first thing that is not the player decides.
    return cast(from, to, bullet_filter, function(hit, root)
        return hit == t.go or root == t.transform
    end) ~= false
end

-- Rays are not free, so each enemy is checked ten times a second.
local function update_visible(t, from, to)
    local now = os.clock()
    if t.visible == nil or now >= t.next_check then
        t.visible = can_see(from, to, t)
        t.next_check = now + 0.1
    end
    return t.visible
end

local function wrap_degrees(a) return (a + 180.0) % 360.0 - 180.0 end

-- Turn needed to look from the camera at a point, in degrees: yaw (left is positive),
-- pitch (up is positive) and the angle between the point and the crosshair.
local function angles_to(from, forward, to)
    local x, y, z = to.x - from.x, to.y - from.y, to.z - from.z
    local length = math.sqrt(x * x + y * y + z * z)
    if length < 0.01 then return nil end
    x, y, z = x / length, y / length, z / length
    local function clamp(v) return math.max(-1.0, math.min(1.0, v)) end
    local yaw = math.deg(math.atan(-x, -z) - math.atan(-forward.x, -forward.z))
    local pitch = math.deg(math.asin(clamp(y)) - math.asin(clamp(forward.y)))
    local off = math.deg(math.acos(clamp(x * forward.x + y * forward.y + z * forward.z)))
    return wrap_degrees(yaw), pitch, off
end

local function aim_at(t, from, forward, max_angle)
    if (t.animal and not cfg.aim_animals) or not is_alive(t) then return nil end
    local head, body = target_points(t)
    local at_body = cfg.aim_point == 2
    local point = at_body and body or head
    local yaw, pitch, off = angles_to(from, forward, point)
    if cfg.aim_point == 3 then
        local yaw2, pitch2, off2 = angles_to(from, forward, body)
        if off2 and (not off or off2 < off) then
            at_body, point, yaw, pitch, off = true, body, yaw2, pitch2, off2
        end
    end
    if not off or off > max_angle then return nil end
    if cfg.aim_visible and not update_visible(t, from, point) then return nil end
    return { yaw = yaw, pitch = pitch, off = off, body = at_body }
end

-- Silent aim. Its field aim is where a shot fired now goes: { target, body }. False: nowhere, the
-- crosshair is on something else the player may want to shoot. Nil: no target.
files.silent = { on_object = false, next_check = 0 }

function files.silent.reacts(go)
    for _, c in ipairs(go:call("get_Components"):get_elements()) do
        if c:get_type_definition():is_a("app.HitController") then return true end
    end
    return false
end

-- Whether the crosshair is on something other than a target that can be shot, such as an explosive
-- barrel, a crate or an animal. Checked ten times a second, like the enemies.
function files.silent.object_under_crosshair(from, forward)
    local now = os.clock()
    if now < files.silent.next_check then return files.silent.on_object end
    files.silent.next_check = now + 0.1
    prepare_cast()
    local to = Vector3f.new(from.x + forward.x * 100.0, from.y + forward.y * 100.0, from.z + forward.z * 100.0)
    local point, object
    cast(from, to, damage_filter, function(hit, root, i)
        local animal = false
        for _, t in ipairs(targets) do
            if (hit == t.go or root == t.transform) and is_alive(t) then
                if cfg.aim_animals or not t.animal then return false end -- the target itself
                animal = true
            end
        end
        local root_go = root and root:call("get_GameObject")
        if not animal then
            -- The dead and the Duke are looked past.
            for _, go in ipairs({ hit, root_go }) do
                if (go:call("get_Name") or ""):find("^[eE]m%d%d%d%d") then return nil end
            end
            if not files.silent.reacts(hit) and not (root_go and root_go ~= hit and files.silent.reacts(root_go)) then
                return nil
            end
        end
        point = cast_result:call("getContactPoint", i):get_field("Position")
        object = { go = hit, transform = root }
        return true
    end)
    files.silent.on_object = object ~= nil and can_see(from, point, object)
    return files.silent.on_object
end

-- lateUpdate adds these two fields, in degrees, to the player's own camera input and
-- then clears them, so the game's limits and state stay correct. They are assigned, not
-- added to, because nothing clears them while the game is paused. Negative is up: recoil
-- goes through addVerticalRotation, which subtracts.
local function update_aimbot()
    local now = os.clock()
    local dt = math.min(now - last_aim, 0.1)
    last_aim = now
    files.silent.aim = nil
    local view_camera = cfg.aimbot and player and player.container:call("get_playerCamera")
    if not view_camera or (not cfg.aim_always and not view_camera:call("get_isGunAim"))
        or try_call(player.status, "get_isEventActionActive") then
        aim_target = nil
        return
    end
    local from, forward = camera_pose()
    if not from then return end

    -- Stay on the current enemy until it dies, hides or leaves the area. With silent aim the
    -- player chooses, so it is always the one nearest to the crosshair.
    local aim = aim_target and not cfg.aim_silent and aim_at(aim_target, from, forward, cfg.aim_fov * 1.25)
    if not aim then
        aim_target = nil
        for _, t in ipairs(targets) do
            local found = aim_at(t, from, forward, cfg.aim_fov)
            if found and (not aim or found.off < aim.off) then aim, aim_target = found, t end
        end
    end
    if not aim then return end
    if cfg.aim_silent then
        if files.silent.object_under_crosshair(from, forward) then
            aim_target, files.silent.aim = nil, false
            return
        end
        files.silent.aim = { target = aim_target, body = aim.body }
        return
    end
    local share = cfg.aim_smooth <= 0 and 1.0 or 1.0 - math.exp(-dt * 30.0 / cfg.aim_smooth)
    view_camera:set_field("AdditionalHorizontalRotation", aim.yaw * share)
    view_camera:set_field("AdditionalVerticalRotation", -aim.pitch * share)
end

-- The living enemy under the crosshair, found like PlayerCamera.checkAimAtEnemy does: the
-- bullet filter only stops at the world, enemies' hit areas need the damage filter.
local function enemy_under_crosshair()
    local from, forward = camera_pose()
    if not from then return nil end
    prepare_cast()
    local to = Vector3f.new(from.x + forward.x * 100.0, from.y + forward.y * 100.0, from.z + forward.z * 100.0)
    local point
    local target = cast(from, to, damage_filter, function(hit, root, i)
        for _, t in ipairs(targets) do
            if (hit == t.go or root == t.transform) and (cfg.aim_animals or not t.animal) and is_alive(t) then
                point = cast_result:call("getContactPoint", i):get_field("Position")
                return t
            end
        end
    end)
    return target and can_see(from, point, target) and target or nil
end

-- Whether a shot fired now would hit an enemy. Silent aim may have a target behind a wall, when
-- "Only visible" is off: that one is not worth the ammo.
function files.silent.would_hit()
    local aim = files.silent.aim
    if aim == false then return false end
    if aim and is_alive(aim.target) then
        local from = camera_pose()
        local head, body = target_points(aim.target)
        if from and update_visible(aim.target, from, aim.body and body or head) then return true end
    end
    return enemy_under_crosshair() ~= nil
end

-- Decides whether the fire button counts as pressed this frame; the isRequested hook does
-- the pressing. Automatic guns are held. Others must see the button released between shots.
local function update_triggerbot()
    local old = trigger
    trigger = nil
    if not cfg.triggerbot or not player then return end
    local view_camera = player.container:call("get_playerCamera")
    local aiming = view_camera and view_camera:call("get_isGunAim")
    if not view_camera or (not aiming and not cfg.trigger_always)
        or try_call(player.status, "get_isEventActionActive")
        or sdk.find_type_definition("app.PauseProxy"):get_method("get_isPause"):call(nil) then
        return
    end
    -- An empty gun would only click, and could get in the way of reloading.
    local gun = try_call(player.container:call("get_equipController"), "get_equipWeaponRight")
    local shootable = try_call(gun, "get_isShootable")
    if shootable == false and not try_call(gun, "get_isLoadNumInfinity") then return end
    -- Not a gun: without aiming, the fire button would swing the knife or throw something.
    if shootable == nil and not aiming then return end
    if not files.silent.would_hit() then return end

    if not fire_ids then
        fire_ids = {
            [static_value("app.Input.PlayerInputID", "AttackRightTrigger")] = true,
            [static_value("app.Input.PlayerInputID", "AttackRightDown")] = true,
        }
    end
    local now = os.clock()
    if not old then
        trigger = { pressed = true, since = now }
    elseif try_call(gun, "enableFullAuto") then
        trigger = { pressed = true, since = now }
    elseif now - old.since >= 0.05 then
        trigger = { pressed = not old.pressed, since = now }
    else
        trigger = old
    end
end

-- Mercenaries Chris has no command to use a healing item or to zoom a scope. Give him Ethan's.
-- They belong to this player object, so there is nothing to undo. He has no block either: its
-- key is his left hook, as in The Mercenaries.
-- On a controller the hook and healing are the same button. Healing goes first when he is hurt.
local function update_buttons()
    if not player or not player.merc_chris then return end
    local updater = player.container:call("get_inputUpdater")
    if not updater then return end
    local buttons = player.buttons
    if not buttons then
        local to_id = sdk.find_type_definition("app.Input.InputUpdater"):get_method("inputNameToId")
        local hook_id = to_id:call(nil, "JubAttackTriggr") -- sic
        if not updater:call("getInputInfoGroup", hook_id) then return end -- not set up yet
        local heal_id, missing = to_id:call(nil, "QuickUseItem"), {}
        for _, id in ipairs({ heal_id, to_id:call(nil, "SniperZoom") }) do
            missing[id] = not updater:call("getInputInfoGroup", id)
        end
        if missing[heal_id] then
            local file = files.get("app.Input.InputUserData",
                "Character/ch/Prefab/pl/pl1000/UserData/Command/PlayerCommand.user", "InputList")
            if not file then return end -- still loading
            each(file:get_field("InputList"), function(command)
                local wanted = false
                each(command:get_field("Names"), function(name)
                    wanted = wanted or missing[to_id:call(nil, name)] == true
                end)
                if wanted then updater:call("registerCommand", command, 1000) end
            end)
        end
        buttons = { hook = hook_id, heal = updater:call("getInputInfoGroup", heal_id) }
        player.buttons = buttons
    end
    buttons.hurt = player.damage:call("get_health") < player.damage:call("get_maxHealth")
        and player.inventory ~= nil and player.inventory:call("hasItem", 1429493426, true, false) -- first aid med
end

-- The Mercenaries characters attack with items from the inventory, which that mode registers and
-- hands out: { item, name, count, used up, ammo loaded, how much }. From *_InitialItems.user. They only look for items
-- that are not hidden, so create_item is no use here.
files.kits = {
    mercchris = {
        { 2259141504, "fists", 1 }, -- ri3134: hit areas and damage of his punches
        { 3483230143, "handgun", 1, false, 3047784958, 17 }, -- ri3130
        { 612651109, "rifle", 1, false, 1667590199, 100 }, -- ri3129
        { 3043969894, "knife", 1 }, -- ri3128
        { 3047784958, "handgun ammo", 100, true },
        { 1667590199, "rifle ammo", 100 }, -- the story has none, so it is refilled
        { 1839283402, "flashbangs", 2, true },
    },
    heisenberg = { -- the same as in his own mode (Geek_InitialItems.user)
        { 118356972, "hammer", 1 }, -- ri3133, equipped by itself when his hands are empty
        { 4086444265, "scrap launcher", 1 }, { 60032368, "sawblades", 1 }, { 1173413721, "flashbang launcher", 1 },
        { 3713666955, "Magnetic Field", 1 }, { 1839283402, "flashbangs", 2, true },
    },
    dimitrescu = {
        { 2585510061, "claws", 1 }, { 113467120, "vanity", 1 }, { 1315928764, "insects", 1 },
        { 1891481253, "wine", 2, true },
    },
}

-- The files with those items' data. A save with such an item needs them before it is loaded.
-- Asked for while the game was still starting, some of the files these lists need never arrived (seen
-- once, 14 files). So wait until the start is over, except when a character is loading already.
function files.game_started()
    if files.started then return true end
    local manager = sdk.get_managed_singleton("app.SceneTransitionManager")
    local view = manager and manager:call("get_CurrentView")
    local now = os.clock()
    if not view or view == "" or view == "BootFlow" or manager:call("get_isRunningTransition") then
        files.calm_since = nil
        return false
    end
    files.calm_since = files.calm_since or now
    files.started = now >= files.calm_since + 3
    return files.started
end

function files.register_items(now)
    if files.items_ready or not files.kits[(CHARACTERS[cfg.character] or {})[2]] then return end
    if not now and not files.game_started() then return end
    local specs = sdk.get_managed_singleton("app.ItemSpecification")
    if not specs then return end
    local folder = "_GE/GameFlow/Mercenaries/System/UserData/MercenariesGE_"
    local items = files.get("app.ItemSpecificationData", folder .. "ItemSpectification.user", "SpecUnits") -- sic
    local custom = files.get("app.CustomizeItemSpecificationData", folder .. "CustomizeItemSpecification.user",
        "CustomizeItemPerformance")
    local prefabs = files.get("app.InventoryItemPrefabHolder", folder .. "ItemPrefabHolder.user", "Units")
    if not items or not custom or not prefabs then return end
    files.items_ready = true
    -- They stay registered when the scripts are reset.
    local known = specs:call("findItemSpec", 118356972)
    if known and known:call("get_itemID") == 118356972 then return end
    items:call("optimize")
    custom:call("optimize")
    specs:call("register(app.ItemSpecificationData)", items)
    specs:call("register(app.CustomizeItemSpecificationData)", custom)
    specs:call("register(app.InventoryItemPrefabHolder)", prefabs)
    specs:call("registerTPS", prefabs)
    log.info("[re8_trainer] Mercenaries items registered")
end

-- The game loads the rooms around the player only if it finds the player at one moment while
-- loading. A character that loads slower is missed, and stands in a void. This is the game's own
-- request; it does nothing without a player.
function files.update_rooms()
    if not player or not player.swapped or player.rooms_done then return end
    local now = os.clock()
    player.next_rooms = player.next_rooms or now + 1
    if now < player.next_rooms then return end
    local rooms = sdk.get_managed_singleton("app.EnvSceneManager")
    if not rooms or rooms:call("get_CannotUpdate") then return end -- the game has not asked yet
    if rooms:get_field("PlMoveController") then player.rooms_done = true return end
    player.next_rooms, player.room_tries = now + 1, (player.room_tries or 0) + 1
    if player.room_tries > 10 then
        player.rooms_done = true
        error("the game did not find the character, the world stays empty")
    end
    rooms:call("requestEnableUpdate")
    log.info("[re8_trainer] world not loading, asked again: "
        .. (rooms:get_field("PlMoveController") and "found the character" or "still not found"))
end

-- Heisenberg fires a blade only while his status says he is loading it. Changing weapon meanwhile
-- clears that status, and the blade then hangs in front of him for good. This is the game's own cancel.
function files.free_projectile()
    if not player or player.swapped ~= "heisenberg" then return end
    local shells = player.container:call("get_scrapBulletController")
    if not shells or shells:get_field("CurrentState") ~= 1 or player.status:call("get_isLoadingScrap") then
        player.stuck_since = nil
        return
    end
    local now = os.clock()
    player.stuck_since = player.stuck_since or now
    if now < player.stuck_since + 0.5 then return end
    player.stuck_since = nil
    shells:call("requestInterruptLoading")
    log.info("[re8_trainer] projectile was stuck, cancelled it")
end

-- The healing animation runs on two layers of the body, and both clean up when it ends. The first
-- forgets the item, the second then asks the forgotten item for its weapon. That failed every frame,
-- no action could begin any more, and the character froze as soon as he stopped walking.
for type_name, method_name in pairs({
    ["app.PlayerItemUsePl2001.<>c__DisplayClass19_0"] = "<processUseItem>b__3",
    ["app.PlayerItemUsePl4000.<>c__DisplayClass19_0"] = "<processUseItem>b__3",
    ["app.PlayerItemUsePl6000.<>c__DisplayClass15_0"] = "<processUseItem>b__3",
}) do
    hook(type_name, method_name, function(args)
        guarded("healing", function()
            local use = sdk.to_managed_object(args[2])
            if not player or not use:get_field("isUseItemCompleted")
                or player.container:call("get_equipController"):call("get_usingItem") then return end
            use:set_field("isUseItemCompleted", false)
            log.info("[re8_trainer] healing had already been cleaned up")
        end)
    end, function(ret) return ret end)
end

-- Lady Dimitrescu only knows how to use her wine and her other own item. With a First Aid Med nothing
-- happened, but it stayed in use for ever, and she could not use anything again. So it heals at once.
files.med = { id = 1429493426, own = { [1891481253] = true, [3064244992] = true } }
function files.med.use(item)
    if not player or player.damage:call("get_health") >= player.damage:call("get_maxHealth") then return end
    if not item:call("use", player.go) then return end
    player.inventory:call("reduceItem(app.ItemCore.InstanceWork, System.Int32, System.Boolean)",
        item:call("get_work"), 1, false)
    log.info("[re8_trainer] used a healing item")
end

function files.med.release()
    if not player or player.swapped ~= "dimitrescu" or player.med_checked then return end
    local equip = player.container:call("get_equipController")
    if not equip then return end
    player.med_checked = true
    local item = equip:call("get_usingItem")
    if item and not files.med.own[item:call("get_work"):get_field("ItemID")] then
        equip:call("set_usingItem", nil)
        log.info("[re8_trainer] released a stuck healing item")
    end
end

hook("app.PlayerItemUsePl6000", "useItem", function(args)
    local ok, skip = pcall(function()
        local item = sdk.to_managed_object(args[3])
        if not item or files.med.own[item:call("get_work"):get_field("ItemID")] then return false end
        queue(function() files.med.use(item) end)
        return true
    end)
    if ok and skip then return sdk.PreHookResult.SKIP_ORIGINAL end
end, function(ret) return ret end)

-- Her heal key looks for her own items only. Give it a First Aid Med when it finds none. Only when she
-- is hurt: the same key raises her pipe, for the insects and daughters.
hook("app.PlayerItemUsePl6000", "findQuickUseItem", nil, function(ret)
    if sdk.to_int64(ret) ~= 0 then return ret end
    local ok, item = pcall(function()
        if player.damage:call("get_health") >= player.damage:call("get_maxHealth") then return nil end
        local found
        each(player.inventory:call("findItems", files.med.id, false, false), function(i) found = found or i end)
        return found
    end)
    return ok and item and sdk.to_ptr(item) or ret
end)

-- Her Thrill gauge starts to drain 10 seconds after it was filled. Her wine stops that for a while with
-- GaugeStopTimer, so this does the same.
function files.fill_thrill(seconds)
    if not player or player.swapped ~= "dimitrescu" then return end
    local gauge = player.container:call("get_characterCore"):call("get_VampireSystem")
    if not gauge then return end
    local full = gauge:get_field("MaxGaugeUpperLimit")
    if gauge:get_field("CurrentGaugeValue") < full then gauge:call("addGaugeValue", full) end
    if gauge:get_field("GaugeStopTimer") < seconds then gauge:set_field("GaugeStopTimer", seconds) end
end

-- Lady Dimitrescu is a normal body scaled by 1.5, and the game scales all her animations with it. In
-- the story's scripted scenes that puts her camera in the ceiling and leaves her inside walls, so she
-- is of normal size during those, and while crouching, to fit through what everyone else crawls
-- through. Her own grabs are made for her full size.
-- She cannot crawl or squeeze through gaps either: she has no animations for it. So crouching makes
-- her as low as the others are when crawling, with her eyes below 0.8 m, and gaps make her thin.
-- Heights and widths are of everyone else's collision; hers is 2.45 m high.
files.size = { full = 1.5, height = 1.8, low = 0.65, low_height = 0.8, radius = 0.4, thin = 0.15 }
function files.size.is_low()
    return player ~= nil and player.swapped == "dimitrescu" and player.status:call("get_isCrouch") == true
end

function files.size.set(size)
    player.go:call("get_Transform"):call("set_LocalScale", Vector3f.new(size, size, size))
    if player.size then log.info(string.format("[re8_trainer] size %.2f", size)) end
    player.size = size
end

function files.size.update()
    if not player or player.swapped ~= "dimitrescu" then return end
    local low = files.size.is_low()
    local size = low and files.size.low or cfg.normal_size and 1.0 or files.size.full
    if player.status:call("get_isEventActionActive") and not player.status:call("get_isClawGrappleAction")
        and not player.container:call("get_characterCore"):call("isPlayingGrapple") then
        size = 1.0
    end
    if player.size ~= size then files.size.set(size) end
    local move = player.container:call("get_moveController")
    if not move then return end
    -- Doorways are made for the others. The original height is what she needs to stand up again.
    if move:call("get_OriginalControllerHeight") > files.size.height then
        move:call("set_OriginalControllerHeight", files.size.height)
    end
    if move:call("get_ControllerHeight") > files.size.height then
        move:call("setCharacterControllerHeight", files.size.height, 0.1) -- 0 would not be remembered
    end
    local body = move:get_field("CharacterController")
    if player.gap and os.clock() > player.gap then player.gap = nil end
    if body and player.gap then
        body:call("set_Radius", files.size.thin)
        player.thin = true
    elseif body and player.thin then
        body:call("set_Radius", files.size.radius)
        player.thin = nil
    end
    if low then
        -- Turning off the second collision makes her collision as high as when standing, so do it first.
        if move:call("get_IsSubAdjust") then move:call("set_IsSubAdjust", false) end
        if body and body:call("get_Height") > files.size.low_height + 0.01 then
            body:call("set_Height", files.size.low_height)
        end
    end
end

-- Only she gets a second collision, around her head when crouching and in front of her when her claws
-- are near a wall. The latter also made her too high to crawl through anything.
hook("app.PlayerCorePl6000", "enableSubAdiust", function()
    local ok, low = pcall(files.size.is_low)
    if ok and low then return sdk.PreHookResult.SKIP_ORIGINAL end
end, function(ret) return ret end)

-- The game asks her to squeeze through a gap, and she does nothing with it. It lasts for as long as
-- she is in the area of the gap. Do not hook her requestSideWalkEnd: it is empty, and the compiler
-- made one function of all 45,000 empty methods in the game.
hook("app.PlayerMovementPl6000", "requestSideWalk", function()
    if not player or player.swapped ~= "dimitrescu" then return end
    if not player.gap then log.info("[re8_trainer] thin for a gap") end
    player.gap = os.clock() + 20
end, function(ret) return ret end)
hook("app.PlayerSideWalkArea", "onOverlappingSync", function()
    if player and player.gap then player.gap = os.clock() + 0.5 end
end, function(ret) return ret end)

-- A prompt shows when the camera is within reach of it. At full size her eyes are too high for many
-- of them, so they are looked for from a normal height.
files.size.eyes = 0.8 -- metres above everyone else's
hook("app.InteractManager", "GetNearestInteractObj", function(args)
    guarded("prompts", function()
        if not player or player.size ~= files.size.full or sdk.to_int64(args[6]) & 1 == 1 then return end -- 6: crouching
        local from = sdk.to_valuetype(args[4], "via.vec3")
        from:set_field("y", from:get_field("y") - files.size.eyes)
        files.size.from = from -- the game reads it after this hook
        args[4] = sdk.to_ptr(from:address())
    end)
end, function(ret) return ret end)

-- Switching his Magnetic Field needs the ability manager of The Mercenaries, only to change his
-- speed. The story has none, so the switch failed every frame and he stayed in the wind-up for good.
-- This is the same switch without the manager.
files.field = { timer = 0x9C454084, speed = 5 } -- time spent with the field on; level of normal speed
function files.field.missing()
    return player ~= nil and player.swapped == "heisenberg" and merc_manager("get_CacheAbilityManager") == nil
end

function files.field.is_on(mode)
    return mode ~= nil and mode:get_address() == static_value("app.Pl4000.PlayerDefine.Mode", "Magnetized"):get_address()
end

-- Slower while the field is on. Electro-static Shuffle only counts while it is off.
function files.field.set_speed(core, on)
    local config, level = core:call("get_uniqueParameter"):call("get_modeChange"), files.field.speed
    if on then
        level = level - (config:call("get_normal"):call("get_moveSpeedLevel")
            - config:call("get_magnetaized"):call("get_moveSpeedLevel"))
    else
        level = level + player.status:call("get_electroDashLevel")
    end
    player.order:call("requestMercenariesAgility", level)
end

function files.field.switch(core, mode)
    local on = files.field.is_on(mode)
    if not on then
        local scrap = player.container:call("get_floatingScrapController")
        if scrap then scrap:call("endLifting") end
    end
    local field = core:call("get_magnetField")
    if field then
        sdk.find_type_definition("GameObjectExtension"):get_method("setActive"):call(nil, field, on, on)
    end
    player.status:call("set_pl4000Mode", mode)
    guarded("magnetic field speed", files.field.set_speed, core, on)
    log.info("[re8_trainer] magnetic field " .. (on and "on" or "off"))
end

hook("app.PlayerCorePl4000", "changeMode", function(args)
    if not files.field.missing() then return end
    guarded("magnetic field", files.field.switch, sdk.to_managed_object(args[2]), sdk.to_managed_object(args[3]))
    return sdk.PreHookResult.SKIP_ORIGINAL
end, function(ret) return ret end)

-- Electro-static Shuffle was turned on or off. Needs the same manager.
hook("app.Pl4000Order", "notifyRefreshElectroDashLevel", function()
    if not files.field.missing() then return end
    guarded("magnetic field speed", files.field.set_speed, player.container:call("get_characterCore"),
        files.field.is_on(player.status:call("get_pl4000Mode")))
    return sdk.PreHookResult.SKIP_ORIGINAL
end, function(ret) return ret end)

-- Turning the field off asks how long it was on, only for that mode's statistics. The story has no
-- such timer, and asking for it fails.
hook("app.ContentTimer", "getTotalMilliseconds", function(args)
    if sdk.to_int64(args[3]) & 0xFFFFFFFF == files.field.timer and files.field.missing() then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end, function(ret) return ret end)

-- The visual effect of a flashbang (ri3132) thrown by one of our characters crashed the game while
-- it was drawn. An exact copy of it, loaded together with the character, does not. Without the copy
-- there is no effect. The bomb's effect data is shared with Ethan's, so his is put back for him.
files.flash = {
    path = "vfx/editor/trainer/trainer_flash.efx",
    ids = { [1839283402] = true, [1131327709] = true }, -- ri3132 and the story's ri3058, same bomb
}

function files.load_flash()
    local flash = files.flash
    if not player or not player.swapped or flash.loaded == flash.path or flash.tried == player then return end
    flash.tried, flash.holder = player, nil
    local resource = sdk.create_resource("via.effect.EffectResource", flash.path)
    if not resource then error("the flash effect did not load") end
    resource = resource:add_ref()
    flash.resource, flash.holder = resource, resource:create_holder("via.effect.EffectResourceHolder"):add_ref()
    flash.loaded = flash.path
    log.info("[re8_trainer] flash effect loaded")
end

-- -> true when the effect may be played
function files.set_flash(expert)
    local flash = files.flash
    local ours = player ~= nil and player.swapped ~= nil
    if ours and not flash.holder then return false end
    local changed = 0
    each(expert:get_field("DataList"), function(data)
        each(data:get_field("Elements"), function(element)
            if element:call("getResourcesCount") ~= 1 then return end
            if ours then
                flash.original = flash.original or element:call("getResources", 0):add_ref()
                element:call("setResources", 0, flash.holder)
            elseif flash.original then
                element:call("setResources", 0, flash.original)
            end
            changed = changed + 1
        end)
    end)
    return changed > 0 or not ours
end

hook("app.BombDefault", "callExplodeEff", function(args)
    files.flash.bomb = nil
    if not player then return end
    local bomb = sdk.to_managed_object(args[2])
    files.flash.bomb = bomb ~= nil and files.flash.ids[bomb:call("get_createOwnerId")]
end, function(ret)
    files.flash.bomb = nil
    return ret
end)

hook("app.effect.script.EPVExpertExplosionCustom", "playEffect", function(args)
    if not files.flash.bomb then return end
    local expert = sdk.to_managed_object(args[2])
    if not (expert and guarded("flashbang", files.set_flash, expert)) and player.swapped then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end, function(ret) return ret end)

-- One flashbang can break many windows at once, and each throws hundreds of pieces of glass. That
-- filled the memory the game has for drawing such pieces (1 MB a frame), and it crashes when that is
-- full. So only a few things at a time get their flying pieces, the ones nearby first. All still break.
files.debris = { since = 0, shown = 0, skipped = 0 }
function files.allow_debris(expert)
    local debris, now = files.debris, os.clock()
    if now - debris.since > 3 then debris.since, debris.shown, debris.skipped = now, 0, 0 end
    local limit = 3 -- measured: 8 windows took about 800 KB of the 1 MB
    local go = expert:call("get_GameObject")
    if go then
        local place = go:call("get_Transform"):call("get_Position")
        local own = player.go:call("get_Transform"):call("get_Position")
        if (place - own):length() > 20 then limit = 1 end
    end
    if debris.shown < limit then
        debris.shown = debris.shown + 1
        return true
    end
    debris.skipped = debris.skipped + 1
    if debris.skipped == 1 then log.info("[re8_trainer] too much debris at once, leaving some out") end
    return false
end

hook("via.effect.script.EPVExpertDestruction", "playElement", function(args)
    if not player or not player.swapped then return end
    if not guarded("debris", files.allow_debris, sdk.to_managed_object(args[2])) then
        return sdk.PreHookResult.SKIP_ORIGINAL
    end
end, function(ret) return ret end)

-- Icons and names of those items. Without them they are white squares called ri3134 and so on.
function files.register_icons()
    if files.icons_done or not files.items_ready then return end
    local manager = sdk.get_managed_singleton("app.GUIManager")
    local go = manager and manager:call("get_GameObject")
    local icons = go and files.get("app.ItemIconData",
        "_GE/GameFlow/Mercenaries/System/UserData/MercenariesGEItemIconData.user", "Units")
    if not icons then return end
    files.icons_done = true
    -- Both stay when the scripts are reset; this component is only ever added here.
    local message_type = sdk.typeof("via.gui.AdditionalMessage")
    if go:call("getComponent(System.Type)", message_type) then return end
    local resource = sdk.create_resource("via.gui.MessageResource", "Message/GUI/ui_MercenariesPlus.msg")
    if not resource then error("the item names did not load") end
    local holder = resource:add_ref():create_holder("via.gui.MessageResourceHolder"):add_ref()
    manager:call("register(app.ItemIconData)", icons)
    local messages = go:call("createComponent(System.Type)", message_type)
    messages:call("addMessage", holder)
    files.names = { resource, holder }
    log.info("[re8_trainer] Mercenaries item icons and names registered")
end

-- Gives the character what is missing, also when the story takes it away.
-- What only The Mercenaries sells comes back by itself, one at a time.
files.refills = { [1839283402] = true, [1891481253] = true, every = 60 } -- flashbangs, wine

-- Adds up to `count` of a kit item, never more than the kit has.
function files.refill(item, count)
    local inventory = player.inventory
    local missing = item[3] - inventory:call("getTotalStackSize", item[1], false, false)
    count = math.min(count, missing)
    if count <= 0 then return end
    local work
    each(inventory:call("get_items"), function(owned)
        local w = owned:call("get_work")
        if w and w:call("get_itemID") == item[1] and not w:call("get_isHidden") then work = w end
    end)
    if work then
        work:call("set_stackSize", work:call("get_stackSize") + count)
    else
        -- With all quick slots taken this throws after adding the item, as in update_kit.
        local manager = sdk.get_managed_singleton("app.InventoryManager")
        pcall(manager.call, manager, "createAndAddItem", item[1], count, 0, 0)
    end
    log.info("[re8_trainer] refilled " .. count .. " " .. item[2])
end

function files.refill_all()
    for _, item in ipairs(player and player.inventory and files.kits[player.swapped] or {}) do
        if files.refills[item[1]] and player.given and player.given[item[1]] then files.refill(item, item[3]) end
    end
end

-- Seconds since the last one came back. Pauses do not count.
function files.update_refills(kit)
    local now = os.clock()
    local passed = math.min(now - (player.refilled_at or now), 2)
    player.refilled_at = now
    if not player.inventory or sdk.find_type_definition("app.PauseProxy"):get_method("get_isPause"):call(nil) then return end
    player.waiting = player.waiting or {}
    for _, item in ipairs(kit) do
        local id = item[1]
        if files.refills[id] and player.given[id] then
            local full = player.inventory:call("getTotalStackSize", id, false, false) >= item[3]
            local waited = full and 0 or (player.waiting[id] or 0) + passed
            if waited >= files.refills.every then
                waited = 0
                files.refill(item, 1)
            end
            player.waiting[id] = waited
        end
    end
end

function files.update_kit()
    files.register_items()
    local kit = player and files.kits[player.swapped]
    if not kit or not files.items_ready or os.clock() < (player.next_kit or 0) then return end
    player.next_kit = os.clock() + 1
    local manager = sdk.get_managed_singleton("app.InventoryManager")
    local inventory = manager and manager:call("get_activeInventory")
    if not inventory then return end
    player.given = player.given or {}
    for _, item in ipairs(kit) do
        local id, name = item[1], item[2]
        if not (item[4] and player.given[id]) and not inventory:call("hasItem", id, false, false) then
            local prefab = sdk.get_managed_singleton("app.ItemSpecification"):call("findPrefab", id)
            if not prefab then error("no prefab for " .. name) end
            if prefab:call("get_Ready") then
                -- With all quick slots taken this throws after adding the item, which is all we need.
                pcall(manager.call, manager, "createAndAddItem", id, item[3], item[5] or 0, item[6] or 0)
                local added = inventory:call("hasItem", id, false, false)
                if added then
                    player.given[id] = true
                    log.info("[re8_trainer] gave " .. name)
                else
                    -- Sometimes it only shows up a moment later, so one miss means nothing.
                    player.kit_misses = (player.kit_misses or 0) + 1
                    if player.kit_misses == 5 then
                        last_error = "no room in the inventory for: " .. name
                        log.info("[re8_trainer] COULD NOT give " .. name)
                    end
                end
            else
                prefab:call("set_Standby", true)
            end
        elseif item[4] then
            player.given[id] = true -- came with the save
        end
    end
    files.update_refills(kit)
end

-- PlayerComponent.isInputAttack and isInputAttackDown check everything that forbids firing
-- before they ask this, so the game's own rules, fire rate and ammo use still apply.
hook("app.Input.InputUpdater", "isRequested", function(args)
    local storage, id = thread.get_hook_storage(), sdk.to_int64(args[3]) & 0xFFFFFFFF
    local buttons = player and player.buttons
    storage.heal = buttons and buttons.hurt and id == buttons.hook and buttons.heal or nil
    storage.fire = trigger ~= nil and trigger.pressed and fire_ids[id] == true
end, function(ret)
    local storage = thread.get_hook_storage()
    if storage.fire then return TRUE end
    if storage.heal and storage.heal:get_field("IsRequested") then return FALSE end
    return ret
end)

-- Rays are only cast from UpdateBehavior, not while the frame is being rendered.
local function update_visibility()
    if not cfg.esp or not player then return end
    local from = camera_pose()
    if not from then return end
    for _, t in ipairs(targets) do
        if (cfg.esp_animals or not t.animal) and is_alive(t) then
            local head, body, root = target_points(t)
            local x, y, z = root.x - from.x, root.y - from.y, root.z - from.z
            if x * x + y * y + z * z <= cfg.esp_distance * cfg.esp_distance then
                update_visible(t, from, cfg.aim_point == 2 and body or head)
            end
        end
    end
end

-- Values of app.PlayerCamera.CameraType that take the view away from the player. The others
-- also appear in normal play: 2 (ElasticRotation) when hit or crouching, 9 is the quick turn,
-- 12 the ballista, 14 a rifle scope.
local CUTSCENE_CAMERAS = {
    [6] = true,  -- FullAnimation
    [7] = true,  -- InterpRotation2FullAnim
    [10] = true, -- Freeze
    [11] = true, -- Fixed
    [15] = true, -- PhotoMode
}

-- Scripted events, full screen movies, or the game moving the camera itself. In a vehicle it
-- always does, so the camera does not count there, nor in third person, where the camera types
-- are different. The game's own isCutScene flag is missing on most events of chapter 2.
local function in_cutscene()
    if try_call(player.status, "get_isEventActionActive") then return true end
    local movies = sdk.get_managed_singleton("app.MovieManagerApp")
    if try_call(movies, "get_IsPlayingFullScreenMovie") then return true end
    local view_camera = player.container:call("get_playerCamera")
    local solver = view_camera and view_camera:get_field("BaseTransSolver")
    if not solver or view_camera:get_field("RideVehicleObject") then return false end
    local kind = solver:get_field("<currentType>k__BackingField")
    local value = kind and kind:get_field("Value") -- nil in third person
    return CUTSCENE_CAMERAS[value] == true
end

local function update_esp()
    if not player or not (cfg.esp or (cfg.aimbot and cfg.aim_circle)) or in_cutscene() then
        esp_view = nil
        return
    end
    local from, _, camera = camera_pose()
    if not from then esp_view = nil return end
    local v = { fov = camera:call("get_FOV"), enemies = {} }
    for _, t in ipairs(cfg.esp and targets or {}) do
        if (cfg.esp_animals or not t.animal) and is_alive(t) then
            local head, _, root = target_points(t)
            local x, y, z = root.x - from.x, root.y - from.y, root.z - from.z
            local distance = math.sqrt(x * x + y * y + z * z)
            if distance <= cfg.esp_distance then
                v.enemies[#v.enemies + 1] = {
                    -- At least 0.6 m tall, for anything lying down or on all fours.
                    top = Vector3f.new(root.x, math.max(head.y + 0.2, root.y + 0.6), root.z),
                    bottom = root,
                    name = t.name,
                    distance = distance,
                    health = t.damage:call("get_health"),
                    max_health = t.damage:call("get_maxHealth"),
                    visible = t.visible,
                    aimed = t == aim_target,
                }
            end
        end
    end
    esp_view = v
end

local WHITE, BLACK = 0xFFFFFFFF, 0xC0000000 -- colours are 0xAABBGGRR
local VISIBLE, HIDDEN, AIMED = 0xFF40FF40, 0xFF4060FF, 0xFF00FFFF

local function draw_enemy(e, screen)
    local top, bottom = draw.world_to_screen(e.top), draw.world_to_screen(e.bottom)
    if not top or not bottom then return end -- behind the camera
    local height = math.max(bottom.y - top.y, 4.0)
    local width = height * 0.5
    local left = (top.x + bottom.x - width) * 0.5
    local color = e.aimed and AIMED or e.visible and VISIBLE or HIDDEN
    if cfg.esp_box then draw.outline_rect(left, top.y, width, height, color) end
    if cfg.esp_line then draw.line(screen.x * 0.5, screen.y, bottom.x, bottom.y, color) end
    if cfg.esp_health and e.max_health > 0 then
        local share = math.max(0.0, math.min(1.0, e.health / e.max_health))
        draw.filled_rect(left - 7, top.y, 4, height, BLACK)
        draw.filled_rect(left - 7, top.y + height * (1.0 - share), 4, height * share, VISIBLE)
    end
    local label = {}
    if cfg.esp_name then label[1] = string.format("%s  %.0f m", tr(e.name), e.distance) end
    if cfg.esp_health then label[#label + 1] = string.format("%.0f / %.0f", e.health, e.max_health) end
    if #label > 0 then draw.text(lang.visual(table.concat(label, "  ")), left, bottom.y + 2, WHITE) end
end

local function draw_esp()
    local v = esp_view
    if not v then return end
    local screen = imgui.get_display_size()
    for _, e in ipairs(v.enemies) do draw_enemy(e, screen) end
    if cfg.aimbot and cfg.aim_circle and v.fov and v.fov > 0 then
        local radius = math.tan(math.rad(cfg.aim_fov)) / math.tan(math.rad(v.fov * 0.5)) * screen.y * 0.5
        draw.outline_circle(screen.x * 0.5, screen.y * 0.5, radius, 0x80FFFFFF, 64)
    end
end

-- Whether the game would show its own crosshair now.
function files.crosshair.is_showing()
    if not player or not files.crosshair.is_replaced() then return false end
    local controller = player.container:call("get_playerReticleController")
    local order = controller and controller:call("reticleHandleOrder")
    local driver = order and order:call("get_driver")
    local status = driver and driver:call("get_status")
    if not status or not status:call("get_isEnabled") or status:call("get_isRestrainDraw") then return false end
    local state, states = controller:get_field("ReticleState"), "app.PlayerReticleController.ReticleDisplayState"
    if state == static_value(states, "Hide") or state == static_value(states, "NoHold") then return false end
    return not controller:call("isRestrain") and not in_cutscene()
end

-- The gap follows aiming and firing like the game's crosshairs do.
function files.crosshair.update_custom()
    local c, now = files.crosshair, os.clock()
    c.showing = false -- also when the next line fails
    c.showing = c.is_showing()
    local wanted = c.steady == "setRoughHolding" and cfg.crosshair_spread or 0.0
    c.spread = (c.spread or 0.0) + (wanted - (c.spread or 0.0)) * math.min(1.0, (now - (c.spread_time or 0)) * 15.0)
    c.spread_time = now
    c.kick = cfg.crosshair_kick * math.max(0.0, 1.0 - (now - (c.fired or -1.0)) / 0.15)
end

function files.crosshair.draw_custom()
    local c, screen = files.crosshair, imgui.get_display_size()
    local x, y, scale = screen.x * 0.5, screen.y * 0.5, screen.y / 1080.0
    local r, g, b = 1.0, 1.0, 1.0
    if cfg.crosshair_rave then r, g, b = math.random(), math.random(), math.random()
    elseif cfg.crosshair_color then r, g, b = cfg.crosshair_r, cfg.crosshair_g, cfg.crosshair_b end
    local function byte(v) return math.floor(math.max(0.0, math.min(1.0, v)) * 255.0 + 0.5) end
    local color = 0xFF000000 | byte(b) << 16 | byte(g) << 8 | byte(r)
    local thick = math.max(1.0, cfg.crosshair_thickness * scale)
    local gap = (cfg.crosshair_gap + (c.spread or 0.0) + (c.kick or 0.0)) * scale
    local across, down = cfg.crosshair_length_x * scale, cfg.crosshair_length_y * scale
    local lines = {}
    if across > 0 then
        lines[1] = { x - gap - across, y - thick * 0.5, across, thick }
        lines[2] = { x + gap, y - thick * 0.5, across, thick }
    end
    if down > 0 then
        lines[#lines + 1] = { x - thick * 0.5, y + gap, thick, down }
        if not cfg.crosshair_no_top then lines[#lines + 1] = { x - thick * 0.5, y - gap - down, thick, down } end
    end
    local dot, circle = cfg.crosshair_dot * scale * 0.5, cfg.crosshair_circle * scale
    -- The outline is the same shape, larger and black, below everything else.
    local function shapes(edge, shade)
        if circle > 0 then
            -- There is no thickness for circles, so this is several, half a pixel apart.
            for i = 0, math.ceil((thick + 2 * edge) * 2) do
                local radius = circle + (c.spread or 0.0) * scale - thick * 0.5 - edge + i * 0.5
                if radius > 0 then draw.outline_circle(x, y, radius, shade, 64) end
            end
        end
        for _, l in ipairs(lines) do
            draw.filled_rect(l[1] - edge, l[2] - edge, l[3] + 2 * edge, l[4] + 2 * edge, shade)
        end
        if dot > 0 then draw.filled_circle(x, y, dot + edge, shade, 32) end
    end
    local outline = cfg.crosshair_outline * scale
    if outline > 0 then shapes(outline, 0xFF000000) end
    shapes(0.0, color)
end

-- An error that is not a Lua error was raised inside the engine, which may be left in a bad
-- state. Repeating it every frame can crash the game, so stop at the first one.
local targeting_stopped, failures = false, {}

-- Errors from REFramework do not say where they happened, so add the line of the script.
function files.with_line(err)
    err = tostring(err)
    if err:find("%.lua:%d+:") then return err end
    for level = 2, 20 do
        local info = debug.getinfo(level, "l")
        if not info then break end
        if info.currentline > 0 then return err .. " (line " .. info.currentline .. ")" end
    end
    return err
end

local function targeting(what, fn)
    if targeting_stopped then return end
    local ok, err = xpcall(fn, files.with_line)
    if ok then failures[what] = 0 return end
    failures[what] = (failures[what] or 0) + 1
    last_error = what .. ": " .. tostring(err)
    log.error("[re8_trainer] " .. last_error)
    if failures[what] >= 10 or tostring(err):find("(...)", 1, true) then
        targeting_stopped, targets, aim_target, esp_view, trigger = true, {}, nil, nil, nil
        files.silent.aim = nil
        log.error("[re8_trainer] ESP, aimbot and triggerbot stopped")
    end
end

-- The shot keeps its start and gets another direction. The game passes the ray by address, so it is
-- given the address of a changed copy.
hook("app.WeaponGunCore", "createBullet", function(args)
    local aim = files.silent.aim
    if not aim then return end
    targeting("silent aim", function()
        local gun = sdk.to_managed_object(args[2])
        if not gun or not gun:call("get_isPlayerEquip") or not is_alive(aim.target) then return end
        local head, body = target_points(aim.target)
        local to = aim.body and body or head
        local ray = sdk.to_valuetype(args[3], "via.Ray") -- from at 0, dir at 0x10
        local x, y, z = to.x - ray:read_float(0), to.y - ray:read_float(4), to.z - ray:read_float(8)
        local length = math.sqrt(x * x + y * y + z * z)
        if length < 0.01 then return end
        ray:write_float(0x10, x / length)
        ray:write_float(0x14, y / length)
        ray:write_float(0x18, z / length)
        thread.get_hook_storage().ray = ray -- the game reads it after this hook
        args[3] = sdk.to_ptr(ray:address())
    end)
end, function(ret) return ret end)

-- Taken after the animations, so the boxes sit on this frame's pose.
re.on_application_entry("BeginRendering", function() targeting("esp", update_esp) end)
re.on_frame(function() targeting("esp drawing", function() lang.with_font(draw_esp) end) end)

local function current_scene()
    return sdk.find_type_definition("via.SceneManager"):get_method("get_CurrentScene"):call(nil)
end

local function apply_speeds()
    if player and player.order then
        if cfg.move_speed ~= 1.0 then
            player.order:call("setMoveSpeedRate", cfg.move_speed)
            speed_applied = true
        elseif speed_applied then
            player.order:call("setMoveSpeedRate", 1.0)
            speed_applied = false
        end
    end
    if cfg.game_speed ~= 1.0 or game_speed_applied then
        local scene = current_scene()
        if scene then
            scene:call("set_TimeScale", cfg.game_speed)
            game_speed_applied = cfg.game_speed ~= 1.0
        end
    end
end

re.on_pre_application_entry("UpdateBehavior", function()
    guarded("player", resolve_player)
    guarded("play as", update_swap)
    guarded("speed", apply_speeds)
    guarded("open menu", update_open_menu)
    guarded("fire rate", update_fire_rate)
    guarded("mercenaries", update_mercenaries)
    abilities.guarded(abilities.sync)

    local now = os.clock()
    if now >= next_slow_tick then
        next_slow_tick = now + 0.25
        guarded("language", lang.update)
        guarded("enemies", refresh_enemies)
        targeting("targets", refresh_targets)
        if reframework:is_drawing_ui() then guarded("view", refresh_view) end
    end

    targeting("aimbot", update_aimbot)
    targeting("triggerbot", update_triggerbot)
    guarded("buttons", update_buttons)
    guarded("crosshair", files.crosshair.update)
    guarded("custom crosshair", files.crosshair.update_custom)
    guarded("rooms", files.update_rooms)
    guarded("weapons", files.update_kit)
    guarded("size", files.size.update)
    guarded("healing", files.med.release)
    if cfg.thrill_ready then guarded("thrill", files.fill_thrill, 1.0) end
    guarded("projectile", files.free_projectile)
    guarded("flashbang", files.load_flash)
    if not files.icons_done then guarded("item icons", files.register_icons) end
    targeting("visibility", update_visibility)

    if #jobs > 0 then
        local pending = jobs
        jobs = {}
        for _, job in ipairs(pending) do guarded("action", job) end
        next_slow_tick = 0
    end
end)

re.on_script_reset(function()
    pcall(unfreeze_all)
    if player and player == abilities.player then
        for _, elements in pairs(abilities.active) do pcall(abilities.end_all, elements) end
    end
    if open_menu then
        if open_menu.close then pcall(open_menu.close) end
        pcall(set_pause, false)
    end
    if player and player.size and player.size ~= files.size.full then pcall(files.size.set, files.size.full) end
    if player and player.thin then
        pcall(function()
            player.container:call("get_moveController"):get_field("CharacterController"):call("set_Radius", files.size.radius)
        end)
    end
    if files.crosshair.styled and player then
        pcall(function()
            local order = player.container:call("get_playerReticleController"):call("reticleHandleOrder")
            files.crosshair.style(order, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0)
        end)
    end
    if speed_applied and player then try_call(player.order, "setMoveSpeedRate", 1.0) end
    if game_speed_applied then
        pcall(function() current_scene():call("set_TimeScale", 1.0) end)
    end
end)

---------------------------------------------------------------- hotkeys
local ACTIONS = {
    { "god_mode",       "God mode" },
    { "infinite_mag",   "No reload" },
    { "infinite_items", "Unlimited items" },
    { "one_hit_kill",   "One-hit kills" },
    { "freeze_enemies", "Freeze enemies", function()
        freeze_enemies = not freeze_enemies
        last_message = tr("Freeze enemies") .. ": " .. tr(freeze_enemies and "ON" or "OFF")
    end },
    { "heal",           "Heal",          function() queue(heal) end },
    { "save_pos",       "Save position", function() queue(save_position) end },
    { "load_pos",       "Load position", function() queue(load_position) end },
    { "esp",            "ESP" },
    { "aimbot",         "Aimbot" },
    { "triggerbot",     "Triggerbot" },
}

local held, rebinding = {}, nil

local function key_name(vk)
    if vk >= 0x60 and vk <= 0x69 then return "Numpad " .. (vk - 0x60) end
    if vk == 0x6E then return "Numpad ." end
    if vk >= 0x70 and vk <= 0x87 then return "F" .. (vk - 0x6F) end
    if (vk >= 0x30 and vk <= 0x39) or (vk >= 0x41 and vk <= 0x5A) then return string.char(vk) end
    return string.format("Key 0x%02X", vk)
end

re.on_frame(function()
    if rebinding then
        local vk = reframework:get_first_key_down()
        -- Mouse buttons are VK 1-6; the click on "Rebind" must not count.
        if vk and vk > 6 then
            if vk ~= 0x1B then cfg.keys[rebinding] = vk save_cfg() end -- Esc cancels
            held[vk] = true
            rebinding = nil
        end
        return
    end
    -- Sample each key once so two actions sharing a key both fire.
    local down, pressed = {}, {}
    for _, vk in pairs(cfg.keys) do
        if down[vk] == nil then
            down[vk] = reframework:is_key_down(vk)
            pressed[vk] = down[vk] and not held[vk]
        end
    end
    held = down
    if not cfg.hotkeys_enabled then return end
    for _, a in ipairs(ACTIONS) do
        if pressed[cfg.keys[a[1]]] then
            if a[3] then
                a[3]()
            else
                cfg[a[1]] = not cfg[a[1]]
                last_message = tr(a[2]) .. ": " .. tr(cfg[a[1]] and "ON" or "OFF")
                save_cfg()
            end
        end
    end
end)

---------------------------------------------------------------- UI toolkit
-- The bindings do not name imgui's colour slots. Only numbers below 33 are used: those are
-- the same in every REFramework build so far. Draw lists and font sizes are missing from the
-- stable release (1.5.9.1), where plain widgets are used instead.
-- Widgets look up their texts themselves. Only texts with values in them need tr().
local ui = { page = "Player", inset = 0, heights = {}, slides = {}, wraps = {}, columns = {}, title = "" }

local function rgb(hex, alpha) -- 0xRRGGBB to imgui's 0xAABBGGRR
    return (alpha or 255) << 24 | (hex & 0xFF) << 16 | (hex & 0xFF00) | hex >> 16
end

local COLOR = {
    text = rgb(0xEAE2D8), dim = rgb(0x9C908A), gold = rgb(0xD0AC6C), red = rgb(0xA8222F),
    bright = rgb(0xD2394A), green = rgb(0x74B56E), window = rgb(0x0F0C0D, 248), side = rgb(0x151112),
    card = rgb(0x1C1718), line = rgb(0x352A2C), off = rgb(0x3A3032), hover = rgb(0xFFFFFF, 10),
}

local STYLE_COLORS = {
    [0] = COLOR.text, [1] = COLOR.dim, [2] = COLOR.window, [3] = 0, [4] = rgb(0x1C1718, 252),
    [5] = COLOR.line, [7] = rgb(0x2A2224), [8] = rgb(0x382B2E), [9] = rgb(0x472F34),
    [14] = 0, [15] = rgb(0x43363A), [16] = rgb(0x5C464B), [17] = COLOR.red,
    [18] = COLOR.bright, [19] = COLOR.red, [20] = COLOR.bright,
    [21] = rgb(0x2F2527), [22] = rgb(0x5A2029), [23] = COLOR.red,
    [24] = rgb(0x3D1C22), [25] = rgb(0x5A2029), [26] = COLOR.red,
    [30] = rgb(0x43363A), [31] = COLOR.red, [32] = COLOR.bright,
}
local STYLE_VARS = {
    { "Alpha", 1.0 }, { "WindowPadding", 0, 0 }, { "WindowRounding", 0 }, { "WindowBorderSize", 1 },
    { "WindowMinSize", 600, 420 }, { "ChildRounding", 0 }, { "ChildBorderSize", 0 },
    { "PopupRounding", 4 }, { "FramePadding", 9, 5 }, { "FrameRounding", 4 }, { "FrameBorderSize", 0 },
    { "ItemSpacing", 8, 7 }, { "ItemInnerSpacing", 6, 5 }, { "ScrollbarSize", 9 },
    { "ScrollbarRounding", 5 }, { "GrabRounding", 3 }, { "GrabMinSize", 12 },
}

-- Runs fn, then always finish: anything left open in imgui breaks every other window.
function ui.scope(finish, fn, ...)
    local ok, err = pcall(fn, ...)
    finish()
    if not ok then error(err, 0) end
end

function ui.px(n) return math.floor(n * ui.scale + 0.5) end

function ui.styled(fn)
    local colors, vars = 0, 0
    ui.scope(function()
        imgui.pop_style_var(vars)
        imgui.pop_style_color(colors)
    end, function()
        for slot, color in pairs(STYLE_COLORS) do
            ui.push_color(slot, color)
            colors = colors + 1
        end
        for _, v in ipairs(STYLE_VARS) do
            local id = imgui.ImGuiStyleVar and imgui.ImGuiStyleVar[v[1]]
            if id then
                local scale = v[1] == "Alpha" and 1.0 or ui.scale
                imgui.push_style_var(id, v[3] and Vector2f.new(v[2] * scale, v[3] * scale) or v[2] * scale)
                vars = vars + 1
            end
        end
        fn()
    end)
end

-- As a signed number, because the binding reads the colour as a 32-bit int.
function ui.push_color(slot, color)
    imgui.push_style_color(slot, color >= 0x80000000 and color - 0x100000000 or color)
end

function ui.canvas() return imgui.get_window_draw_list and imgui.get_window_draw_list() end

function ui.font(size, fn, ...)
    if not imgui.push_font_size then return fn(...) end
    imgui.push_font_size(ui.px(size))
    ui.scope(imgui.pop_font_size, fn, ...)
end

function ui.child(id, width, height, fn)
    imgui.begin_child_window(id, { width, height }, false, 0)
    ui.scope(imgui.end_child_window, fn)
end

-- Width left on the current line, inside the page's or card's margin.
function ui.avail()
    local bar = imgui.get_scroll_max_y() > 0 and ui.px(9) or 0
    return math.max(imgui.get_window_size().x - imgui.get_cursor_pos().x - ui.inset - bar, 40)
end

-- The parts of a word between which a line may break. Chinese and Japanese have no spaces: there it may break
-- after every character, but not before closing punctuation, nor after opening. Korean (EA to ED) has spaces.
function ui.parts(word)
    local parts, last = {}, nil
    if word:find("\u{200B}", 1, true) then -- Thai has no spaces: its texts mark where a line may end
        for part in (word .. "\u{200B}"):gmatch("(.-)\u{200B}") do
            if part ~= "" then parts[#parts + 1] = part end
        end
        return parts
    end
    if not word:find("[\xE3-\xE9\xEF]") then return { word } end
    for c in word:gmatch("[\0-\x7F\xC2-\xF4][\x80-\xBF]*") do
        local wide = c:byte() >= 0xE3 and c:byte() <= 0xE9 or c:byte() == 0xEF
        if last and ((wide or last.wide) and not ui.CLOSING[c] and not ui.OPENING[last.char]) then
            parts[#parts + 1] = c
        else
            parts[math.max(#parts, 1)] = (parts[#parts] or "") .. c
        end
        last = { char = c, wide = wide }
    end
    return parts
end

ui.CLOSING, ui.OPENING = {}, {}
for c in ("、 。 ， ！ ？ ： ； ） 」 』 》 】 ” ’ … — ％ · ー ・ っ ゃ ゅ ょ ッ ャ ュ ョ ァ ィ ゥ ェ ォ , . ! ? : ; ) %"):gmatch("[^ ]+") do ui.CLOSING[c] = true end
for c in ("（ 「 『 《 【 “ ‘ ("):gmatch("[^ ]+") do ui.OPENING[c] = true end

function ui.wrap(text, width)
    local key = string.format("%d|%d|%s", width, ui.size("A").y, text)
    local lines = ui.wraps[key]
    if lines then return lines end
    lines = {}
    local line
    for word in text:gmatch("[^ \t\r\n]+") do
        for i, part in ipairs(ui.parts(word)) do
            local longer = line and line .. (i == 1 and " " or "") .. part or part
            if line and ui.size(longer).x > width then
                lines[#lines + 1] = line
                line = part
            else
                line = longer
            end
        end
    end
    lines[#lines + 1] = line
    ui.wraps[key] = lines
    return lines
end

function ui.text(text, color) imgui.text_colored(lang.visual(text), color or COLOR.text) end

function ui.size(text) return imgui.calc_text_size(lang.visual(text)) end

function ui.paint(canvas, at, color, text) canvas:add_text(at, color, lang.visual(text)) end

-- How far to move a text to the right within width: Arabic starts there.
function ui.start(text, width) return lang.active == "ar" and math.max(0, width - ui.size(text).x) or 0 end

-- A line of text at the start of the line.
function ui.line(text, color)
    local shift = ui.start(text, ui.avail())
    if shift > 0 then
        local at = imgui.get_cursor_screen_pos()
        imgui.set_cursor_screen_pos({ at.x + shift, at.y })
    end
    ui.text(text, color)
end

function ui.note(text, color)
    for _, line in ipairs(ui.wrap(tr(text), ui.avail())) do ui.line(line, color or COLOR.dim) end
end

-- Runs fn(size) in the normal font size, or in the largest one in which text is not wider than width.
function ui.fit(text, width, fn, base)
    base = base or 16
    local needed = ui.size(text).x
    if needed <= width or width <= 0 then fn(base) return end
    local size = math.max(10, math.floor(base * width / needed))
    ui.font(size, fn, size)
end

-- Width for texts in front of widgets: the same for all in the card that ask for the same base, and wider than
-- it if one of them needs that. Later texts only count from the next frame on.
function ui.column(text, base)
    local key = table.concat({ lang.active, ui.title, base, ui.scale }, "|")
    ui.columns[key] = math.max(ui.columns[key] or base, ui.size(tr(text)).x + ui.px(12))
    return math.max(base, math.min(ui.columns[key], math.floor(ui.avail() * 0.5)))
end

-- Text in front of a framed widget, on the same line.
function ui.label(text, width, color)
    text = tr(text)
    local canvas, at = ui.canvas(), imgui.get_cursor_screen_pos()
    if canvas then
        ui.fit(text, width - ui.px(6), function(size)
            ui.paint(canvas, { at.x + ui.start(text, width - ui.px(10)), at.y + ui.px(5 + (16 - size) * 0.5) }, color or COLOR.text, text)
        end)
        imgui.set_cursor_screen_pos({ at.x + width, at.y })
    else
        ui.text(text, color)
        imgui.same_line()
    end
end

function ui.field(text, base, color) ui.label(text, ui.column(text, base), color) end

-- Text that takes the height of a framed widget and ends the line.
function ui.value(text, color)
    text = tr(text)
    if not ui.canvas() then ui.text(text, color) return end
    local at = imgui.get_cursor_screen_pos()
    ui.label(text, 0, color)
    local size = ui.size(text)
    imgui.item_size({ at.x, at.y }, { at.x + size.x, at.y + size.y + ui.px(10) })
end

function ui.card(title, fn)
    local canvas, at, width, pad = ui.canvas(), imgui.get_cursor_screen_pos(), ui.avail(), ui.px(14)
    local height = ui.heights[title] -- of the last frame: the background goes under the content
    if canvas and height then
        canvas:add_rect_filled({ at.x, at.y }, { at.x + width, at.y + height }, COLOR.card, ui.px(6), 0)
        canvas:add_rect({ at.x, at.y }, { at.x + width, at.y + height }, COLOR.line, ui.px(6), 0, 1.0)
    end
    local inset = ui.inset
    ui.inset, ui.title = inset + pad, title
    imgui.set_cursor_screen_pos({ at.x + pad, at.y + pad })
    imgui.begin_group()
    ui.scope(function()
        imgui.end_group()
        ui.inset = inset
        local bottom = imgui.get_cursor_screen_pos().y - ui.px(7) + pad
        ui.heights[title] = bottom - at.y
        imgui.set_cursor_screen_pos({ at.x, bottom + ui.px(5) })
        imgui.spacing()
    end, function()
        ui.line(tr(title), COLOR.gold)
        fn()
    end)
end

-- Returns changed, value, like imgui.checkbox. hotkey is a name in cfg.keys.
function ui.switch(label, value, tip, hotkey, width)
    local canvas = ui.canvas()
    tip = tip and tr(tip)
    if not canvas then
        local changed, v = imgui.checkbox(lang.label(label), value)
        if tip and imgui.is_item_hovered() then imgui.set_tooltip(lang.visual(tip)) end
        return changed, v
    end
    width = width or ui.avail()
    local at, track_w, track_h = imgui.get_cursor_screen_pos(), ui.px(34), ui.px(18)
    local right = at.x + width - track_w
    local cap = hotkey and cfg.hotkeys_enabled and cfg.keys[hotkey] and ui.key_cap(cfg.keys[hotkey])
    local cap_w, line_h, small_h = 0, ui.size("A").y, 0
    local lines = {}
    ui.font(14, function()
        small_h = ui.size("A").y
        if cap then cap_w = ui.size(cap).x + ui.px(12) end
        if tip then lines = ui.wrap(tip, width - track_w - cap_w - ui.px(24)) end
    end)
    local pad = ui.px(4)
    local height = math.max(line_h + #lines * (small_h + 1), track_h) + pad * 2
    local pressed = imgui.invisible_button(label, { width, height }, 8) -- 8: reachable by keyboard
    if imgui.is_item_hovered() then
        canvas:add_rect_filled({ at.x - ui.px(6), at.y }, { at.x + width + ui.px(6), at.y + height },
            COLOR.hover, ui.px(4), 0)
    end
    if pressed then value = not value end

    ui.fit(tr(label), width - track_w - cap_w - ui.px(cap and 20 or 8), function(size)
        ui.paint(canvas, { at.x + ui.start(tr(label), width - track_w - cap_w - ui.px(24)), at.y + pad + ui.px((16 - size) * 0.5) }, value and COLOR.text or rgb(0xC9BFB7), tr(label))
    end)
    local top = at.y + pad + math.max(0, (line_h - track_h) * 0.5)
    ui.font(14, function()
        for i, line in ipairs(lines) do
            ui.paint(canvas, { at.x + ui.start(line, width - track_w - cap_w - ui.px(24)), at.y + pad + line_h + 1 + (i - 1) * (small_h + 1) }, COLOR.dim, line)
        end
        if cap then
            local x = right - cap_w - ui.px(10)
            canvas:add_rect({ x, top }, { x + cap_w, top + track_h }, COLOR.off, ui.px(3), 0, 1.0)
            ui.paint(canvas, { x + ui.px(6), top + (track_h - small_h) * 0.5 }, COLOR.dim, cap)
        end
    end)

    local slide = ui.slides[label] or (value and 1.0 or 0.0)
    slide = slide + ((value and 1.0 or 0.0) - slide) * 0.3
    ui.slides[label] = slide
    canvas:add_rect_filled({ right, top }, { right + track_w, top + track_h },
        value and COLOR.red or COLOR.off, track_h * 0.5, 0)
    canvas:add_circle_filled({ right + track_h * 0.5 + (track_w - track_h) * slide, top + track_h * 0.5 },
        track_h * 0.5 - ui.px(3), value and COLOR.text or COLOR.dim, 24)
    return pressed, value
end

function ui.toggle(label, key, tip, width)
    local changed, v = ui.switch(label, cfg[key], tip, key, width)
    if changed then cfg[key] = v save_cfg() end
end

-- Toggles in two columns, or in one if a label is too long: { { label, key }, ... }
function ui.toggles(list)
    local gap = ui.px(28)
    local width = math.floor((ui.avail() - gap) * 0.5)
    local left = imgui.get_cursor_screen_pos().x
    for _, t in ipairs(list) do
        if ui.size(tr(t[1])).x > width - ui.px(42) then
            for _, row in ipairs(list) do ui.toggle(row[1], row[2]) end
            return
        end
    end
    for i, t in ipairs(list) do
        if i % 2 == 0 then
            imgui.same_line()
            imgui.set_cursor_screen_pos({ left + width + gap, imgui.get_cursor_screen_pos().y })
        end
        ui.toggle(t[1], t[2], nil, width)
    end
end

function ui.slider(label, key, lo, hi, format, neutral)
    ui.field(label, ui.px(140), neutral and cfg[key] ~= neutral and COLOR.gold or nil)
    local reset_w = math.max(ui.px(60), ui.size(tr("Reset")).x + ui.px(20))
    imgui.set_next_item_width(ui.avail() - (neutral and reset_w + ui.px(8) or 0))
    local changed, v = imgui.slider_float("##" .. key, cfg[key], lo, hi, lang.visual(tr(format)))
    if changed then cfg[key] = v save_cfg() end
    if neutral then
        imgui.same_line()
        if ui.button("Reset##" .. key) then cfg[key] = neutral save_cfg() end
    end
end

function ui.multiplier(label, key, lo, hi) ui.slider(label, key, lo, hi, "%.2fx", 1.0) end

-- As wide as the line, if without a width.
function ui.button(label, width)
    width = width or ui.avail()
    local height, pressed = ui.size("A").y + ui.px(10), false
    ui.fit(tr(label:match("^(.-)##") or label), width - ui.px(10), function()
        pressed = imgui.button(lang.label(label), { width, height })
    end)
    return pressed
end

-- Calls fn(i, width) for equally wide buttons that fill the line, or several lines if their texts need it.
function ui.grid(labels, fn)
    local avail, gap, widest = ui.avail(), ui.px(8), 0
    for _, l in ipairs(labels) do widest = math.max(widest, ui.size(tr(l:match("^(.-)##") or l)).x + ui.px(10)) end
    local per_line
    for lines = 1, #labels do
        per_line = math.ceil(#labels / lines)
        if (avail - gap * (per_line - 1)) / per_line >= widest then break end
    end
    for i = 1, #labels do
        local column = (i - 1) % per_line
        local here = math.min(per_line, #labels - (i - 1 - column))
        if column > 0 then imgui.same_line() end
        fn(i, math.floor((avail - gap * (here - 1)) / here))
    end
end

-- Buttons that queue their action: { { label, fn, tip }, ... }
function ui.buttons(list)
    local labels = {}
    for i, b in ipairs(list) do labels[i] = b[1] end
    ui.grid(labels, function(i, width)
        local b = list[i]
        if ui.button(b[1], width) then queue(b[2]) end
        if b[3] and imgui.is_item_hovered() then imgui.set_tooltip(lang.visual(tr(b[3]))) end
    end)
end

-- One of several, as buttons with the picked one in red: the bindings have no radio buttons.
function ui.choice(key, labels)
    ui.grid(labels, function(i, width)
        ui.push_color(21, cfg[key] == i and COLOR.red or rgb(0x2F2527))
        ui.scope(function() imgui.pop_style_color(1) end, function()
            if ui.button(labels[i] .. "##" .. key, width) then cfg[key] = i save_cfg() end
        end)
    end)
end

function ui.main_button(label, fn)
    ui.push_color(21, rgb(0x7A1C27))
    ui.scope(function() imgui.pop_style_color(1) end, ui.buttons, { { label, fn } })
end

function ui.amounts(label, value, id, amounts, fn)
    ui.field(label, ui.px(60), COLOR.dim)
    ui.label(value, ui.px(100))
    local list = {}
    for i, n in ipairs(amounts) do list[i] = { "+" .. n .. "##" .. id, function() fn(n) end } end
    ui.buttons(list)
end

function ui.combo(label, index, labels)
    ui.field(label, ui.px(90))
    imgui.set_next_item_width(ui.avail())
    local shown = {}
    for i, text in ipairs(labels) do shown[i] = lang.visual(tr(text)) end
    return imgui.combo("##" .. label, index, shown)
end

function ui.key_cap(vk) return (key_name(vk):gsub("Numpad", "Num")) end

function ui.dot(color, text, width)
    text = tr(text)
    local canvas, at, size = ui.canvas(), imgui.get_cursor_screen_pos(), ui.size("A").y
    if canvas then
        canvas:add_circle_filled({ at.x + ui.px(5), at.y + size * 0.5 }, ui.px(4), color, 16)
        imgui.set_cursor_screen_pos({ at.x + ui.px(16), at.y })
        ui.fit(text, width or 0, function() ui.text(text, COLOR.dim) end)
    else
        ui.text(text, color)
    end
end

function ui.bar(at, width, height, share, color)
    local canvas = ui.canvas()
    share = math.max(0.0, math.min(1.0, share))
    canvas:add_rect_filled({ at.x, at.y }, { at.x + width, at.y + height }, COLOR.off, height * 0.5, 0)
    if width * share >= height then
        canvas:add_rect_filled({ at.x, at.y }, { at.x + width * share, at.y + height }, color, height * 0.5, 0)
    end
end

---------------------------------------------------------------- UI pages
ui.spawn_index, ui.spawn_count = 1, 10
ui.weapon_index, ui.all_modes = 1, false

local function page_player()
    ui.card("Survival", function()
        ui.toggle("God mode", "god_mode", "No health loss or death from damage. Scripted deaths still kill.")
        ui.toggle("Ignore hits", "no_hit_reaction", "Attacks do not register at all. May break scripted grabs.")
        ui.main_button("Heal", heal)
    end)
    ui.card("Movement", function()
        ui.multiplier("Move speed", "move_speed", 0.5, 4.0)
        ui.multiplier("Game speed", "game_speed", 0.1, 3.0)
    end)
    ui.card("Play as", function()
        local changed, index = ui.combo("Character", cfg.character, CHARACTER_LABELS)
        if changed then choose_character(index) end
        if not (CHARACTERS[cfg.character] or {})[2] then return end
        ui.toggle("Whole story", "character_all",
            "Also the prologue, Chris's section and the ending. Scripted scenes there may get stuck.")
        if CHARACTERS[cfg.character][2] == "dimitrescu" then
            ui.toggle("Normal height", "normal_size",
                "Makes her as tall as everyone else. Scripted scenes always do. Works at once.")
        end
        if swap_files == false then
            ui.note("Character files not found. In REFramework, open LooseFileLoader, turn on Enable "
                .. "and restart the game.", COLOR.bright)
        else
            ui.note("Starts the next time you load a save. Experimental: back up your save first.")
        end
    end)
    if not view.boosts and not view.baggage then return end
    ui.card("Duke's upgrades", function()
        for i, boost in ipairs(view.boosts and BOOSTS or {}) do
            ui.label(boost[1], ui.avail() - ui.px(110), view.boosts[i] and COLOR.dim or nil)
            if view.boosts[i] then
                ui.value("Unlocked", COLOR.gold)
            else
                ui.buttons({ { "Unlock##" .. boost[1], function() buy_boost(boost) end } })
            end
        end
        local bags = view.baggage or 0
        ui.note(tr("Extra Baggage: %d of %d", bags, MAX_BAGGAGE))
        if bags < MAX_BAGGAGE then
            ui.buttons({ { "Add inventory space", function() buy_baggage() end } })
        end
    end)
end

local function page_combat()
    ui.card("Ammo", function()
        ui.toggle("No reload", "infinite_mag", "The magazine never empties.")
        ui.toggle("Unlimited items and reserve ammo", "infinite_items",
            "Ammo, meds, throwables and crafting materials are not used up. Key items still are.")
    end)
    ui.card("Handling", function()
        ui.toggle("No recoil", "no_recoil", "The view no longer kicks. The gun itself still animates.")
        ui.toggle("No spread", "no_spread", "Bullets go where you aim. Shotgun pellets all hit one spot.")
        ui.multiplier("Rate of fire", "fire_rate", 0.5, 10.0)
    end)
    ui.card("Crosshair", function()
        local changed, v = ui.combo("Crosshair", cfg.crosshair, files.crosshair.labels)
        if changed then cfg.crosshair = v save_cfg() end
        ui.choice("crosshair_look", files.crosshair.looks)
        if files.crosshair.is_custom() then
            ui.slider("Line width", "crosshair_length_x", 0.0, 100.0, "%.0f")
            ui.slider("Line height", "crosshair_length_y", 0.0, 100.0, "%.0f")
            ui.slider("Thickness", "crosshair_thickness", 1.0, 20.0, "%.1f")
            ui.slider("Gap", "crosshair_gap", 0.0, 100.0, "%.0f")
            ui.slider("Dot", "crosshair_dot", 0.0, 30.0, "%.1f")
            ui.slider("Circle", "crosshair_circle", 0.0, 150.0, "%.0f")
            ui.slider("Outline", "crosshair_outline", 0.0, 5.0, "%.1f")
            ui.slider("Wider unaimed", "crosshair_spread", 0.0, 100.0, "%.0f")
            ui.slider("Kick when firing", "crosshair_kick", 0.0, 50.0, "%.0f")
            ui.toggle("No top line", "crosshair_no_top")
            ui.note("Shown in the middle of the screen while this page is open. 0 leaves a part out. Weapons "
                .. "whose crosshair shows a charge keep it.")
        else
            ui.toggle("Fixed size", "crosshair_fixed", "The crosshair stays this wide, also when moving or firing.")
            if cfg.crosshair_fixed then ui.slider("Size", "crosshair_size", 0.0, 1.0, "%.2f") end
            ui.multiplier("Width", "crosshair_width", 0.25, 4.0)
            ui.multiplier("Height", "crosshair_height", 0.25, 4.0)
            ui.note("The game's own crosshairs. Some are made for one kind of weapon and may look wrong or "
                .. "stay empty on others. Pick Custom for thickness and more.")
        end
        ui.toggle("Custom color", "crosshair_color", "Replaces the crosshair color from the game's options.")
        if cfg.crosshair_color then
            ui.field("Color", ui.px(140))
            imgui.set_next_item_width(ui.avail())
            local picked, color = imgui.color_edit3("##crosshair_color", Vector3f.new(cfg.crosshair_r, cfg.crosshair_g, cfg.crosshair_b))
            if picked then
                cfg.crosshair_r, cfg.crosshair_g, cfg.crosshair_b = color.x, color.y, color.z
                save_cfg()
            end
        end
        ui.toggle("Rave mode", "crosshair_rave", "A random color every frame. Warning: this flashes very fast.")
    end)
    ui.card("Enemies", function()
        ui.toggle("One-hit kills", "one_hit_kill", "Bosses can get stuck when they skip a phase.")
        local changed, v = ui.switch("Freeze enemies", freeze_enemies, nil, "freeze_enemies")
        if changed then freeze_enemies = v end
        ui.multiplier("Damage dealt", "damage_mult", 0.1, 20.0)
    end)
end

function abilities.page()
    if abilities.stopped then
        ui.card("Stopped", function()
            ui.note("Abilities stopped after an error, see Status.", COLOR.bright)
            ui.note("Save, then restart the game before using them again.")
        end)
    end
    local own = false
    for _, card in ipairs(abilities.cards) do
        if not card.character or card.character == cfg.character then
            own = own or card.character ~= nil
            ui.card(card.title, function()
                if not card.character then
                    ui.note("The abilities from The Mercenaries, for the story. That mode ignores these switches.")
                elseif card.status == "app.PlayerStatusPl2001" then
                    ui.note("Default keys: Space for the left hook, middle mouse for the straight punch, "
                        .. "left Alt for Onslaught once its gauge is full. Load a save after picking him, or the gauge is missing.")
                    ui.toggle("Onslaught always ready", "onslaught_ready", "Keeps the gauge full.")
                end
                for _, a in ipairs(card.list) do ui.toggle(a[3], a[1], a[4]) end
            end)
        end
    end
    if not own then
        ui.card("Character abilities", function()
            ui.note("Mercenaries Chris, Heisenberg and Lady Dimitrescu have their own. They show up here "
                .. "after picking one under Player, Play as.")
        end)
    end
end

local function page_targeting()
    if targeting_stopped then
        ui.card("Stopped", function()
            ui.note("ESP, aimbot and triggerbot stopped after an error, see Status.", COLOR.bright)
            ui.note("Save, then restart the game before using them again.")
        end)
    end
    ui.card("ESP", function()
        ui.toggle("ESP", "esp", "Shows enemies through walls.")
        ui.dot(VISIBLE, "In the open")
        imgui.same_line()
        ui.dot(HIDDEN, "Behind something")
        imgui.same_line()
        ui.dot(AIMED, "Aimbot target")
        ui.toggles({ { "Boxes", "esp_box" }, { "Names", "esp_name" }, { "Health", "esp_health" },
            { "Lines", "esp_line" }, { "Show animals", "esp_animals" } })
        ui.slider("Distance", "esp_distance", 5.0, 200.0, "%.0f m")
        if cfg.esp or cfg.aimbot or cfg.triggerbot then
            ui.note(tr("Enemies: %d active, %d tracked", active_enemies, #targets))
        end
    end)
    ui.card("Aimbot", function()
        ui.toggle("Aimbot", "aimbot", "Turns the view to an enemy near the crosshair while you aim a gun.")
        ui.toggle("Silent aim", "aim_silent", "Your view stays free. Shots go to the enemy nearest to the crosshair, unless you aim at something else that can be shot, such as a barrel.")
        ui.toggle("Without aiming", "aim_always")
        ui.toggle("Only visible", "aim_visible")
        ui.toggle("Show area", "aim_circle")
        local changed, v = ui.combo("Aim at", cfg.aim_point, AIM_POINTS)
        if changed then cfg.aim_point = v save_cfg() end
        ui.slider("Area", "aim_fov", 1.0, 60.0, "%.0f degrees")
        if not cfg.aim_silent then ui.slider("Smoothness", "aim_smooth", 0.0, 10.0, "%.1f") end
    end)
    ui.card("Triggerbot", function()
        ui.toggle("Triggerbot", "triggerbot", "Fires when an enemy is under the crosshair. With silent aim: as soon as a visible enemy is in its area.")
        ui.toggle("Also without aiming", "trigger_always", "Also fires from the hip, with a gun in hand.")
    end)
    ui.card("Aimbot and triggerbot targets", function()
        ui.toggle("Target animals", "aim_animals", "Go for crows, pigs, chickens, goats and fish too.")
    end)
end

local function draw_gun(i, gun)
    for _, stat in ipairs(gun.stats) do
        local id = "##gun" .. i .. "_" .. stat.index
        local function step(n)
            queue(function()
                set_upgrades(gun.work, function(s) return s.index == stat.index and s.level + n or nil end)
            end)
        end
        ui.field(stat.name, ui.px(120))
        if imgui.button("-" .. id, { ui.px(28), 0 }) then step(-1) end
        imgui.same_line()
        local canvas, at = ui.canvas(), imgui.get_cursor_screen_pos()
        if canvas and stat.max > 0 then
            local width = math.max(ui.px(40), math.min(ui.px(150), ui.avail() - ui.px(95)))
            local each_w = width / stat.max
            for n = 1, stat.max do
                local x, y = at.x + (n - 1) * each_w, at.y + ui.px(9)
                canvas:add_rect_filled({ x, y }, { x + each_w - ui.px(3), y + ui.px(8) },
                    n <= stat.level and COLOR.gold or COLOR.off, ui.px(2), 0)
            end
            imgui.set_cursor_screen_pos({ at.x + width + ui.px(5), at.y })
        end
        if imgui.button("+" .. id, { ui.px(28), 0 }) then step(1) end
        imgui.same_line()
        ui.value(string.format("%d / %d", stat.level, stat.max), COLOR.dim)
    end
    if #gun.stats > 0 then
        ui.buttons({
            { "Max all##gun" .. i, function() set_upgrades(gun.work, function(s) return s.max end) end },
            { "Stock##gun" .. i, function() set_upgrades(gun.work, function() return 0 end) end },
        })
    elseif #gun.parts == 0 then
        ui.note("The game has no upgrades or attachments for this gun.")
    end
    for _, part in ipairs(gun.parts) do
        local change = part.attached and detach_part or attach_part
        ui.buttons({ { (part.attached and tr("Remove %s", part.name) or tr("Attach %s", part.name)) .. "##gun" .. i,
            function() change(gun.work, part) end } })
    end
end

-- The gear of the Mercenaries characters is on their page, the rest under Weapons.
function files.is_gear(gun)
    if gun.gear then return true end
    for _, item in ipairs(player and files.kits[player.swapped] or {}) do
        if item[1] == gun.id then return true end
    end
    return false
end

function files.draw_guns(gear)
    local shown = 0
    for i, gun in ipairs(view.guns) do
        if files.is_gear(gun) == gear then
            shown = shown + 1
            if imgui.tree_node(lang.visual(gun.name) .. "##gun" .. i) then ui.scope(imgui.tree_pop, draw_gun, i, gun) end
        end
    end
    return shown
end

local function page_weapons()
    ui.card("Add a weapon", function()
        if not view.weapons then ui.note("Weapon list not available yet.") return end
        local changed, v = ui.switch("Show weapons from other modes", ui.all_modes)
        if changed then ui.all_modes, ui.weapon_index = v, 1 end
        local weapons = ui.all_modes and view.weapons.all or view.weapons.story
        if not weapons.list[ui.weapon_index] then ui.weapon_index = 1 end
        changed, v = ui.combo("Weapon", ui.weapon_index, weapons.labels)
        if changed then ui.weapon_index = v end
        local weapon = weapons.list[ui.weapon_index]
        if weapon then ui.main_button("Add weapon", function() add_weapon(weapon) end) end
    end)
    ui.card("Upgrades and attachments", function()
        if files.draw_guns(false) == 0 then ui.note("No guns in the inventory.") end
        if player and files.kits[player.swapped] then ui.note("Your character's own gear is under Mercenaries.") end
    end)
end

local function page_items()
    ui.card("Add items", function()
        local changed, v = ui.combo("Item", ui.spawn_index, spawn_labels)
        if changed then ui.spawn_index = v end
        ui.field("Count", ui.px(90))
        imgui.set_next_item_width(ui.avail())
        changed, v = imgui.slider_int("##Count", ui.spawn_count, 1, 100)
        if changed then ui.spawn_count = v end
        local entry, count = SPAWNABLE[ui.spawn_index], ui.spawn_count
        ui.main_button("Add to inventory", function() add_item(tr(entry[1]), entry[2], count) end)
    end)
    ui.card("Crafting", function()
        ui.toggle("Craft without materials", "free_craft",
            "Craft any recipe you own. Materials show as 99 in the craft menu and are not used up.")
        ui.buttons({ { "Add all crafting recipes", add_all_recipes } })
    end)
    ui.card("Your items", function()
        if #view.items == 0 then ui.note("Nothing in the inventory.") end
        for i, item in ipairs(view.items) do
            ui.label(item.name, ui.avail() - ui.px(190), item.key and COLOR.dim or nil)
            if item.key then
                ui.value("Key item", COLOR.dim)
            else
                imgui.set_next_item_width(ui.px(96))
                local edited, n = imgui.drag_int("##item" .. i, item.stack, 1, 1, 999)
                if edited and n >= 1 then
                    item.stack = n
                    queue(function() item.work:call("set_stackSize", n) end)
                end
                imgui.same_line()
                ui.buttons({ { "Discard##item" .. i, function() discard_item(item.work, item.name) end } })
            end
        end
    end)
end

-- In ui, because a function can have only 200 locals.
function ui.page_teleport()
    ui.card("Your position", function()
        ui.buttons({ { "Save position", save_position }, { "Load position", load_position } })
        ui.note("Loading a position from another area can drop you out of the world.")
    end)
end

function ui.page_world()
    ui.card("Save the game", function()
        ui.main_button("Open typewriter (save)", open_typewriter)
        ui.note("Save only in calm moments, not in boss fights or scripted scenes.")
    end)
end

local function page_shop()
    ui.card("Open the shop", function()
        ui.main_button("Open the Duke's shop", open_shop)
        if open_menu and open_menu.close then ui.buttons({ { "Close the Duke's shop", close_shop } }) end
    end)
    ui.card("Money", function()
        ui.amounts("Lei", tostring(view.money or "-"), "lei", { 1000, 10000, 100000 }, function(n)
            if player and player.inventory then player.inventory:call("addMoney", n) end
        end)
        ui.amounts("CP", tostring(view.cp or "-"), "cp", { 1000, 10000, 100000 }, function(n)
            local cp = sdk.get_managed_singleton("app.CPManager")
            if cp then cp:call("addCP", n) end
        end)
    end)
    ui.card("Extra Content Shop", function()
        ui.note("Everything it sells for CP: figures, art, weapons and infinite ammo.")
        ui.main_button("Unlock all extra content", unlock_extras)
    end)
end

-- For a Mercenaries character in the story, his gear. Otherwise the options for the mode itself.
local function page_mercenaries()
    local kit = player and files.kits[player.swapped]
    local has_gear = false
    for _, gun in ipairs(view.guns) do has_gear = has_gear or files.is_gear(gun) end
    if kit or has_gear then
        ui.card("Gear upgrades", function()
            if files.draw_guns(true) == 0 then ui.note("The gear is not in the inventory yet.") end
        end)
    end
    if player and player.swapped == "dimitrescu" then
        ui.card("Thrill gauge", function()
            ui.note("Fills when her attacks hit, and empties when she is hit or stops attacking. Once it is full, "
                .. "hold left Ctrl and press left Alt for a daughter.")
            ui.buttons({ { "Fill Thrill gauge", function() files.fill_thrill(30.0) end } })
            ui.toggle("Thrill always full", "thrill_ready", "Keeps the gauge full.")
        end)
    end
    if kit then
        ui.card("Supplies", function()
            ui.note(player.swapped == "dimitrescu" and "Wine comes back by itself, one a minute, up to two."
                or "Flashbangs come back by themselves, one a minute, up to two.")
            ui.buttons({ { "Refill now", files.refill_all } })
        end)
        ui.note("The options for The Mercenaries itself show up here when you play that mode.")
        return
    end
    ui.card("Before you play", function()
        ui.note("Scores made with these may be sent to RE NET. Turn them off for real records.", COLOR.bright)
    end)
    ui.card("Time", function()
        ui.toggle("Time stands still", "merc_time", "The clock stops. Time orbs still add to it.")
        ui.field("Add seconds", ui.px(140))
        ui.buttons({ { "+60##merc_time", function() add_merc_time(60) end },
            { "+300##merc_time", function() add_merc_time(300) end } })
    end)
    ui.card("Score", function()
        ui.toggle("Combos never end", "merc_combo")
        ui.toggle("Goal appears at once", "merc_goal", "Without having to kill enough enemies first.")
        ui.multiplier("Score multiplier", "merc_score", 1.0, 100.0)
        ui.main_button("Max score", max_merc_score)
    end)
end

local function page_hotkeys()
    ui.card("Hotkeys", function()
        ui.toggle("Enable hotkeys", "hotkeys_enabled")
        for _, a in ipairs(ACTIONS) do
            local waiting = rebinding == a[1]
            local right = math.min(ui.px(230), math.floor(ui.avail() * 0.5))
            ui.label(a[2], ui.avail() - right)
            ui.label((key_name(cfg.keys[a[1]]):gsub("Numpad", tr("Numpad"))), math.floor(right * 0.48), COLOR.gold)
            if ui.button((waiting and "Press a key" or "Rebind") .. "##" .. a[1]) then
                rebinding = a[1]
            end
        end
        ui.note("Esc cancels a rebind.")
    end)
end

local function page_status()
    ui.card("Language", function()
        if not lang.supported() then ui.note("Other languages need a nightly build of REFramework.") return end
        local names, index = {}, 1
        for i, l in ipairs(lang.LIST) do
            names[i] = lang.FONTS[lang.active] and l[3] or l[2]
            if l[1] == cfg.language then index = i end
        end
        local changed, i = ui.combo("Language", index, names)
        if changed then cfg.language = lang.LIST[i][1] save_cfg() end
    end)
    if last_error then
        ui.card("Last error", function()
            ui.note(last_error, COLOR.bright)
            if imgui.button(lang.label("Clear error")) then last_error = nil end
        end)
    end
    local attached = 0
    for _, h in ipairs(hook_status) do if h[2] then attached = attached + 1 end end
    ui.card("Game hooks", function()
        ui.note(tr("%d of %d attached", attached, #hook_status))
        for _, h in ipairs(hook_status) do
            ui.dot(h[2] and COLOR.green or COLOR.bright, h[2] and h[1] or tr("MISSING") .. "  " .. h[1])
        end
    end)
end

-- Name, page, and the settings counted in the badge.
local PAGES = {
    { "Player", page_player, { "god_mode", "no_hit_reaction", "move_speed", "game_speed" } },
    { "Combat", page_combat,
        { "infinite_mag", "infinite_items", "no_recoil", "no_spread", "one_hit_kill", "damage_mult", "fire_rate",
            "crosshair", "crosshair_look", "crosshair_fixed", "crosshair_color",
            "crosshair_rave" } },
    { "Abilities", abilities.page, abilities.keys },
    { "Weapons", page_weapons, {} },
    { "ESP and aimbot", page_targeting, { "esp", "aimbot", "triggerbot" } },
    { "Teleport", ui.page_teleport, {} },
    { "Items", page_items, { "free_craft" } },
    { "World", ui.page_world, {} },
    { "Money and shop", page_shop, {} },
    { "Mercenaries", page_mercenaries, { "merc_time", "merc_combo", "merc_goal", "merc_score" } },
    { "Hotkeys", page_hotkeys, {} },
    { "Status", page_status, {} },
}

---------------------------------------------------------------- UI window
local function draw_nav(page, width)
    local name, active = page[1], 0
    for _, key in ipairs(page[3]) do
        if cfg[key] == true or (type(cfg[key]) == "number" and cfg[key] ~= 1.0) then active = active + 1 end
    end
    if name == "Combat" and freeze_enemies then active = active + 1 end
    local canvas, selected = ui.canvas(), ui.page == name
    if not canvas then
        ui.push_color(21, selected and COLOR.red or rgb(0x2F2527))
        ui.scope(function() imgui.pop_style_color(1) end, function()
            if imgui.button(lang.label(name .. "##nav"), { width, 0 }) then ui.page = name end
        end)
        return
    end
    local at, height = imgui.get_cursor_screen_pos(), ui.px(34)
    if imgui.invisible_button(name .. "##nav", { width, height }, 8) then ui.page, selected = name, true end
    local hovered = imgui.is_item_hovered()
    if selected then
        canvas:add_rect_filled_multi_color({ at.x, at.y }, { at.x + width, at.y + height },
            rgb(0xA8222F, 110), rgb(0xA8222F, 0), rgb(0xA8222F, 0), rgb(0xA8222F, 110))
        canvas:add_rect_filled({ at.x, at.y }, { at.x + ui.px(3), at.y + height }, COLOR.bright, 0, 0)
    elseif hovered then
        canvas:add_rect_filled({ at.x, at.y }, { at.x + width, at.y + height }, COLOR.hover, 0, 0)
    end
    local line_h = ui.size("A").y
    ui.fit(tr(name), width - ui.px(50), function(size)
        ui.paint(canvas, { at.x + ui.px(18) + ui.start(tr(name), width - ui.px(52)), at.y + (height - line_h) * 0.5 + ui.px((16 - size) * 0.5) },
            (selected or hovered) and COLOR.text or COLOR.dim, tr(name))
    end)
    local error_here = name == "Status" and last_error
    if active > 0 or error_here then
        local badge = error_here and "!" or tostring(active)
        local x, y = at.x + width - ui.px(20), at.y + height * 0.5
        ui.font(14, function()
            local size = ui.size(badge)
            canvas:add_circle_filled({ x, y }, ui.px(9), COLOR.red, 20)
            ui.paint(canvas, { x - size.x * 0.5, y - size.y * 0.5 }, COLOR.text, badge)
        end)
    end
end

local function draw_header(origin, width, height)
    local canvas = ui.canvas()
    local health = player and view.health
    local status = health and tr("Health: %.0f / %.0f", health, view.max_health)
        or tr("Load a save to use the trainer.")
    if canvas then
        canvas:add_rect_filled_multi_color({ origin.x, origin.y }, { origin.x + width, origin.y + height },
            rgb(0x4A121A), rgb(0x171112), rgb(0x171112), rgb(0x2A0D12))
        canvas:add_rect_filled({ origin.x, origin.y + height - 1 }, { origin.x + width, origin.y + height },
            COLOR.red, 0, 0)
        ui.font(25, function()
            ui.paint(canvas, { origin.x + ui.px(18), origin.y + ui.px(9) }, COLOR.text, "RE8 TRAINER")
        end)
        ui.font(14, function()
            ui.paint(canvas, { origin.x + ui.px(19), origin.y + ui.px(39) }, COLOR.gold, "Resident Evil Village")
            local bar_w = ui.px(200)
            local x = origin.x + width - bar_w - ui.px(56)
            ui.fit(status, width - ui.px(240), function()
                local text_w = ui.size(status).x
                ui.paint(canvas, { x + bar_w - text_w, origin.y + ui.px(16) }, health and COLOR.text or COLOR.dim, status)
            end, 14)
            if health then
                local share = view.max_health > 0 and health / view.max_health or 0
                ui.bar({ x = x, y = origin.y + ui.px(38) }, bar_w, ui.px(7), share,
                    share > 0.35 and COLOR.green or COLOR.bright)
            end
        end)
    else
        imgui.set_cursor_screen_pos({ origin.x + ui.px(18), origin.y + ui.px(9) })
        ui.text("RE8 TRAINER   " .. status, COLOR.gold)
    end
    imgui.set_cursor_screen_pos({ origin.x + width - ui.px(40), origin.y + ui.px(16) })
    if imgui.button("X##close", { ui.px(28), ui.px(28) }) then cfg.show_window = false save_cfg() end
    if imgui.is_item_hovered() then
        imgui.set_tooltip(lang.visual(tr("Close. To reopen: Script Generated UI, RE8 Trainer.")))
    end
end

local function draw_window()
    local origin, size = imgui.get_window_pos(), imgui.get_window_size()
    local header, footer, side = ui.px(62), ui.px(30), ui.px(170)
    for _, page in ipairs(PAGES) do side = math.max(side, ui.size(tr(page[1])).x + ui.px(52)) end
    side = math.min(side, ui.px(230))
    local body = math.max(size.y - header - footer, 50)
    local canvas = ui.canvas()
    draw_header(origin, size.x, header)
    if canvas then
        canvas:add_rect_filled({ origin.x, origin.y + header }, { origin.x + side, origin.y + size.y }, COLOR.side, 0, 0)
    end

    imgui.set_cursor_screen_pos({ origin.x, origin.y + header + ui.px(10) })
    ui.child("##nav", side, body - ui.px(10), function()
        for _, page in ipairs(PAGES) do draw_nav(page, side) end
    end)

    imgui.set_cursor_screen_pos({ origin.x + side, origin.y + header })
    ui.child("##page_" .. ui.page, size.x - side - 1, body, function() -- one per page keeps its scroll position
        local margin = ui.px(16)
        ui.inset = margin
        local at = imgui.get_cursor_screen_pos()
        imgui.set_cursor_screen_pos({ at.x + margin, at.y + margin })
        imgui.begin_group()
        ui.scope(imgui.end_group, function()
            for _, page in ipairs(PAGES) do
                if page[1] == ui.page then guarded("ui " .. page[1], page[2]) end
            end
            imgui.spacing()
        end)
    end)

    imgui.set_cursor_screen_pos({ origin.x + side + ui.px(16), origin.y + size.y - footer + ui.px(6) })
    local room = size.x - side - ui.px(56)
    if last_message or not last_error then
        ui.dot(last_message and COLOR.gold or COLOR.off, last_message or "Ready", last_error and room * 0.5 or room)
        if last_error then
            room = room - math.min(room * 0.5, ui.size(tr(last_message or "Ready")).x) - ui.px(24)
            imgui.same_line()
        end
    end
    if last_error then ui.dot(COLOR.bright, "An error occurred, see Status.", room) end
end

-- Its own window, shown together with REFramework's.
re.on_frame(function()
    if not cfg.show_window or not reframework:is_drawing_ui() then return end
    guarded("window", lang.with_font, function()
        ui.scale = ui.size("A").y / 16.0
        ui.styled(function()
            local screen = imgui.get_display_size()
            local width, height = math.min(ui.px(780), screen.x), math.min(ui.px(700), screen.y)
            imgui.set_next_window_size({ width, height }, 4) -- 4: only the first time
            imgui.set_next_window_pos({ math.max(screen.x - width - 60, 0), math.max((screen.y - height) * 0.5, 0) }, 4)
            -- No title bar, scrollbar, wheel scrolling or collapsing.
            imgui.begin_window("RE8 Trainer", nil, 1 | 8 | 16 | 32)
            ui.scope(imgui.end_window, draw_window)
        end)
    end)
end)

re.on_frame(function()
    local editing = cfg.show_window and reframework:is_drawing_ui() and ui.page == "Combat"
    if files.crosshair.is_custom() and (files.crosshair.showing or editing) then
        guarded("crosshair drawing", files.crosshair.draw_custom)
    end
end)

re.on_draw_ui(function()
    if not imgui.tree_node("RE8 Trainer") then return end
    guarded("menu", lang.with_font, function()
        local changed, v = imgui.checkbox(lang.label("Show the trainer window"), cfg.show_window)
        if changed then cfg.show_window = v save_cfg() end
    end)
    imgui.tree_pop()
end)
