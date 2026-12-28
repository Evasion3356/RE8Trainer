-- RE8 Trainer for REFramework.
-- Menu: press Insert. Its window opens together with REFramework's.
--
-- Threading: UI and hotkeys run on the render thread, so they only change cfg or
-- queue work. Everything that calls into the game runs from UpdateBehavior.

if reframework:get_game_name() ~= "re8" then return end

local CFG_PATH = "re8_trainer.json"

local cfg = {
    god_mode = false,
    no_hit_reaction = false,
    infinite_mag = false,
    infinite_items = false,
    free_craft = false,
    no_recoil = false,
    no_spread = false,
    one_hit_kill = false,
    damage_mult = 1.0,
    fire_rate = 1.0,
    merc_time = false,
    merc_combo = false,
    merc_goal = false,
    merc_score = 1.0,
    move_speed = 1.0,
    game_speed = 1.0,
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
    triggerbot = false,
    trigger_always = false, -- false: only while aiming a gun
    hotkeys_enabled = true,
    show_window = true,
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
local open_menu = nil           -- { name, is_open } while a game menu we opened is up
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

---------------------------------------------------------------- player
-- Every playable character has its own updater class, all derived from
-- PlayerUpdaterBase, so match on the base type.
local function resolve_player()
    local props = sdk.get_managed_singleton("app.PropsManager")
    local go = props and props:call("get_Player")
    if not go then player = nil return end
    if player and player.go == go then return end
    player = nil

    local components = go:call("get_Components")
    if not components then return end
    for _, c in ipairs(components:get_elements()) do
        if c:get_type_definition():is_a("app.PlayerUpdaterBase") then
            local container = c:call("get_playerContainer")
            local damage = container and container:call("get_damageController")
            if not damage then return end -- still being set up, retry next frame
            player = {
                go = go,
                container = container,
                damage = damage,
                damage_addr = damage:get_address(),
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

local function is_player_controller()
    return player ~= nil and thread.get_hook_storage().this == player.damage_addr
end

-- NOTE: a post hook that returns nil makes the game see 0, so always return.
local FALSE, TRUE = sdk.to_ptr(0), sdk.to_ptr(1)

hook("app.DamageController", "canSubHealth", store_this, function(ret)
    if cfg.god_mode and is_player_controller() then return FALSE end
    return ret
end)

hook("app.DamageController", "canDie", store_this, function(ret)
    if cfg.god_mode and is_player_controller() then return FALSE end
    return ret
end)

hook("app.DamageController", "canDamage", store_this, function(ret)
    if cfg.no_hit_reaction and is_player_controller() then return FALSE end
    return ret
end)

hook("app.DamageController", "calcDamage", store_this, function(ret)
    if not cfg.one_hit_kill and cfg.damage_mult == 1.0 then return ret end
    if not enemy_damage[thread.get_hook_storage().this] then return ret end
    local damage = sdk.to_float(ret)
    if damage <= 0 then return ret end
    return sdk.float_to_ptr(cfg.one_hit_kill and 1000000.0 or damage * cfg.damage_mult)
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

---------------------------------------------------------------- The Mercenaries
local MAX_SCORE = 9999999
local merc_remain = nil -- time left at the last check

local function merc_manager(getter)
    local manager = sdk.find_type_definition("app.MercenariesUtility"):get_method(getter):call(nil)
    return manager and manager:call("get_Valid") and manager or nil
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
    last_message = "Score set to " .. MAX_SCORE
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

-- The crosshair does not follow the real spread: it plays an animation per state. Swap
-- the kick when firing and the wide "rough" state for the steady one.
for _, name in ipairs({ "setFiring", "setRoughHolding" }) do
    hook("app.GUIReticleOrder", name, function(args)
        if not cfg.no_spread then return end
        sdk.to_managed_object(args[2]):call("setHolding", sdk.to_int64(args[3]) & 0xFFFFFFFF)
        return sdk.PreHookResult.SKIP_ORIGINAL
    end, function(ret) return ret end)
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
    if not weapon or not weapon:call("get_IsGunSpec") then return nil end
    local performance = weapon:call("get_performance")
    local costs = performance and performance:call("get_customCostUnits")
    local levels = work:call("get_customParameterWork")
    if not costs or not levels then return nil end

    local stats = {}
    for i = 0, math.min(costs:call("get_Count"), levels:call("get_Count"), #UPGRADE_NAMES) - 1 do
        local units = costs:call("get_Item", i):call("get_units")
        local max = units and units:call("get_Count") or 0
        if max > 0 then
            stats[#stats + 1] = {
                index = i,
                name = UPGRADE_NAMES[i + 1],
                level = levels:call("get_Item", i):call("get_customizedLevel"),
                max = max,
            }
        end
    end
    local parts = read_parts(work)
    -- IsGunSpec is also true for crafting materials, so check what the item really is.
    if #stats == 0 and #parts == 0 and not item:get_type_definition():is_a("app.WeaponGunCore") then return nil end
    return {
        name = display_name(work:call("get_itemID"), spec:call("get_basic")),
        work = work, stats = stats, parts = parts,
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
    item:call("makeCustomParameter") -- what the shop calls: recalculates and applies
    clamp_magazine(work)
    last_message = "Upgrades changed: " .. gun.name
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
        labels[i] = w.mode and (w.name .. " (" .. w.mode .. ")") or w.name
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
            -- Stackable ones are throwables, which "Add item" covers.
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
        last_message = "You already have " .. weapon.name
        return
    end
    local prefab = sdk.get_managed_singleton("app.ItemSpecification"):call("findPrefab", weapon.id)
    if not prefab then
        last_message = weapon.name .. " is not available here"
        return
    end
    -- Prefabs load in the background, so ask for it and try again next frame.
    if not prefab:call("get_Ready") then
        deadline = deadline or os.clock() + 5
        if os.clock() > deadline then
            last_message = weapon.name .. " did not load in time"
            return
        end
        prefab:call("set_Standby", true)
        last_message = "Loading " .. weapon.name .. "..."
        queue(function() add_weapon(weapon, deadline) end)
        return
    end
    sdk.get_managed_singleton("app.InventoryManager")
        :call("createAndAddItem", weapon.id, 1, weapon.ammo_id, weapon.ammo_count)
    last_message = player.inventory:call("hasItem", weapon.id, true, false) and ("Added " .. weapon.name)
        or ("Could not add " .. weapon.name .. " (inventory full?)")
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
            last_message = "Could not add " .. part.name .. " (inventory full?)"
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
    last_message = "Attached " .. part.name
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
        last_message = part.name .. " cannot be removed"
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
    last_message = "Removed " .. part.name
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

-- open() returns a function that tells whether the menu is still up.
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
    local ok, is_open = pcall(open)
    if not ok then
        set_pause(false)
        error(is_open, 0)
    end
    open_menu = { name = name, is_open = is_open }
    last_message = "Opened the " .. name .. " menu. Close this window to use it."
end

local function update_open_menu()
    if not open_menu then return end
    local ok, still_open = pcall(open_menu.is_open)
    if ok and still_open then return end
    open_menu = nil
    set_pause(false)
    if not ok then error(still_open, 0) end
end

-- app.OpenShopMenuAction
local function open_shop()
    open_game_menu("shop", function()
        local assortment = sdk.get_managed_singleton("app.ShopAssortmentManager")
        if assortment:call("get_shopAssortment") == 0 then assortment:call("activateShop", DEFAULT_SHOP) end
        local handle = sdk.get_managed_singleton("app.GUIManager"):call("createGUI", SHOP_GUI, false):add_ref()
        local result = sdk.create_instance("app.GUIShop.OperationResult"):add_ref()
        handle:call("get_driver"):call("get_order")
            :call("openShop", static_value("app.GUIShopMode", "Menu"), 0, true, result)
        return function()
            return result:call("get_operation") ~= OPERATION_FINISHED and handle:call("isValid")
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
        last_message = "Put " .. name .. " away first"
        return
    end
    player.inventory:call("removeItem", work, true)
    last_message = "Discarded " .. name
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
    last_message = player.status:call("isApplyCustomize", boost[2]) and (boost[1] .. " unlocked")
        or (boost[1] .. " is not available for this character")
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
        last_message = string.format("You already own all %d extra content items", total)
    else
        last_message = string.format("Extra content: %d unlocked, %d already owned", added, owned)
            .. (failed > 0 and string.format(", %d FAILED", failed) or "")
    end
end

local function add_item(name, id, count, deadline)
    if not player or not player.inventory then return end
    local specs = sdk.get_managed_singleton("app.ItemSpecification")
    local prefab, spec = specs:call("findPrefab", id), specs:call("findItemSpec", id)
    local basic = spec and spec:call("get_basic")
    if not prefab or not basic then
        last_message = name .. " is not available here"
        return
    end
    if not prefab:call("get_Ready") then
        deadline = deadline or os.clock() + 5
        if os.clock() > deadline then
            last_message = name .. " did not load in time"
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
    last_message = added >= count and ("Added " .. added .. "x " .. name)
        or ("Added " .. added .. " of " .. count .. "x " .. name .. " (the game accepted no more)")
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
        or ("Added " .. added .. " recipes")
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

local function refresh_view()
    local v = { items = {}, guns = {} }
    if player then
        if not player.weapons then player.weapons = guarded("weapon list", build_weapons) end
        v.weapons = player.weapons
        v.health = player.damage:call("get_health")
        v.max_health = player.damage:call("get_maxHealth")
        if player.order and player.status then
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
local AIM_POINTS = { "Head", "Body", "Closest to crosshair" }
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
        active_enemies = active_enemies + 1
        local go = e:call("get_GameObject")
        local container = try_call(e, "get_references")
        local damage = try_call(container, "get_damageController")
        if not go or not damage or damage:call("get_isDead") then return end
        local key = e:get_address()
        local t = old[key]
        if not t or t.go ~= go then
            local object_name = go:call("get_Name")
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
        local collidable = cast_result:call("getContactCollidable", i)
        local hit = collidable and collidable:call("get_GameObject")
        local transform = hit and hit:call("get_Transform")
        local root = transform and transform:call("get_Root")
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
    local point = cfg.aim_point == 2 and body or head
    local yaw, pitch, off = angles_to(from, forward, point)
    if cfg.aim_point == 3 then
        local yaw2, pitch2, off2 = angles_to(from, forward, body)
        if off2 and (not off or off2 < off) then point, yaw, pitch, off = body, yaw2, pitch2, off2 end
    end
    if not off or off > max_angle then return nil end
    if cfg.aim_visible and not update_visible(t, from, point) then return nil end
    return { yaw = yaw, pitch = pitch, off = off }
end

-- lateUpdate adds these two fields, in degrees, to the player's own camera input and
-- then clears them, so the game's limits and state stay correct. They are assigned, not
-- added to, because nothing clears them while the game is paused. Negative is up: recoil
-- goes through addVerticalRotation, which subtracts.
local function update_aimbot()
    local now = os.clock()
    local dt = math.min(now - last_aim, 0.1)
    last_aim = now
    local view_camera = cfg.aimbot and player and player.container:call("get_playerCamera")
    if not view_camera or (not cfg.aim_always and not view_camera:call("get_isGunAim"))
        or try_call(player.status, "get_isEventActionActive") then
        aim_target = nil
        return
    end
    local from, forward = camera_pose()
    if not from then return end

    -- Stay on the current enemy until it dies, hides or leaves the area.
    local aim = aim_target and aim_at(aim_target, from, forward, cfg.aim_fov * 1.25)
    if not aim then
        aim_target = nil
        for _, t in ipairs(targets) do
            local found = aim_at(t, from, forward, cfg.aim_fov)
            if found and (not aim or found.off < aim.off) then aim, aim_target = found, t end
        end
    end
    if not aim then return end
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
    if not enemy_under_crosshair() then return end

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

-- PlayerComponent.isInputAttack and isInputAttackDown check everything that forbids firing
-- before they ask this, so the game's own rules, fire rate and ammo use still apply.
hook("app.Input.InputUpdater", "isRequested", function(args)
    thread.get_hook_storage().fire = trigger ~= nil and trigger.pressed
        and fire_ids[sdk.to_int64(args[3]) & 0xFFFFFFFF] == true
end, function(ret)
    if thread.get_hook_storage().fire then return TRUE end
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

-- Scripted events, or the game moving the camera itself. In a vehicle it always does, so
-- only the event counts there, and in third person, where the camera types are different.
local function in_cutscene()
    if try_call(player.status, "get_isEventActionActive") then return true end
    local view_camera = player.container:call("get_playerCamera")
    local solver = view_camera and view_camera:get_field("BaseTransSolver")
    if not solver or view_camera:get_field("RideVehicleObject") then return false end
    local kind = solver:get_field("<currentType>k__BackingField")
    local value = kind and kind:get_field("Value") -- nil in third person
    return value ~= nil and value ~= 0 -- 0: MaximumOperatable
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
    if cfg.esp_name then label[1] = string.format("%s  %.0f m", e.name, e.distance) end
    if cfg.esp_health then label[#label + 1] = string.format("%.0f / %.0f", e.health, e.max_health) end
    if #label > 0 then draw.text(table.concat(label, "  "), left, bottom.y + 2, WHITE) end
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

-- An error that is not a Lua error was raised inside the engine, which may be left in a bad
-- state. Repeating it every frame can crash the game, so stop at the first one.
local targeting_stopped, failures = false, {}
local function targeting(what, fn)
    if targeting_stopped then return end
    local ok, err = pcall(fn)
    if ok then failures[what] = 0 return end
    failures[what] = (failures[what] or 0) + 1
    last_error = what .. ": " .. tostring(err)
    log.error("[re8_trainer] " .. last_error)
    if failures[what] >= 10 or tostring(err):find("(...)", 1, true) then
        targeting_stopped, targets, aim_target, esp_view, trigger = true, {}, nil, nil, nil
        log.error("[re8_trainer] ESP, aimbot and triggerbot stopped")
    end
end

-- Taken after the animations, so the boxes sit on this frame's pose.
re.on_application_entry("BeginRendering", function() targeting("esp", update_esp) end)
re.on_frame(function() targeting("esp drawing", draw_esp) end)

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
    guarded("speed", apply_speeds)
    guarded("open menu", update_open_menu)
    guarded("fire rate", update_fire_rate)
    guarded("mercenaries", update_mercenaries)

    local now = os.clock()
    if now >= next_slow_tick then
        next_slow_tick = now + 0.25
        guarded("enemies", refresh_enemies)
        targeting("targets", refresh_targets)
        if reframework:is_drawing_ui() then guarded("view", refresh_view) end
    end

    targeting("aimbot", update_aimbot)
    targeting("triggerbot", update_triggerbot)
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
    if open_menu then pcall(set_pause, false) end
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
        last_message = "Freeze enemies: " .. (freeze_enemies and "ON" or "OFF")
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
                last_message = a[2] .. ": " .. (cfg[a[1]] and "ON" or "OFF")
                save_cfg()
            end
        end
    end
end)

---------------------------------------------------------------- UI toolkit
-- The bindings do not name imgui's colour slots. Only numbers below 33 are used: those are
-- the same in every REFramework build so far. Draw lists and font sizes are missing from the
-- stable release (1.5.9.1), where plain widgets are used instead.
local ui = { page = "Player", inset = 0, heights = {}, slides = {}, wraps = {} }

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

function ui.wrap(text, width)
    local key = string.format("%d|%d|%s", width, imgui.calc_text_size("A").y, text)
    local lines = ui.wraps[key]
    if lines then return lines end
    lines = {}
    local line
    for word in text:gmatch("%S+") do
        local longer = line and line .. " " .. word or word
        if line and imgui.calc_text_size(longer).x > width then
            lines[#lines + 1] = line
            line = word
        else
            line = longer
        end
    end
    lines[#lines + 1] = line
    ui.wraps[key] = lines
    return lines
end

function ui.text(text, color) imgui.text_colored(text, color or COLOR.text) end

function ui.note(text, color)
    for _, line in ipairs(ui.wrap(text, ui.avail())) do ui.text(line, color or COLOR.dim) end
end

-- Text in front of a framed widget, on the same line.
function ui.label(text, width, color)
    local canvas, at = ui.canvas(), imgui.get_cursor_screen_pos()
    if canvas then
        canvas:add_text({ at.x, at.y + ui.px(5) }, color or COLOR.text, text)
        imgui.set_cursor_screen_pos({ at.x + width, at.y })
    else
        ui.text(text, color)
        imgui.same_line()
    end
end

-- Text that takes the height of a framed widget and ends the line.
function ui.value(text, color)
    if not ui.canvas() then ui.text(text, color) return end
    local at = imgui.get_cursor_screen_pos()
    ui.label(text, 0, color)
    local size = imgui.calc_text_size(text)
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
    ui.inset = inset + pad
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
        ui.text(title, COLOR.gold)
        fn()
    end)
end

-- Returns changed, value, like imgui.checkbox. hotkey is a name in cfg.keys.
function ui.switch(label, value, tip, hotkey, width)
    local canvas = ui.canvas()
    if not canvas then
        local changed, v = imgui.checkbox(label, value)
        if tip and imgui.is_item_hovered() then imgui.set_tooltip(tip) end
        return changed, v
    end
    width = width or ui.avail()
    local at, track_w, track_h = imgui.get_cursor_screen_pos(), ui.px(34), ui.px(18)
    local right = at.x + width - track_w
    local cap = hotkey and cfg.hotkeys_enabled and cfg.keys[hotkey] and ui.key_cap(cfg.keys[hotkey])
    local cap_w, line_h, small_h = 0, imgui.calc_text_size("A").y, 0
    local lines = {}
    ui.font(14, function()
        small_h = imgui.calc_text_size("A").y
        if cap then cap_w = imgui.calc_text_size(cap).x + ui.px(12) end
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

    canvas:add_text({ at.x, at.y + pad }, value and COLOR.text or rgb(0xC9BFB7), label)
    local top = at.y + pad + math.max(0, (line_h - track_h) * 0.5)
    ui.font(14, function()
        for i, line in ipairs(lines) do
            canvas:add_text({ at.x, at.y + pad + line_h + 1 + (i - 1) * (small_h + 1) }, COLOR.dim, line)
        end
        if cap then
            local x = right - cap_w - ui.px(10)
            canvas:add_rect({ x, top }, { x + cap_w, top + track_h }, COLOR.off, ui.px(3), 0, 1.0)
            canvas:add_text({ x + ui.px(6), top + (track_h - small_h) * 0.5 }, COLOR.dim, cap)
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

-- Toggles in two columns: { { label, key }, ... }
function ui.toggles(list)
    local gap = ui.px(28)
    local width = math.floor((ui.avail() - gap) * 0.5)
    local left = imgui.get_cursor_screen_pos().x
    for i, t in ipairs(list) do
        if i % 2 == 0 then
            imgui.same_line()
            imgui.set_cursor_screen_pos({ left + width + gap, imgui.get_cursor_screen_pos().y })
        end
        ui.toggle(t[1], t[2], nil, width)
    end
end

function ui.slider(label, key, lo, hi, format, neutral)
    ui.label(label, ui.px(140), neutral and cfg[key] ~= neutral and COLOR.gold or nil)
    imgui.set_next_item_width(ui.avail() - (neutral and ui.px(68) or 0))
    local changed, v = imgui.slider_float("##" .. key, cfg[key], lo, hi, format)
    if changed then cfg[key] = v save_cfg() end
    if neutral then
        imgui.same_line()
        if imgui.button("Reset##" .. key, { ui.avail(), 0 }) then cfg[key] = neutral save_cfg() end
    end
end

function ui.multiplier(label, key, lo, hi) ui.slider(label, key, lo, hi, "%.2fx", 1.0) end

-- Equally wide buttons that fill the line and queue their action: { { label, fn }, ... }
function ui.buttons(list)
    local width = math.floor((ui.avail() - ui.px(8) * (#list - 1)) / #list)
    for i, b in ipairs(list) do
        if i > 1 then imgui.same_line() end
        if imgui.button(b[1], { width, 0 }) then queue(b[2]) end
        if b[3] and imgui.is_item_hovered() then imgui.set_tooltip(b[3]) end
    end
end

function ui.main_button(label, fn)
    ui.push_color(21, rgb(0x7A1C27))
    ui.scope(function() imgui.pop_style_color(1) end, ui.buttons, { { label, fn } })
end

function ui.amounts(label, value, id, amounts, fn)
    ui.label(label, ui.px(60), COLOR.dim)
    ui.label(value, ui.px(100))
    local list = {}
    for i, n in ipairs(amounts) do list[i] = { "+" .. n .. "##" .. id, function() fn(n) end } end
    ui.buttons(list)
end

function ui.combo(label, index, labels)
    ui.label(label, ui.px(90))
    imgui.set_next_item_width(ui.avail())
    return imgui.combo("##" .. label, index, labels)
end

function ui.key_cap(vk) return (key_name(vk):gsub("Numpad", "Num")) end

function ui.dot(color, text)
    local canvas, at, size = ui.canvas(), imgui.get_cursor_screen_pos(), imgui.calc_text_size("A").y
    if canvas then
        canvas:add_circle_filled({ at.x + ui.px(5), at.y + size * 0.5 }, ui.px(4), color, 16)
        imgui.set_cursor_screen_pos({ at.x + ui.px(16), at.y })
        ui.text(text, COLOR.dim)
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
local spawn_index, spawn_count = 1, 10
local weapon_index, all_modes = 1, false

local function page_player()
    ui.card("Survival", function()
        ui.toggle("God mode", "god_mode", "No health loss or death from damage. Scripted deaths still kill.")
        ui.toggle("Ignore hits", "no_hit_reaction", "Attacks do not register at all. May break scripted grabs.")
        ui.main_button("Heal", heal)
    end)
    ui.card("Position", function()
        ui.buttons({ { "Save position", save_position }, { "Load position", load_position } })
    end)
    ui.card("Speed", function()
        ui.multiplier("Move speed", "move_speed", 0.5, 4.0)
        ui.multiplier("Game speed", "game_speed", 0.1, 3.0)
    end)
    if not view.boosts then return end
    ui.card("Duke's upgrades", function()
        for i, boost in ipairs(BOOSTS) do
            ui.label(boost[1], ui.avail() - ui.px(110), view.boosts[i] and COLOR.dim or nil)
            if view.boosts[i] then
                ui.value("Unlocked", COLOR.gold)
            else
                ui.buttons({ { "Unlock##" .. boost[1], function() buy_boost(boost) end } })
            end
        end
        local bags = view.baggage or 0
        ui.note("Extra Baggage: " .. bags .. " of " .. MAX_BAGGAGE)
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
    ui.card("Gun handling", function()
        ui.toggle("No recoil", "no_recoil", "The view no longer kicks. The gun itself still animates.")
        ui.toggle("No spread", "no_spread", "Bullets go where you aim. Shotgun pellets all hit one spot.")
        ui.multiplier("Fire rate", "fire_rate", 0.5, 10.0)
    end)
    ui.card("Enemies", function()
        ui.toggle("One-hit kills", "one_hit_kill", "Turn off for bosses: skipping a phase can break the fight.")
        local changed, v = ui.switch("Freeze enemies", freeze_enemies, nil, "freeze_enemies")
        if changed then freeze_enemies = v end
        ui.multiplier("Damage dealt", "damage_mult", 0.1, 20.0)
    end)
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
        ui.toggles({ { "Boxes", "esp_box" }, { "Names and distance", "esp_name" }, { "Health", "esp_health" },
            { "Lines", "esp_line" }, { "Show animals", "esp_animals" } })
        ui.slider("ESP range", "esp_distance", 5.0, 200.0, "%.0f m")
        if cfg.esp or cfg.aimbot or cfg.triggerbot then
            ui.note(string.format("Enemies: %d active, %d tracked", active_enemies, #targets))
        end
    end)
    ui.card("Aimbot", function()
        ui.toggle("Aimbot", "aimbot", "Turns the view to an enemy near the crosshair while you aim a gun.")
        ui.toggle("Also when not aiming", "aim_always")
        ui.toggle("Only enemies in the open", "aim_visible")
        ui.toggle("Show the aimbot area", "aim_circle")
        ui.label("Aim at", ui.px(140))
        imgui.set_next_item_width(ui.avail())
        local changed, v = imgui.combo("##aim_point", cfg.aim_point, AIM_POINTS)
        if changed then cfg.aim_point = v save_cfg() end
        ui.slider("Area", "aim_fov", 1.0, 60.0, "%.0f degrees")
        ui.slider("Smoothing", "aim_smooth", 0.0, 10.0, "%.1f")
    end)
    ui.card("Triggerbot", function()
        ui.toggle("Triggerbot", "triggerbot", "Fires when an enemy is under the crosshair while you aim a gun.")
        ui.toggle("Fire when not aiming", "trigger_always", "Also fires from the hip, with a gun in hand.")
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
        ui.label(stat.name, ui.px(120))
        if imgui.button("-" .. id, { ui.px(28), 0 }) then step(-1) end
        imgui.same_line()
        local canvas, at = ui.canvas(), imgui.get_cursor_screen_pos()
        if canvas and stat.max > 0 then
            local width = ui.px(150)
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
        ui.buttons({ { (part.attached and "Remove " or "Attach ") .. part.name .. "##gun" .. i,
            function() change(gun.work, part) end } })
    end
end

local function page_weapons()
    ui.card("Add a weapon", function()
        if not view.weapons then ui.note("Weapon list not available yet.") return end
        local changed, v = ui.switch("Show weapons from other modes", all_modes)
        if changed then all_modes, weapon_index = v, 1 end
        local weapons = all_modes and view.weapons.all or view.weapons.story
        if not weapons.list[weapon_index] then weapon_index = 1 end
        changed, v = ui.combo("Weapon", weapon_index, weapons.labels)
        if changed then weapon_index = v end
        local weapon = weapons.list[weapon_index]
        if weapon then ui.main_button("Add weapon", function() add_weapon(weapon) end) end
    end)
    ui.card("Upgrades and attachments", function()
        if #view.guns == 0 then ui.note("No guns in the inventory.") end
        for i, gun in ipairs(view.guns) do
            if imgui.tree_node(gun.name .. "##gun" .. i) then ui.scope(imgui.tree_pop, draw_gun, i, gun) end
        end
    end)
end

local function page_items()
    ui.card("Add an item", function()
        local changed, v = ui.combo("Item", spawn_index, spawn_labels)
        if changed then spawn_index = v end
        ui.label("Amount", ui.px(90))
        imgui.set_next_item_width(ui.avail())
        changed, v = imgui.slider_int("##Amount", spawn_count, 1, 100)
        if changed then spawn_count = v end
        local entry, count = SPAWNABLE[spawn_index], spawn_count
        ui.main_button("Add item", function() add_item(entry[1], entry[2], count) end)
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

local function page_shop()
    ui.card("Open anywhere", function()
        ui.buttons({ { "Open typewriter (save)", open_typewriter }, { "Open the Duke's shop", open_shop } })
        ui.note("Save only in calm moments, not in boss fights or scripted scenes.")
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

local function page_mercenaries()
    ui.card("Before you play", function()
        ui.note("Scores made with these may be sent to RE NET. Turn them off for real records.", COLOR.bright)
    end)
    ui.card("Time", function()
        ui.toggle("Infinite time", "merc_time", "The clock stops. Time orbs still add to it.")
        ui.label("Add seconds", ui.px(140))
        ui.buttons({ { "+60##merc_time", function() add_merc_time(60) end },
            { "+300##merc_time", function() add_merc_time(300) end } })
    end)
    ui.card("Score", function()
        ui.toggle("Combo never runs out", "merc_combo")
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
            ui.label(a[2], ui.avail() - ui.px(230))
            ui.label(key_name(cfg.keys[a[1]]), ui.px(110), COLOR.gold)
            if imgui.button((waiting and "Press a key" or "Rebind") .. "##" .. a[1], { ui.avail(), 0 }) then
                rebinding = a[1]
            end
        end
        ui.note("Esc cancels a rebind.")
    end)
end

local function page_status()
    if last_error then
        ui.card("Last error", function()
            ui.note(last_error, COLOR.bright)
            if imgui.button("Clear error") then last_error = nil end
        end)
    end
    local attached = 0
    for _, h in ipairs(hook_status) do if h[2] then attached = attached + 1 end end
    ui.card("Game hooks", function()
        ui.note(string.format("%d of %d attached", attached, #hook_status))
        for _, h in ipairs(hook_status) do
            ui.dot(h[2] and COLOR.green or COLOR.bright, h[2] and h[1] or "MISSING  " .. h[1])
        end
    end)
end

-- Name, page, and the settings counted in the badge.
local PAGES = {
    { "Player", page_player, { "god_mode", "no_hit_reaction", "move_speed", "game_speed" } },
    { "Combat", page_combat,
        { "infinite_mag", "infinite_items", "no_recoil", "no_spread", "one_hit_kill", "damage_mult", "fire_rate" } },
    { "ESP and aimbot", page_targeting, { "esp", "aimbot", "triggerbot" } },
    { "Weapons", page_weapons, {} },
    { "Items", page_items, { "free_craft" } },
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
            if imgui.button(name .. "##nav", { width, 0 }) then ui.page = name end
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
    local line_h = imgui.calc_text_size("A").y
    canvas:add_text({ at.x + ui.px(18), at.y + (height - line_h) * 0.5 },
        (selected or hovered) and COLOR.text or COLOR.dim, name)
    local error_here = name == "Status" and last_error
    if active > 0 or error_here then
        local badge = error_here and "!" or tostring(active)
        local x, y = at.x + width - ui.px(20), at.y + height * 0.5
        ui.font(14, function()
            local size = imgui.calc_text_size(badge)
            canvas:add_circle_filled({ x, y }, ui.px(9), COLOR.red, 20)
            canvas:add_text({ x - size.x * 0.5, y - size.y * 0.5 }, COLOR.text, badge)
        end)
    end
end

local function draw_header(origin, width, height)
    local canvas = ui.canvas()
    local health = player and view.health
    local status = health and string.format("Health: %.0f / %.0f", health, view.max_health)
        or "Load a save to use the trainer."
    if canvas then
        canvas:add_rect_filled_multi_color({ origin.x, origin.y }, { origin.x + width, origin.y + height },
            rgb(0x4A121A), rgb(0x171112), rgb(0x171112), rgb(0x2A0D12))
        canvas:add_rect_filled({ origin.x, origin.y + height - 1 }, { origin.x + width, origin.y + height },
            COLOR.red, 0, 0)
        ui.font(25, function()
            canvas:add_text({ origin.x + ui.px(18), origin.y + ui.px(9) }, COLOR.text, "RE8 TRAINER")
        end)
        ui.font(14, function()
            canvas:add_text({ origin.x + ui.px(19), origin.y + ui.px(39) }, COLOR.gold, "Resident Evil Village")
            local bar_w = ui.px(200)
            local x = origin.x + width - bar_w - ui.px(56)
            local text_w = imgui.calc_text_size(status).x
            canvas:add_text({ x + bar_w - text_w, origin.y + ui.px(16) }, health and COLOR.text or COLOR.dim, status)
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
        imgui.set_tooltip("Close. To reopen: Script Generated UI, RE8 Trainer.")
    end
end

local function draw_window()
    local origin, size = imgui.get_window_pos(), imgui.get_window_size()
    local header, footer, side = ui.px(62), ui.px(30), ui.px(170)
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
    if last_message or not last_error then
        ui.dot(last_message and COLOR.gold or COLOR.off, last_message or "Ready")
        if last_error then imgui.same_line() end
    end
    if last_error then ui.dot(COLOR.bright, "An error occurred, see Status.") end
end

-- Its own window, shown together with REFramework's.
re.on_frame(function()
    if not cfg.show_window or not reframework:is_drawing_ui() then return end
    guarded("window", function()
        ui.scale = imgui.calc_text_size("A").y / 16.0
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

re.on_draw_ui(function()
    if not imgui.tree_node("RE8 Trainer") then return end
    local changed, v = imgui.checkbox("Show the trainer window", cfg.show_window)
    if changed then cfg.show_window = v save_cfg() end
    imgui.tree_pop()
end)
