-- ============================================================================
-- GROWTOPIA CPS - CORE AUTO FARM 24H (SPECIAL MYTHICAL RAYMAN 10 FAR - CPS EDITION)
-- Fitur: GUI /menu & /cekid (AddHook), Auto Save/Load & Reset JSON, 10 Far (H/V),
--        Anti-Miss Plant & Harvest, Direct Gems Tracker, Auto UWS + Restock Drop,
--        Auto Switch Magplant, Auto ModFly, Auto Reconnect, 1-Report Webhook,
--        Online UserID Lifetime Whitelist, & Pcall Anti-Crash.
-- ============================================================================

-- ==========================================
-- BAGIAN 1: DEFAULT CONFIG & IDENTITAS SISTEM
-- ==========================================
local SCRIPT_VERSION = "v1.0-CPS"
local CONFIG_FILE = "zesen_autofarm_config.json"
local LICENSE_DB_URL = "https://raw.githubusercontent.com/zesenrichs-collab/CPS-DATA-WHITELIST-SCRIPT-AUTO-FARM/refs/heads/main/WHITELISTSCRIPTAUTOFARM.txt"

local Config = {
    PosX = 50,
    PosY = 23,
    FarmMode = "HORIZONTAL",       -- "HORIZONTAL" atau "VERTICAL"
    DelayPlant = 110,
    DelayHarvest = 100,
    DelayLoop = 400,
    FindPathDelay = 200,
    SeedID = 4585,
    BlockID = 4584,
    MagplantID = 5638,
    RemoteID = 5640,
    UWS_ID = 12600,
    AutoUWS = true,
    AutoRestockUWS = true,
    RestockX = 52,
    RestockY = 23,
    AutoSwitchMag = true,
    FarmWorld = "",
    WorldID = "",
    AutoReconnect = true,
    DelayReconnect = 5000,
    WebhookURL = "",
    EnableWebhook = true,
    WebhookMinInterval = 15
}

local MagplantList = {
    {x = 48, y = 23},
    {x = 49, y = 23}
}

-- Variabel Sistem Internal (Jangan Diubah)
local FAR_RANGE = 10
local STEP_SIZE = 1
local MAX_WORLD_W = 100
local MAX_WORLD_H = 60

local currentMagIndex = 1
local isRunning = true
local isPaused = true
local uwsNotified = false
local needInitialRemote = true
local lastErrorTime = 0
local lastCycleWebhookTime = 0
local totalGemsEarned = 0
local cycleCounter = 0
local pendingGemsSinceLastReport = 0
local pendingCyclesSinceLastReport = 0

function registerHook(eventName, hookName, callbackFunc)
    if AddHook then
        AddHook(eventName, hookName, callbackFunc)
    elseif AddCallback then
        AddCallback(eventName, hookName, callbackFunc)
    end
end

-- ==========================================
-- BAGIAN 2: PENYIMPANAN, PEMBACAAN & RESET JSON LOKAL
-- ==========================================
function escapeJsonStr(str)
    if str == nil then return "" end
    str = tostring(str)
    str = str:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "")
    return str
end

function saveConfigToJSON()
    local magEntries = {}
    for _, mag in ipairs(MagplantList) do
        table.insert(magEntries, string.format('{"x":%d,"y":%d}', tonumber(mag.x) or 0, tonumber(mag.y) or 0))
    end

    local jsonStr = string.format([[{
  "PosX": %d,
  "PosY": %d,
  "FarmMode": "%s",
  "DelayPlant": %d,
  "DelayHarvest": %d,
  "DelayLoop": %d,
  "FindPathDelay": %d,
  "SeedID": %d,
  "BlockID": %d,
  "RemoteID": %d,
  "UWS_ID": %d,
  "AutoUWS": %s,
  "AutoRestockUWS": %s,
  "RestockX": %d,
  "RestockY": %d,
  "AutoSwitchMag": %s,
  "FarmWorld": "%s",
  "WorldID": "%s",
  "AutoReconnect": %s,
  "WebhookURL": "%s",
  "EnableWebhook": %s,
  "MagplantList": [%s]
}]],
        tonumber(Config.PosX) or 50,
        tonumber(Config.PosY) or 23,
        escapeJsonStr(Config.FarmMode),
        tonumber(Config.DelayPlant) or 110,
        tonumber(Config.DelayHarvest) or 100,
        tonumber(Config.DelayLoop) or 400,
        tonumber(Config.FindPathDelay) or 200,
        tonumber(Config.SeedID) or 4585,
        tonumber(Config.BlockID) or 4584,
        tonumber(Config.RemoteID) or 5640,
        tonumber(Config.UWS_ID) or 12600,
        tostring(Config.AutoUWS),
        tostring(Config.AutoRestockUWS),
        tonumber(Config.RestockX) or 52,
        tonumber(Config.RestockY) or 23,
        tostring(Config.AutoSwitchMag),
        escapeJsonStr(Config.FarmWorld),
        escapeJsonStr(Config.WorldID),
        tostring(Config.AutoReconnect),
        escapeJsonStr(Config.WebhookURL),
        tostring(Config.EnableWebhook),
        table.concat(magEntries, ",")
    )

    local ok, file = pcall(io.open, CONFIG_FILE, "w")
    if ok and file then
        file:write(jsonStr)
        file:close()
        LogToConsole("`2[CONFIG] Pengaturan tersimpan otomatis ke " .. CONFIG_FILE)
        return true
    else
        LogToConsole("`9[CONFIG] Pengaturan diterapkan untuk sesi ini.")
        return false
    end
end

function loadConfigFromJSON()
    local ok, file = pcall(io.open, CONFIG_FILE, "r")
    if not ok or not file then
        LogToConsole("`9[CONFIG] File JSON belum ada. Ketik `2/menu `9di chat untuk mengatur.")
        return false
    end

    local content = file:read("*a")
    file:close()

    if not content or content == "" then return false end

    local numKeys = {"PosX", "PosY", "DelayPlant", "DelayHarvest", "DelayLoop", "FindPathDelay", "SeedID", "BlockID", "RemoteID", "UWS_ID", "RestockX", "RestockY"}
    for _, key in ipairs(numKeys) do
        local val = content:match('"' .. key .. '"%s*:%s*(-?%d+)')
        if val then Config[key] = tonumber(val) end
    end

    local strKeys = {"FarmMode", "FarmWorld", "WorldID", "WebhookURL"}
    for _, key in ipairs(strKeys) do
        local val = content:match('"' .. key .. '"%s*:%s*"([^"]*)"')
        if val then Config[key] = val end
    end

    local boolKeys = {"AutoUWS", "AutoRestockUWS", "AutoSwitchMag", "AutoReconnect", "EnableWebhook"}
    for _, key in ipairs(boolKeys) do
        local val = content:match('"' .. key .. '"%s*:%s*(true|false)')
        if val then Config[key] = (val == "true") end
    end

    local magBlock = content:match('"MagplantList"%s*:%s*%[(.-)%]')
    if magBlock then
        local parsedMags = {}
        for mx, my in magBlock:gmatch('{"x"%s*:%s*(-?%d+)%s*,%s*"y"%s*:%s*(-?%d+)}') do
            table.insert(parsedMags, {x = tonumber(mx), y = tonumber(my)})
        end
        if #parsedMags > 0 then
            MagplantList = parsedMags
        end
    end

    LogToConsole("`2[CONFIG] Pengaturan berhasil dimuat dari " .. CONFIG_FILE .. "!")
    isPaused = false
    return true
end

function resetConfigToDefault()
    pcall(os.remove, CONFIG_FILE)

    Config.PosX = 50
    Config.PosY = 23
    Config.FarmMode = "HORIZONTAL"
    Config.DelayPlant = 110
    Config.DelayHarvest = 100
    Config.DelayLoop = 400
    Config.FindPathDelay = 200
    Config.SeedID = 4585
    Config.BlockID = 4584
    Config.MagplantID = 5638
    Config.RemoteID = 5640
    Config.UWS_ID = 12600
    Config.AutoUWS = true
    Config.AutoRestockUWS = true
    Config.RestockX = 52
    Config.RestockY = 23
    Config.AutoSwitchMag = true
    Config.FarmWorld = GetWorld() and GetWorld().name:upper() or ""
    Config.WorldID = ""
    Config.AutoReconnect = true
    Config.DelayReconnect = 5000
    Config.WebhookURL = ""
    Config.EnableWebhook = true
    Config.WebhookMinInterval = 15

    MagplantList = {
        {x = 48, y = 23},
        {x = 49, y = 23}
    }

    currentMagIndex = 1
    isPaused = true
    needInitialRemote = true
    LogToConsole("`2[RESET] Pengaturan dikembalikan ke default & file JSON lama dihapus!")
end

-- ==========================================
-- BAGIAN 3: VALIDASI & FUNGSI PEMBANTU
-- ==========================================
function isTileValid(x, y)
    if x == nil or y == nil then return false end
    if x < 0 or y < 0 or x >= MAX_WORLD_W or y >= MAX_WORLD_H then return false end
    if GetWorld() == nil then return false end
    return GetTile(x, y) ~= nil
end

function formatNumber(n)
    local formatted = tostring(math.floor(n or 0))
    local k
    while true do
        formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
        if k == 0 then break end
    end
    return formatted
end

function getCurrentGems()
    if GetGems then return GetGems() or 0 end
    local me = GetLocal()
    if me ~= nil and me.gems ~= nil then return me.gems end
    return 0
end

function sendTileAction(x, y, itemID)
    local me = GetLocal()
    if me == nil or not isTileValid(x, y) then return end
    SendPacketRaw({
        type = 3,
        int_data = itemID,
        int_x = x,
        int_y = y,
        pos_x = me.pos.x,
        pos_y = me.pos.y
    })
end

function getItemCount(itemID)
    if GetInventory() == nil then return 0 end
    for _, item in pairs(GetInventory()) do
        if item.id == itemID then return item.count end
    end
    return 0
end

function applyModFly()
    if SetModFly then SetModFly(true)
    elseif ChangeValue then ChangeValue("ModFly", true) end
end

function moveWithSpeed(targetX, targetY)
    if not isTileValid(targetX, targetY) then
        error(string.format("Koordinat tujuan di luar batas world: X=%s, Y=%s", tostring(targetX), tostring(targetY)))
    end

    applyModFly()
    local me = GetLocal()
    if me == nil then return end

    local startX = math.floor(me.pos.x / 32)
    local startY = math.floor(me.pos.y / 32)
    local maxSteps = 200
    local stepCount = 0

    while (startX ~= targetX or startY ~= targetY) and GetWorld() ~= nil and stepCount < maxSteps do
        stepCount = stepCount + 1
        local stepX = targetX - startX
        local stepY = targetY - startY

        if math.abs(stepX) > STEP_SIZE then stepX = (stepX > 0 and STEP_SIZE or -STEP_SIZE) end
        if math.abs(stepY) > STEP_SIZE then stepY = (stepY > 0 and STEP_SIZE or -STEP_SIZE) end

        startX = startX + stepX
        startY = startY + stepY

        FindPath(startX, startY)
        SendPacketRaw({ type = 0, pos_x = startX * 32, pos_y = startY * 32, state = 4 })
        Sleep(Config.FindPathDelay)
    end
end

-- ==========================================
-- BAGIAN 4: DISCORD WEBHOOK (SESUAI API CPS)
-- ==========================================
function sendDiscordWebhook(activityTitle, description, colorDecimal, batchGems)
    if not Config.EnableWebhook or Config.WebhookURL == "" or not string.find(Config.WebhookURL, "discord") then
        return
    end

    local botName = "Unknown"
    if GetLocal() ~= nil and GetLocal().name ~= nil then
        botName = GetLocal().name:gsub("`.", "")
    end

    local uwsLeft = getItemCount(Config.UWS_ID)
    local uwsStatus = tostring(uwsLeft) .. " pcs"
    if uwsLeft == 0 then uwsStatus = "0 pcs (HABIS!)" end

    local magInfo = string.format("Magplant #%d", currentMagIndex)
    if MagplantList[currentMagIndex] then
        magInfo = string.format("#%d (X:%d, Y:%d)", currentMagIndex, MagplantList[currentMagIndex].x, MagplantList[currentMagIndex].y)
    end

    local gemsInfo = string.format("+%s (Total: %s)", formatNumber(batchGems or 0), formatNumber(totalGemsEarned))

    local payload = string.format([[
    {
        "username": "Growtopia CPS Monitor",
        "embeds": [{
            "title": "%s",
            "description": "%s",
            "color": %d,
            "fields": [
                { "name": "Akun / Bot", "value": "%s", "inline": true },
                { "name": "World Farm", "value": "%s", "inline": true },
                { "name": "Sisa UWS", "value": "%s", "inline": true },
                { "name": "Magplant Aktif", "value": "%s", "inline": true },
                { "name": "Total Siklus", "value": "%s siklus", "inline": true },
                { "name": "Gems Harvest", "value": "%s", "inline": true }
            ],
            "footer": { "text": "Rayman 10 Far Auto Farm 24H (%s) | Anti Rate-Limit" }
        }]
    }
    ]],
    escapeJsonStr(activityTitle),
    escapeJsonStr(description),
    colorDecimal,
    escapeJsonStr(botName),
    escapeJsonStr(Config.FarmWorld),
    uwsStatus,
    magInfo,
    formatNumber(cycleCounter),
    gemsInfo,
    SCRIPT_VERSION)

    if MakeRequest then
        MakeRequest(Config.WebhookURL, "POST", {["Content-Type"] = "application/json"}, payload)
    elseif HttpPost then
        HttpPost(Config.WebhookURL, payload, "application/json")
    end
end

-- ==========================================
-- BAGIAN 5: PROTEKSI LISENSI LIFETIME & DIALOG GUI
-- ==========================================
function getAccountUserID()
    local me = GetLocal()
    if me == nil then return "" end
    local uid = me.userid or me.user_id or me.id
    if uid == nil then return "" end
    return tostring(math.floor(tonumber(uid) or 0))
end

function isUserIDWhitelisted(targetUID)
    if targetUID == "" or targetUID == "0" then
        return false, "UserID tidak terbaca"
    end

    local responseBody = nil
    if MakeRequest then
        local r = MakeRequest(LICENSE_DB_URL, "GET")
        if r and not r.error and r.content then
            responseBody = r.content
        elseif r and r.error then
            return false, "HTTP " .. tostring(r.status) .. ": " .. tostring(r.errorMessage)
        end
    elseif HttpGet then
        responseBody = HttpGet(LICENSE_DB_URL)
    end

    if not responseBody or responseBody == "" then
        return false, "Gagal terhubung ke server lisensi"
    end

    for line in responseBody:gmatch("[^\r\n]+") do
        local cleanUID = line:gsub("#.*$", ""):gsub("%s+", "")
        if cleanUID ~= "" and cleanUID == targetUID then
            return true, "Terdaftar (Lifetime)"
        end
    end

    return false, "Belum Terdaftar"
end

function verifyScriptLicense()
    LogToConsole("`9[LICENSE] Memverifikasi lisensi Lifetime...")
    local myUserID = getAccountUserID()
    local isValid, reason = isUserIDWhitelisted(myUserID)

    if isValid then
        LogToConsole("`2[LICENSE AKTIF] UserID: " .. myUserID .. " | Tipe: LIFETIME")
        return true
    else
        LogToConsole("`4[AKSES DITOLAK] UserID (" .. myUserID .. ") - " .. reason .. "! Ketik /cekid di chat.")
        return false
    end
end

function showLicenseInfoDialog()
    local myUID = getAccountUserID()
    local isValid, _ = isUserIDWhitelisted(myUID)
    local statusColor = isValid and "`2" or "`4"
    local statusLabel = isValid and "AKTIF (LIFETIME)" or "BELUM TERDAFTAR"

    local dialogText = string.format([[
set_default_color|`o
add_label_with_icon|big|`wInformasi Lisensi Script (%s)|left|5638|
add_spacer|small|
add_textbox|`wUserID Akun Kamu: `2%s|left|
add_textbox|`wStatus Lisensi: %s%s|left|
add_textbox|`wMasa Aktif: `eLIFETIME (Permanen Sekali Beli)|left|
add_spacer|small|
add_textbox|`oKirimkan nomor `2UserID `odi atas kepada penjual untuk aktivasi permanen.|left|
add_spacer|small|
end_dialog|license_info_dialog|Tutup||
]], SCRIPT_VERSION, myUID, statusColor, statusLabel)

    SendVarlist({ [0] = "OnDialogRequest", [1] = dialogText })
end

function showMainConfigDialog()
    local statusFarm = isPaused and "`4PAUSED (Berhenti)" or "`2RUNNING (Berjalan)"
    local toggleBtnLabel = isPaused and "`2Mulai Farming (START)" or "`4Hentikan Sementara (PAUSE)"
    local worldName = Config.FarmWorld
    if worldName == "" and GetWorld() ~= nil then
        worldName = GetWorld().name
    end

    local dialogText = string.format([[
set_default_color|`o
add_label_with_icon|big|`wMenu Auto Farm 10 Far Rayman (%s)|left|5638|
add_textbox|`wStatus Bot Saat Ini: %s|left|
add_spacer|small|
add_button|btn_toggle_farm|%s|noflags|0|0|
add_button|btn_set_current_pos|`9Gunakan Posisi Karakter Sekarang (X & Y)|noflags|0|0|
add_button|btn_manage_magplant|`eAtur Daftar Magplant (%d Terdaftar)|noflags|0|0|
add_button|btn_ask_reset|`4Reset Pengaturan ke Default (Hapus JSON)|noflags|0|0|
add_spacer|small|
add_label_with_icon|small|`wPengaturan Koordinat & Mode|left|18|
add_text_input|inp_posx|PosX Berdiri:|%d|5|
add_text_input|inp_posy|PosY Berdiri:|%d|5|
add_text_input|inp_mode|Mode (HORIZONTAL / VERTICAL):|%s|12|
add_text_input|inp_world|Nama World Farm:|%s|20|
add_text_input|inp_worldid|ID Pintu World (Opsional):|%s|15|
add_spacer|small|
add_label_with_icon|small|`wPengaturan Kecepatan & UWS|left|12600|
add_text_input|inp_dplant|Delay Plant (ms):|%d|6|
add_text_input|inp_dharvest|Delay Harvest (ms):|%d|6|
add_text_input|inp_restockx|Koordinat X Drop UWS:|%d|5|
add_text_input|inp_restocky|Koordinat Y Drop UWS:|%d|5|
add_checkbox|chk_autouws|Aktifkan Auto UWS|%d|
add_checkbox|chk_autorestock|Aktifkan Auto Ambil UWS dari Drop|%d|
add_spacer|small|
add_label_with_icon|small|`wPengaturan Discord Webhook|left|32|
add_text_input|inp_webhook|Webhook URL:|%s|120|
add_checkbox|chk_webhook|Aktifkan Laporan Discord Webhook|%d|
add_spacer|small|
end_dialog|zesen_main_menu|Batal|Simpan & Terapkan|
]],
        SCRIPT_VERSION,
        statusFarm,
        toggleBtnLabel,
        #MagplantList,
        Config.PosX,
        Config.PosY,
        Config.FarmMode,
        worldName,
        Config.WorldID,
        Config.DelayPlant,
        Config.DelayHarvest,
        Config.RestockX,
        Config.RestockY,
        Config.AutoUWS and 1 or 0,
        Config.AutoRestockUWS and 1 or 0,
        Config.WebhookURL,
        Config.EnableWebhook and 1 or 0
    )

    SendVarlist({ [0] = "OnDialogRequest", [1] = dialogText })
end

function showConfirmResetDialog()
    local dialogText = [[
set_default_color|`o
add_label_with_icon|big|`4Konfirmasi Reset Pengaturan|left|32|
add_spacer|small|
add_textbox|`wApakah kamu yakin ingin menghapus file pengaturan lama (`ezesen_autofarm_config.json`w) dan mengembalikan seluruh setting ke awal?|left|
add_textbox|`9Bot akan otomatis di-PAUSE setelah di-reset agar kamu bisa mengatur ulang koordinat.|left|
add_spacer|small|
add_button|btn_confirm_reset|`4Ya, Hapus JSON & Reset Default|noflags|0|0|
add_button|btn_cancel_reset|`2Batal & Kembali ke Menu|noflags|0|0|
add_spacer|small|
end_dialog|zesen_confirm_reset|Tutup||
]]
    SendVarlist({ [0] = "OnDialogRequest", [1] = dialogText })
end

function showMagplantManagerDialog()
    local me = GetLocal()
    local curX = me and math.floor(me.pos.x / 32) or 0
    local curY = me and math.floor(me.pos.y / 32) or 0

    local listStr = ""
    for i, mag in ipairs(MagplantList) do
        listStr = listStr .. string.format("add_textbox|`w#%d. Magplant di `2X: %d, Y: %d|left|\n", i, mag.x, mag.y)
    end
    if listStr == "" then
        listStr = "add_textbox|`4Belum ada Magplant terdaftar!|left|\n"
    end

    local dialogText = string.format([[
set_default_color|`o
add_label_with_icon|big|`wDaftar Koordinat Magplant|left|5638|
add_textbox|`oPosisi karaktermu saat ini: `2X: %d, Y: %d|left|
add_spacer|small|
%s
add_spacer|small|
add_text_input|inp_new_magx|Tambah Magplant X:|%d|5|
add_text_input|inp_new_magy|Tambah Magplant Y:|%d|5|
add_button|btn_add_mag|`2+ Tambah Magplant Ini|noflags|0|0|
add_button|btn_del_last_mag|`4- Hapus Magplant Terakhir|noflags|0|0|
add_button|btn_back_main|`wKembali ke Menu Utama|noflags|0|0|
add_spacer|small|
end_dialog|zesen_magplant_menu|Tutup||
]], curX, curY, listStr, curX, curY)

    SendVarlist({ [0] = "OnDialogRequest", [1] = dialogText })
end

registerHook("OnSendPacket", "ZesenGUICallback", function(packetType, packetStr)
    if packetType ~= 2 or not packetStr then return false end

    local chatText = packetStr:match("text|([^\n]+)")
    if chatText then
        local cmd = chatText:gsub("%s+", ""):lower()
        if cmd == "/cekid" then
            if RunThread then RunThread(showLicenseInfoDialog) else showLicenseInfoDialog() end
            return true
        elseif cmd == "/menu" then
            if RunThread then RunThread(showMainConfigDialog) else showMainConfigDialog() end
            return true
        end
    end

    if string.find(packetStr, "dialog_name|zesen_main_menu") then
        local btn = packetStr:match("buttonClicked|([^\n]+)")

        if btn == "btn_toggle_farm" then
            isPaused = not isPaused
            if not isPaused then needInitialRemote = true end
            LogToConsole(isPaused and "`4[MENU] Auto Farm di-PAUSE." or "`2[MENU] Auto Farm DIMULAI!")
            if RunThread then RunThread(showMainConfigDialog) else showMainConfigDialog() end
            return true
        elseif btn == "btn_set_current_pos" then
            local me = GetLocal()
            if me then
                Config.PosX = math.floor(me.pos.x / 32)
                Config.PosY = math.floor(me.pos.y / 32)
                if GetWorld() then Config.FarmWorld = GetWorld().name:upper() end
                saveConfigToJSON()
                LogToConsole(string.format("`2[MENU] Posisi berdiri diperbarui ke X:%d, Y:%d", Config.PosX, Config.PosY))
            end
            if RunThread then RunThread(showMainConfigDialog) else showMainConfigDialog() end
            return true
        elseif btn == "btn_manage_magplant" then
            if RunThread then RunThread(showMagplantManagerDialog) else showMagplantManagerDialog() end
            return true
        elseif btn == "btn_ask_reset" then
            if RunThread then RunThread(showConfirmResetDialog) else showConfirmResetDialog() end
            return true
        end

        local px = packetStr:match("inp_posx|([^\n]+)")
        local py = packetStr:match("inp_posy|([^\n]+)")
        local mode = packetStr:match("inp_mode|([^\n]+)")
        local world = packetStr:match("inp_world|([^\n]+)")
        local wid = packetStr:match("inp_worldid|([^\n]+)")
        local dplant = packetStr:match("inp_dplant|([^\n]+)")
        local dharv = packetStr:match("inp_dharvest|([^\n]+)")
        local rx = packetStr:match("inp_restockx|([^\n]+)")
        local ry = packetStr:match("inp_restocky|([^\n]+)")
        local wh = packetStr:match("inp_webhook|([^\n]+)")
        local cuws = packetStr:match("chk_autouws|([^\n]+)")
        local crest = packetStr:match("chk_autorestock|([^\n]+)")
        local cwh = packetStr:match("chk_webhook|([^\n]+)")

        if px then Config.PosX = tonumber(px) or Config.PosX end
        if py then Config.PosY = tonumber(py) or Config.PosY end
        if mode and (mode:upper() == "HORIZONTAL" or mode:upper() == "VERTICAL") then
            Config.FarmMode = mode:upper()
        end
        if world and world ~= "" then Config.FarmWorld = world:upper():gsub("%s+", "") end
        if wid ~= nil then Config.WorldID = wid:gsub("%s+", "") end
        if dplant then Config.DelayPlant = math.max(50, tonumber(dplant) or Config.DelayPlant) end
        if dharv then Config.DelayHarvest = math.max(50, tonumber(dharv) or Config.DelayHarvest) end
        if rx then Config.RestockX = tonumber(rx) or Config.RestockX end
        if ry then Config.RestockY = tonumber(ry) or Config.RestockY end
        if wh ~= nil then Config.WebhookURL = wh:gsub("%s+", "") end
        if cuws then Config.AutoUWS = (cuws == "1") end
        if crest then Config.AutoRestockUWS = (crest == "1") end
        if cwh then Config.EnableWebhook = (cwh == "1") end

        isPaused = false
        needInitialRemote = true
        saveConfigToJSON()
        return true
    end

    if string.find(packetStr, "dialog_name|zesen_confirm_reset") then
        local btn = packetStr:match("buttonClicked|([^\n]+)")
        if btn == "btn_confirm_reset" then
            resetConfigToDefault()
            if RunThread then RunThread(showMainConfigDialog) else showMainConfigDialog() end
            return true
        elseif btn == "btn_cancel_reset" then
            if RunThread then RunThread(showMainConfigDialog) else showMainConfigDialog() end
            return true
        end
    end

    if string.find(packetStr, "dialog_name|zesen_magplant_menu") then
        local btn = packetStr:match("buttonClicked|([^\n]+)")
        if btn == "btn_add_mag" then
            local mx = tonumber(packetStr:match("inp_new_magx|([^\n]+)"))
            local my = tonumber(packetStr:match("inp_new_magy|([^\n]+)"))
            if mx and my then
                table.insert(MagplantList, {x = mx, y = my})
                saveConfigToJSON()
                LogToConsole(string.format("`2[MAGPLANT] Ditambahkan: X:%d, Y:%d", mx, my))
            end
            if RunThread then RunThread(showMagplantManagerDialog) else showMagplantManagerDialog() end
            return true
        elseif btn == "btn_del_last_mag" then
            if #MagplantList > 0 then
                table.remove(MagplantList, #MagplantList)
                currentMagIndex = 1
                saveConfigToJSON()
                LogToConsole("`4[MAGPLANT] Magplant terakhir dihapus.")
            end
            if RunThread then RunThread(showMagplantManagerDialog) else showMagplantManagerDialog() end
            return true
        elseif btn == "btn_back_main" then
            if RunThread then RunThread(showMainConfigDialog) else showMainConfigDialog() end
            return true
        end
    end

    return false
end)

-- ==========================================
-- BAGIAN 6: MODUL MAGPLANT, RESTOCK & UWS
-- ==========================================
function takeRemote(magX, magY)
    if not isTileValid(magX, magY) or not isTileValid(magX, magY - 1) then
        error(string.format("Koordinat Magplant tidak valid: X=%s, Y=%s", tostring(magX), tostring(magY)))
    end

    LogToConsole("`9[AUTO] Mengambil remote di Magplant X:" .. magX .. " Y:" .. magY)
    moveWithSpeed(magX, magY - 1)
    Sleep(300)

    sendTileAction(magX, magY, 32)
    Sleep(400)

    SendPacket(2, "action|dialog_return\ndialog_name|magplant_edit\nx|" .. magX .. "|\ny|" .. magY .. "|\nbuttonClicked|getRemote")
    Sleep(500)
end

function restockUWSFromDrop()
    if not Config.AutoRestockUWS then return false end

    if not isTileValid(Config.RestockX, Config.RestockY) then
        error(string.format("Koordinat Drop UWS tidak valid: X=%s, Y=%s", tostring(Config.RestockX), tostring(Config.RestockY)))
    end

    LogToConsole("`9[RESTOCK] UWS habis! Mengambil drop UWS di X:" .. Config.RestockX .. " Y:" .. Config.RestockY)
    moveWithSpeed(Config.RestockX, Config.RestockY)
    Sleep(1500)

    local newCount = getItemCount(Config.UWS_ID)
    if newCount > 0 then
        LogToConsole("`2[RESTOCK] Berhasil mengambil UWS! Total sekarang: " .. newCount)
        sendDiscordWebhook(
            "📦 Restock UWS Berhasil",
            string.format("Mengambil ulang UWS dari lantai di **X:%d, Y:%d**.", Config.RestockX, Config.RestockY),
            3066993,
            0
        )
        moveWithSpeed(Config.PosX, Config.PosY)
        return true
    else
        LogToConsole("`4[RESTOCK GAGAL] Tidak ada UWS di koordinat drop!")
        return false
    end
end

function useUWS()
    local me = GetLocal()
    if me == nil then return "Gagal (Karakter nil)" end

    local uwsCount = getItemCount(Config.UWS_ID)

    if uwsCount == 0 and Config.AutoRestockUWS then
        if restockUWSFromDrop() then
            uwsCount = getItemCount(Config.UWS_ID)
            uwsNotified = false
        end
    end

    if uwsCount > 0 then
        uwsNotified = false
        sendTileAction(math.floor(me.pos.x / 32), math.floor(me.pos.y / 32), Config.UWS_ID)
        Sleep(700)
        return "Aktif (UWS disemprotkan)"
    else
        if not uwsNotified then
            sendDiscordWebhook(
                "🚨 Stok UWS Habis",
                string.format("UWS di inventory habis (**0 pcs**) dan stok drop di **X:%d, Y:%d** kosong.", Config.RestockX, Config.RestockY),
                15158332,
                0
            )
            uwsNotified = true
        end
        return "Dilewati (Stok UWS 0)"
    end
end

-- ==========================================
-- BAGIAN 7: KOORDINAT 10 FAR & ANTI-MISS
-- ==========================================
function getTargetTiles()
    local tiles = {}
    for i = 1, FAR_RANGE do
        local tx, ty = Config.PosX, Config.PosY
        if Config.FarmMode == "HORIZONTAL" then
            tx = Config.PosX + i
        elseif Config.FarmMode == "VERTICAL" then
            ty = Config.PosY - i
        end

        if isTileValid(tx, ty) then
            table.insert(tiles, {x = tx, y = ty})
        end
    end

    if #tiles == 0 then
        error("Tidak ada tile target valid di sekitar PosX/PosY! Ketik /menu untuk mengatur koordinat.")
    end

    return tiles
end

function hasEmptyTiles(targets)
    for _, tile in ipairs(targets) do
        if isTileValid(tile.x, tile.y) then
            local tileInfo = GetTile(tile.x, tile.y)
            if tileInfo and tileInfo.fg == 0 then return true end
        end
    end
    return false
end

function hasRemainingTrees(targets)
    for _, tile in ipairs(targets) do
        if isTileValid(tile.x, tile.y) then
            local tileInfo = GetTile(tile.x, tile.y)
            if tileInfo and tileInfo.fg ~= 0 then return true end
        end
    end
    return false
end

-- ==========================================
-- BAGIAN 8: HOOK DETEKSI MAGPLANT HABIS (ONVARIANT)
-- ==========================================
registerHook("OnVariant", "MagplantEmptyCheck", function(var)
    pcall(function()
        if var[0] == "OnTalkBubble" or var[0] == "OnConsoleMessage" then
            local text = var[1] or ""
            if string.find(text:lower(), "magplant is empty") or string.find(text:lower(), "out of items") then
                if Config.AutoSwitchMag and #MagplantList > 0 then
                    local emptyMag = MagplantList[currentMagIndex]
                    currentMagIndex = currentMagIndex + 1
                    if currentMagIndex > #MagplantList then currentMagIndex = 1 end
                    local nextMag = MagplantList[currentMagIndex]

                    LogToConsole("`4[INFO] Magplant kosong! Beralih ke Magplant berikutnya...")
                    if RunThread then
                        RunThread(function()
                            sendDiscordWebhook(
                                "⚠️ Magplant Habis - Pindah Remote",
                                string.format("Magplant di **X:%d, Y:%d** habis.\nBerpindah mengambil remote ke Magplant **X:%d, Y:%d**.", emptyMag.x, emptyMag.y, nextMag.x, nextMag.y),
                                16753920,
                                0
                            )
                            takeRemote(nextMag.x, nextMag.y)
                        end)
                    end
                end
            end
        end
    end)
    return false
end)

-- ==========================================
-- BAGIAN 9: AUTO RECONNECT & SIKLUS FARMING
-- ==========================================
function checkConnectionAndWorld()
    if not Config.AutoReconnect or Config.FarmWorld == "" then return true end

    local me = GetLocal()
    local currentWorld = GetWorld()

    if me == nil or currentWorld == nil or currentWorld.name == "" or currentWorld.name == "EXIT" then
        LogToConsole("`4[RECONNECT] Terputus! Mencoba masuk kembali ke " .. Config.FarmWorld .. "...")
        sendDiscordWebhook(
            "🔄 Sedang Reconnect",
            "Karakter terputus / keluar dari world. Mencoba masuk kembali ke **" .. Config.FarmWorld .. "**...",
            15158332,
            0
        )

        Sleep(Config.DelayReconnect)
        local targetWorld = Config.FarmWorld
        if Config.WorldID ~= "" then targetWorld = targetWorld .. "|" .. Config.WorldID end

        SendPacket(3, "action|join_request\nname|" .. targetWorld .. "\ninvitedWorld|0")
        Sleep(4000)
        return false
    end

    if currentWorld.name:upper() ~= Config.FarmWorld:upper() then
        local targetWorld = Config.FarmWorld
        if Config.WorldID ~= "" then targetWorld = targetWorld .. "|" .. Config.WorldID end
        SendPacket(3, "action|join_request\nname|" .. targetWorld .. "\ninvitedWorld|0")
        Sleep(4000)
        return false
    end

    return true
end

function runSingleFarmCycle()
    if isPaused then
        Sleep(1000)
        return
    end

    if not checkConnectionAndWorld() then
        needInitialRemote = true
        Sleep(1000)
        if not verifyScriptLicense() then isRunning = false end
        return
    end

    applyModFly()

    if needInitialRemote and #MagplantList > 0 then
        Sleep(800)
        takeRemote(MagplantList[currentMagIndex].x, MagplantList[currentMagIndex].y)
        needInitialRemote = false
    end

    local me = GetLocal()
    if me == nil then return end

    local curX = math.floor(me.pos.x / 32)
    local curY = math.floor(me.pos.y / 32)
    if curX ~= Config.PosX or curY ~= Config.PosY then
        moveWithSpeed(Config.PosX, Config.PosY)
    end

    local targets = getTargetTiles()

    -- FASE 1: PLANT SEED (ANTI-MISS 10 TILE)
    local plantAttempts = 0
    while hasEmptyTiles(targets) and isRunning and not isPaused and GetWorld() ~= nil do
        plantAttempts = plantAttempts + 1
        for _, tile in ipairs(targets) do
            if GetWorld() == nil or isPaused then break end
            if isTileValid(tile.x, tile.y) then
                local tileInfo = GetTile(tile.x, tile.y)
                if tileInfo and tileInfo.fg == 0 then
                    sendTileAction(tile.x, tile.y, Config.RemoteID)
                    Sleep(Config.DelayPlant)
                end
            end
        end
        Sleep(200)
        if plantAttempts >= 15 then plantAttempts = 0; Sleep(500) end
    end

    -- FASE 2: MEMAKAI UWS
    local uwsActionStatus = "Nonaktif"
    if Config.AutoUWS and not isPaused and GetWorld() ~= nil and not hasEmptyTiles(targets) then
        Sleep(200)
        uwsActionStatus = useUWS()
        Sleep(300)
    end

    local gemsBeforeHarvest = getCurrentGems()

    -- FASE 3: HARVEST TREE (ANTI-MISS 10 TILE)
    local harvestAttempts = 0
    while hasRemainingTrees(targets) and isRunning and not isPaused and GetWorld() ~= nil do
        harvestAttempts = harvestAttempts + 1
        for _, tile in ipairs(targets) do
            if GetWorld() == nil or isPaused then break end
            if isTileValid(tile.x, tile.y) then
                local tileInfo = GetTile(tile.x, tile.y)
                if tileInfo and tileInfo.fg ~= 0 then
                    sendTileAction(tile.x, tile.y, 18)
                    Sleep(Config.DelayHarvest)
                end
            end
        end
        Sleep(200)
        if harvestAttempts >= 15 then harvestAttempts = 0; Sleep(500) end
    end

    Sleep(150)

    local gemsAfterHarvest = getCurrentGems()
    local earnedThisCycle = math.max(0, gemsAfterHarvest - gemsBeforeHarvest)
    totalGemsEarned = totalGemsEarned + earnedThisCycle
    cycleCounter = cycleCounter + 1

    pendingGemsSinceLastReport = pendingGemsSinceLastReport + earnedThisCycle
    pendingCyclesSinceLastReport = pendingCyclesSinceLastReport + 1

    LogToConsole(string.format("`2[SIKLUS #%d SELESAI] +%s Gems | Total: %s Gems", cycleCounter, formatNumber(earnedThisCycle), formatNumber(totalGemsEarned)))

    -- FASE 4: KIRIM 1 LAPORAN RINGKAS KE DISCORD
    local now = os.time()
    if (now - lastCycleWebhookTime) >= Config.WebhookMinInterval then
        local summaryDesc = string.format(
            "• **Plant Seed:** 10 Tile (%s) - 0 Miss\n" ..
            "• **Status UWS:** %s\n" ..
            "• **Harvest Tree:** 10 Tile - Selesai (%d siklus terakhir)\n" ..
            "• **Saldo Gems Akun:** %s Gems",
            Config.FarmMode,
            uwsActionStatus,
            pendingCyclesSinceLastReport,
            formatNumber(gemsAfterHarvest)
        )

        sendDiscordWebhook(
            "✅ Laporan Siklus Auto Farm",
            summaryDesc,
            3066993,
            pendingGemsSinceLastReport
        )

        lastCycleWebhookTime = now
        pendingGemsSinceLastReport = 0
        pendingCyclesSinceLastReport = 0
    end

    Sleep(Config.DelayLoop)
end

-- ==========================================
-- BAGIAN 10: ENTRY POINT PCALL & LISENSI
-- ==========================================
function startAutoFarm()
    LogToConsole("`2=== SCRIPT AUTO FARM 10 FAR RAYMAN (" .. SCRIPT_VERSION .. ") AKTIF ===")
    LogToConsole("`9Ketik `2/menu `9di chat untuk pengaturan, atau `2/cekid `9untuk cek lisensi.")

    if not loadConfigFromJSON() then
        if RunThread then RunThread(showMainConfigDialog) else showMainConfigDialog() end
    end

    while isRunning do
        local success, err = pcall(runSingleFarmCycle)

        if not success then
            local errMsg = tostring(err)
            LogToConsole("`4[SCRIPT ERROR] Terjadi kesalahan: " .. errMsg)

            local now = os.time()
            if now - lastErrorTime >= 30 then
                lastErrorTime = now
                sendDiscordWebhook(
                    "💥 Script Error (Auto-Recovery)",
                    "Terjadi runtime error di world **" .. Config.FarmWorld .. "**:\n```lua\n" .. errMsg .. "\n```\nMemulihkan skrip dalam 5 detik...",
                    15158332,
                    0
                )
            end

            needInitialRemote = true
            Sleep(5000)
        end
    end
end

-- Verifikasi Lisensi Lifetime Sebelum Menjalankan Skrip
if verifyScriptLicense() then
    startAutoFarm()
else
    isRunning = false
    LogToConsole("`4=== SCRIPT DIHENTIKAN: KETIK /CEKID DI CHAT UNTUK MELIHAT USERID KAMU ===")
end
