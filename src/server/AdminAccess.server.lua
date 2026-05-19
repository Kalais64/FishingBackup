--[[
    ADMIN ACCESS (OBSOLETE / MIGRATED)
    This standalone server script has been successfully migrated to AdminService.lua.
    
    - Admin access checks are now handled via Knit Comm using `AdminService:CheckAdmin(player)`.
    - Client connections are bridged via `KnitRemoteBridge` ("AdminAccessCheck" virtual remote).
    - Player admin attributes are now applied on join directly in `AdminService:KnitStart()`.
]]