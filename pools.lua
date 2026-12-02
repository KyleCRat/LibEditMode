local MINOR = 18
local lib, minor = LibStub("LibEditMode-RPGBossBar-1.0")
if minor ~= MINOR or lib.internal.embeddingAddon ~= ... then return end

local Acquire = CreateUnsecuredObjectPool().Acquire
local function acquire(self, parent)
    local obj, new = Acquire(self)
    obj:SetParent(parent)
    return obj, new
end

-- A visible dialog can still hold widgets acquired before a LibStub upgrade.
local releasePreviousPools = lib.internal.ReleaseAllPools
local pools = {}

function lib.internal:CreatePool(kind, creationFunc, resetterFunc)
    local pool = CreateUnsecuredObjectPool(creationFunc, resetterFunc)
    pool.Acquire = acquire
    pools[kind] = pool
end

function lib.internal:GetPool(kind)
    return pools[kind]
end

function lib.internal:ReleaseAllPools()
    if releasePreviousPools then
        releasePreviousPools(self)
        releasePreviousPools = nil
    end

    for _, pool in next, pools do
        pool:ReleaseAll()
    end
end
