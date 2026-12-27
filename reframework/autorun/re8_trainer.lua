-- RE8 Trainer for REFramework.
-- Menu: open REFramework (Insert) -> Script Generated UI -> RE8 Trainer.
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
    no_recoil = false,
    no_spread = false,
    one_hit_kill = false,
    damage_mult = 1.0,
    move_speed = 1.0,
    game_speed = 1.0,
    hotkeys_enabled = true,
    keys = {
        god_mode = 0x61,       -- Numpad 1
        infinite_mag = 0x62,   -- Numpad 2
        infinite_items = 0x63, -- Numpad 3
        one_hit_kill = 0x64,   -- Numpad 4
        freeze_enemies = 0x65, -- Numpad 5
        heal = 0x66,           -- Numpad 6
        save_pos = 0x67,       -- Numpad 7
        load_pos = 0x68,       -- Numpad 8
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

-- IDs are the app.ObjectNames constants.
local SPAWNABLE = {
    { "Handgun ammo",       4035742995 },
    { "Shotgun ammo",       2210366667 },
    { "Rifle ammo",         3673799677 },
    { "Sniper rifle ammo",  4068437833 },
    { "Magnum ammo",        2599349137 },
    { "Explosive rounds",   3315066367 },
    { "Flash rounds",       1176308768 },
    { "First aid med",      1307368417 },
    { "Pipe bomb",          4132672452 },
    { "Mine",               3842303757 },
    { "Herb",               1509740447 },
    { "Gunpowder",          2050946564 },
    { "Chem fluid",         354140928 },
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
local function on_pre_shoot(args)
    if not cfg.no_recoil and not cfg.no_spread then return end
    local gun = sdk.to_managed_object(args[2]):call("get_weaponGun")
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

-- Using, crafting, throwing and reloading all go through reduceItem. Asking it to
-- remove 0 keeps its non-null Result object, which skipping the call would not.
-- Key items are left alone so story progress still consumes them, and so is
-- anything that happens inside the Duke's shop.
local function in_shop()
    return player ~= nil and try_call(player.status, "get_isInShop") == true
end

hook("app.Inventory", "reduceItem(app.ItemCore.InstanceWork, System.Int32, System.Boolean)", function(args)
    if not cfg.infinite_items or in_shop() then return end
    local work = sdk.to_managed_object(args[3])
    if not work or work:call("get_itemCategoryHash") == KEY_ITEM_CATEGORY then return end
    args[4] = sdk.to_ptr(0)
end, function(ret) return ret end)

hook("app.Inventory", "reduceItem(System.UInt32, System.Int32, System.Boolean, System.Boolean)", function(args)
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
        local damage = try_call(try_call(e, "getReferenceContainer"), "get_damageController")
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
            if f:is_static() and name:match("^it%d") then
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
    if #stats == 0 then return nil end
    return { name = display_name(work:call("get_itemID"), spec:call("get_basic")), work = work, stats = stats }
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
    local capacity = work:call("getMaxIncludeStackSize")
    if capacity > 0 and work:call("get_includeStackSize") > capacity then
        work:call("set_includeStackSize", capacity)
    end
    last_message = "Upgrades changed: " .. gun.name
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

            local entry = { id = id, ammo_id = 0, ammo_count = 0 }
            if weapon:call("get_IsGunSpec") then
                local includable = weapon:call("get_includableItems")
                if includable and includable:call("get_Count") > 0 then
                    local ammo = includable:call("get_Item", 0)
                    entry.ammo_id = ammo:call("get_itemID")
                    entry.ammo_count = ammo:call("get_maxIncludeStackSize")
                end
            end
            entry.name = display_name(id, basic)
            weapons[#weapons + 1] = entry
        end)
    end)
    if #weapons == 0 then return nil end -- tables not loaded yet, retry later

    table.sort(weapons, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    local labels, count = {}, {}
    for _, w in ipairs(weapons) do count[w.name] = (count[w.name] or 0) + 1 end
    for i, w in ipairs(weapons) do
        labels[i] = count[w.name] > 1 and (w.name .. " [" .. item_name(w.id) .. "]") or w.name
    end
    return { list = weapons, labels = labels }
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

local function refresh_view()
    local v = { items = {}, guns = {} }
    if player then
        if not player.weapons then player.weapons = guarded("weapon list", build_weapons) end
        v.weapons = player.weapons
        v.health = player.damage:call("get_health")
        v.max_health = player.damage:call("get_maxHealth")
        if player.inventory then
            v.money = player.inventory:call("get_money")
            each(player.inventory:call("get_items"), function(item)
                local work = item:call("get_work")
                if work and not work:call("get_isHidden") then
                    v.guns[#v.guns + 1] = read_upgrades(item, work)
                    v.items[#v.items + 1] = {
                        work = work,
                        name = item_name(work:call("get_itemID")),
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

    local now = os.clock()
    if now >= next_slow_tick then
        next_slow_tick = now + 0.25
        guarded("enemies", refresh_enemies)
        if reframework:is_drawing_ui() then guarded("view", refresh_view) end
    end

    if #jobs > 0 then
        local pending = jobs
        jobs = {}
        for _, job in ipairs(pending) do guarded("action", job) end
        next_slow_tick = 0
    end
end)

re.on_script_reset(function()
    pcall(unfreeze_all)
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
}

local held, rebinding = {}, nil

local function key_name(vk)
    if vk >= 0x60 and vk <= 0x69 then return "Numpad " .. (vk - 0x60) end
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

---------------------------------------------------------------- UI
local spawn_index, spawn_count = 1, 10
local weapon_index = 1

local function checkbox(label, key, tip)
    local changed, v = imgui.checkbox(label, cfg[key])
    if tip and imgui.is_item_hovered() then imgui.set_tooltip(tip) end
    if changed then cfg[key] = v save_cfg() end
end

local function slider(label, key, lo, hi)
    local changed, v = imgui.slider_float(label, cfg[key], lo, hi, "%.2fx")
    if changed then cfg[key] = v save_cfg() end
    imgui.same_line()
    if imgui.button("Reset##" .. key) then cfg[key] = 1.0 save_cfg() end
end

local function amount_buttons(id, amounts, fn)
    for _, n in ipairs(amounts) do
        imgui.same_line()
        if imgui.button("+" .. n .. "##" .. id) then queue(function() fn(n) end) end
    end
end

local function draw_player()
    checkbox("God mode", "god_mode", "No health loss or death from damage. Scripted deaths still kill.")
    checkbox("Ignore hits", "no_hit_reaction", "Attacks do not register at all. May break scripted grabs.")
    if imgui.button("Heal") then queue(heal) end
    imgui.same_line()
    if imgui.button("Save position") then queue(save_position) end
    imgui.same_line()
    if imgui.button("Load position") then queue(load_position) end
    slider("Move speed", "move_speed", 0.5, 4.0)
    slider("Game speed", "game_speed", 0.1, 3.0)
end

local function draw_combat()
    checkbox("No reload (magazine never empties)", "infinite_mag")
    checkbox("Unlimited items and reserve ammo", "infinite_items",
        "Ammo, meds, throwables and crafting materials are not used up. Key items still are.")
    checkbox("No recoil", "no_recoil", "The view no longer kicks. The gun itself still animates.")
    checkbox("No spread", "no_spread", "Bullets go where you aim. Shotgun pellets all hit one spot.")
    checkbox("One-hit kills", "one_hit_kill", "Turn off for bosses: skipping a phase can break the fight.")
    slider("Damage dealt", "damage_mult", 0.1, 20.0)
    local changed, v = imgui.checkbox("Freeze enemies", freeze_enemies)
    if changed then freeze_enemies = v end
end

local function draw_inventory()
    imgui.text("Lei: " .. tostring(view.money or "-"))
    amount_buttons("lei", { 1000, 10000, 100000 }, function(n)
        if player and player.inventory then player.inventory:call("addMoney", n) end
    end)
    imgui.text("CP: " .. tostring(view.cp or "-"))
    amount_buttons("cp", { 1000, 10000, 100000 }, function(n)
        local cp = sdk.get_managed_singleton("app.CPManager")
        if cp then cp:call("addCP", n) end
    end)

    local changed, v = imgui.combo("Item", spawn_index, spawn_labels)
    if changed then spawn_index = v end
    changed, v = imgui.slider_int("Amount", spawn_count, 1, 100)
    if changed then spawn_count = v end
    if imgui.button("Add item") then
        local entry, count = SPAWNABLE[spawn_index], spawn_count
        queue(function()
            if not player then return end
            local item = sdk.get_managed_singleton("app.InventoryManager")
                :call("createAndAddItem", entry[2], count, 0, 0)
            last_message = item and ("Added " .. count .. "x " .. entry[1])
                or ("Could not add " .. entry[1] .. " (inventory full?)")
        end)
    end

    if view.weapons then
        if not view.weapons.list[weapon_index] then weapon_index = 1 end
        changed, v = imgui.combo("Weapon", weapon_index, view.weapons.labels)
        if changed then weapon_index = v end
        if imgui.button("Add weapon") then
            local weapon = view.weapons.list[weapon_index]
            queue(function() add_weapon(weapon) end)
        end
    else
        imgui.text("Weapon list not available yet.")
    end

    if imgui.tree_node("Weapon upgrades") then
        if #view.guns == 0 then imgui.text("No upgradable guns in the inventory.") end
        for i, gun in ipairs(view.guns) do
            if imgui.tree_node(gun.name .. "##gun" .. i) then
                for _, stat in ipairs(gun.stats) do
                    local id = "##gun" .. i .. "_" .. stat.index
                    for _, step in ipairs({ -1, 1 }) do
                        if imgui.button((step < 0 and "-" or "+") .. id) then
                            queue(function()
                                set_upgrades(gun.work, function(s)
                                    return s.index == stat.index and s.level + step or nil
                                end)
                            end)
                        end
                        imgui.same_line()
                    end
                    imgui.text(string.format("%s: %d / %d", stat.name, stat.level, stat.max))
                end
                if imgui.button("Max all##gun" .. i) then
                    queue(function() set_upgrades(gun.work, function(s) return s.max end) end)
                end
                imgui.same_line()
                if imgui.button("Stock##gun" .. i) then
                    queue(function() set_upgrades(gun.work, function() return 0 end) end)
                end
                imgui.tree_pop()
            end
        end
        imgui.tree_pop()
    end

    if imgui.tree_node("Edit stacks") then
        for i, item in ipairs(view.items) do
            if item.key then
                imgui.text(item.name .. " (key item)")
            else
                local edited, n = imgui.drag_int(item.name .. "##item" .. i, item.stack, 1, 1, 999)
                if edited and n >= 1 then
                    item.stack = n
                    queue(function() item.work:call("set_stackSize", n) end)
                end
            end
        end
        imgui.tree_pop()
    end
end

local function draw_hotkeys()
    checkbox("Enable hotkeys", "hotkeys_enabled")
    for _, a in ipairs(ACTIONS) do
        local waiting = rebinding == a[1]
        if imgui.button((waiting and "Press a key..." or "Rebind") .. "##" .. a[1]) then rebinding = a[1] end
        imgui.same_line()
        imgui.text(a[2] .. ": " .. key_name(cfg.keys[a[1]]))
    end
end

local function draw_status()
    for _, h in ipairs(hook_status) do imgui.text((h[2] and "OK       " or "MISSING  ") .. h[1]) end
    if last_error then
        imgui.text("Last error: " .. last_error)
        if imgui.button("Clear error") then last_error = nil end
    end
end

local SECTIONS = {
    { "Player", draw_player }, { "Combat", draw_combat }, { "Inventory", draw_inventory },
    { "Hotkeys", draw_hotkeys }, { "Status", draw_status },
}

re.on_draw_ui(function()
    if not imgui.tree_node("RE8 Trainer") then return end
    if player and view.health then
        imgui.text(string.format("Health: %.0f / %.0f", view.health, view.max_health))
    else
        imgui.text("Load a save to use the trainer.")
    end
    if last_message then imgui.text(last_message) end
    if last_error then imgui.text("An error occurred, see Status.") end
    for _, s in ipairs(SECTIONS) do
        if imgui.tree_node(s[1]) then
            guarded("ui " .. s[1], s[2])
            imgui.tree_pop()
        end
    end
    imgui.tree_pop()
end)
