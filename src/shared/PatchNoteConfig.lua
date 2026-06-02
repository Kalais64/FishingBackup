-- PatchNoteConfig.lua
-- Berisi data riwayat update dan patch notes.
-- Sangat mudah diupdate dengan menambahkan entry ke tabel Notes.

local PatchNoteConfig = {
    CurrentVersion = "v1.0.1",
    Notes = {
        {
            Version = "v1.0.1",
            Date = "02 Jun 2026",
            Changes = {
                "Added a modular Patch Notes UI inside Settings.",
                "Fixed boat spawning rotation issues.",
                "Optimized fishing auto-catch logic."
            }
        },
        {
            Version = "v1.0.0",
            Date = "01 Jun 2026",
            Changes = {
                "Initial release of the Fishing Game.",
                "Added multiple fishing rods and baits.",
                "Aquarium housing system implemented."
            }
        }
    }
}

return PatchNoteConfig
