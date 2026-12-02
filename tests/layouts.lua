-- Run from the library root with Lua 5.1 and a real LibStub.lua.
local stubPath = assert(
    arg[1],
    "Usage: lua tests/layouts.lua LibStub.lua [old library roots...]"
)
local family = "LibEditMode-RPGBossBar-1.0"

local function noop() end

local function loadIn(env, path, ...)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)(...)
end

local function newClient(presets)
    local handlers = {}
    local function register(_, event, callback)
        handlers[event] = handlers[event] or {}
        table.insert(handlers[event], callback)
    end

    local state = { layouts = {} }
    local env = setmetatable({
        strmatch = string.match,
        EventRegistry = {
            RegisterFrameEventAndCallback = register,
            RegisterCallback = register,
        },
        EditModeManagerFrame = { HookScript = noop },
        EditModeSystemSettingsDialog = { HookScript = noop },
        hooksecurefunc = noop,
        securecallfunction = function(callback, ...)
            return callback(...)
        end,
        C_EditMode = {
            GetLayouts = function()
                return state
            end,
        },
        Enum = { EditModeSettingDisplayType = { Slider = 1 } },
        CopyTable = function(original)
            local copy = {}
            for key, value in pairs(original) do
                copy[key] = value
            end
            return copy
        end,
        CreateUnsecuredObjectPool = function()
            return {
                Acquire = noop,
                releases = 0,
                ReleaseAll = function(self)
                    self.releases = self.releases + 1
                end,
            }
        end,
    }, { __index = _G })
    env._G = env
    for _, name in ipairs(presets) do
        env["EDIT_MODE_" .. name:upper() .. "_SYSTEM_MAP"] = {}
    end
    loadIn(env, stubPath)

    local client = {}
    function client:embed(root, addon)
        local namespace = {}
        for _, file in ipairs({
            "LibEditMode.lua",
            "pools.lua",
            "widgets/slider.lua",
        }) do
            loadIn(env, root .. "/" .. file, addon, namespace)
        end
        return env.LibStub(family)
    end

    function client:layouts(event, active, ...)
        state = { activeLayout = active, layouts = {} }
        for _, name in ipairs({ ... }) do
            table.insert(state.layouts, { layoutName = name })
        end
        for _, callback in ipairs(handlers[event]) do
            callback(nil, state)
        end
    end

    return client
end

local function checkLayouts(presets)
    local client = newClient(presets)
    local lib = client:embed(".", "BossBar")
    assert(lib:GetActiveLayoutName() == nil, "before the first layout event")
    local changes, renames = {}, {}
    lib:RegisterCallback("layout", function(name, index)
        table.insert(changes, { name, index })
    end)
    lib:RegisterCallback("rename", function(old, new, index)
        table.insert(renames, { old, new, index })
    end)

    local function selectLayout(index, expected)
        client:layouts("EDIT_MODE_LAYOUTS_UPDATED", index, "Raid", "Solo")
        assert(lib:GetActiveLayout() == index, "active layout index")
        assert(lib:GetActiveLayoutName() == expected, "active layout name")
        assert(
            changes[#changes][1] == expected and changes[#changes][2] == index,
            "layout callback"
        )
    end

    for index, name in ipairs(presets) do
        selectLayout(index, name)
    end
    local count = #presets
    client:layouts("EditMode.SavedLayouts", count, "Renamed", "Solo")
    assert(
        #changes == count,
        "renaming a custom layout must not rename a preset"
    )
    selectLayout(count + 2, "Solo")
    selectLayout(count + 1, "Raid")

    client:layouts("EditMode.SavedLayouts", count + 1, "Heroic", "Solo")
    assert(
        #renames == 2 and renames[2][1] == "Raid" and renames[2][2] == "Heroic",
        "rename identity"
    )
    assert(renames[2][3] == 1, "rename retains the custom-list index")
    assert(
        #changes == count + 3 and changes[#changes][1] == "Heroic",
        "active rename notification"
    )
    assert(lib:GetActiveLayoutName() == "Heroic", "rename persisted in cache")
    selectLayout(count + 3, nil)
end

local function checkLoadOrder(first, second)
    local client = newClient({ "Modern", "Classic", "Gamepad" })
    local lib, firstRevision = client:embed(first, "FirstAddon")
    local firstInternal = lib.internal
    local pool = firstInternal:GetPool(lib.SettingType.Slider)
    assert(pool, "first slider pool")

    local frame, positionName = {}, nil
    lib.frameCallbacks[frame] = function(_, layoutName)
        positionName = layoutName
    end
    local changes = 0
    lib:RegisterCallback("layout", function()
        changes = changes + 1
    end)
    client:layouts("EDIT_MODE_LAYOUTS_UPDATED", 3, "Raid")

    local selected, revision = client:embed(second, "SecondAddon")
    assert(
        selected == lib and revision == 18,
        "LibStub must select the patched implementation"
    )
    assert(lib:GetActiveLayoutName() == "Gamepad", "retained active layout")
    if firstRevision == revision then
        assert(
            lib.internal:GetPool(lib.SettingType.Slider) == pool,
            "second embed replaced the active pool"
        )
    end
    lib.internal:ReleaseAllPools()
    assert(
        pool.releases == 1,
        "widgets acquired before the upgrade were orphaned"
    )
    lib.internal:ReleaseAllPools()
    assert(
        pool.releases == (firstRevision == revision and 2 or 1),
        "retired pool released twice"
    )
    client:layouts("EDIT_MODE_LAYOUTS_UPDATED", 4, "Raid")
    -- Drag and reset handlers on existing frames retain the first internal table.
    firstInternal:TriggerCallback(frame, "CENTER", 0, 0)
    assert(positionName == "Raid", "existing frame wrote into the wrong layout")
    assert(
        changes == 2,
        "duplicated or lost layout callback after second embed"
    )
end

checkLayouts({ "Modern", "Classic", "Gamepad" })
checkLayouts({ "Modern", "Classic" })
checkLayouts({ "Modern", "Gamepad" })
checkLoadOrder(".", ".")
for i = 2, #arg do
    checkLoadOrder(arg[i], ".")
    checkLoadOrder(".", arg[i])
end
print("Layout and library load-order checks passed.")
