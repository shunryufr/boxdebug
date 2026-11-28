_addon.name = 'boxdebug'
_addon.author = 'ChatGPT'
_addon.version = '1.1.0'
_addon.description = 'Capture temporaire des paquets Windower pour analyser le coffre.'

local logging = false
local log_file = nil
local started_at = nil

local function hex_dump(data)
    if type(data) ~= 'string' then
        return tostring(data)
    end

    local bytes = {}
    for i = 1, #data do
        bytes[#bytes + 1] = string.format('%02X', data:byte(i))
    end
    return table.concat(bytes, ' ')
end

local function packet_line(direction, id, data, injected, blocked)
    if not logging or not log_file then
        return
    end

    local now = os.date('%H:%M:%S')
    local length = (type(data) == 'string') and #data or 0
    local flags = ''
    if injected then flags = flags .. ' injected' end
    if blocked then flags = flags .. ' blocked' end

    log_file:write(string.format(
        '%s | %s | 0x%03X | len=%d%s | %s\n',
        now, direction, tonumber(id) or 0, length, flags, hex_dump(data)
    ))
    log_file:flush()
end

local function start_capture()
    if logging then
        windower.add_to_chat(207, '[boxdebug] Capture déjà active.')
        return
    end

    local path = windower.addon_path .. 'boxdebug.log'
    log_file = io.open(path, 'w')
    if not log_file then
        windower.add_to_chat(167, '[boxdebug] Impossible de créer boxdebug.log')
        return
    end

    logging = true
    started_at = os.time()
    log_file:write('BoxDebug 1.1.0 - capture complète des paquets\n')
    log_file:write('Heure | Direction | ID | longueur/flags | données hexadécimales\n')
    log_file:flush()
    windower.add_to_chat(207, '[boxdebug] Capture démarrée : paquets entrants et sortants.')
    windower.add_to_chat(207, '[boxdebug] Fais un seul essai complet du coffre, puis //boxdebug stop.')
end

local function stop_capture()
    if not logging then
        windower.add_to_chat(207, '[boxdebug] Aucune capture active.')
        return
    end

    logging = false
    if log_file then
        log_file:write(string.format('Fin de capture : %s\n', os.date('%H:%M:%S')))
        log_file:close()
        log_file = nil
    end

    local elapsed = started_at and (os.time() - started_at) or 0
    windower.add_to_chat(207, '[boxdebug] Capture arrêtée (' .. elapsed .. ' secondes).')
    windower.add_to_chat(207, '[boxdebug] Fichier : ' .. windower.addon_path .. 'boxdebug.log')
end

windower.register_event('outgoing chunk', function(id, data, modified, injected, blocked)
    -- Tous les paquets sortants sont enregistrés : le paquet contenant le code
    -- peut utiliser un identifiant différent de ceux déjà observés.
    packet_line('OUT', id, modified or data, injected, blocked)
end)

windower.register_event('incoming chunk', function(id, data, modified, injected, blocked)
    -- Capture complète temporaire pour ne pas manquer la réponse du coffre.
    packet_line('IN ', id, modified or data, injected, blocked)
end)

windower.register_event('addon command', function(command, ...)
    command = (command or ''):lower()

    if command == 'start' then
        start_capture()
    elseif command == 'stop' then
        stop_capture()
    elseif command == 'status' then
        windower.add_to_chat(207, '[boxdebug] Capture : ' .. (logging and 'ACTIVE' or 'arrêtée'))
        if logging then
            windower.add_to_chat(207, '[boxdebug] Fichier : ' .. windower.addon_path .. 'boxdebug.log')
        end
    else
        windower.add_to_chat(207, '[boxdebug] Commandes : //boxdebug start | stop | status')
    end
end)

windower.register_event('unload', function()
    if log_file then
        log_file:close()
        log_file = nil
    end
    logging = false
end)

windower.add_to_chat(207, '[boxdebug] Chargé. Lance //boxdebug start pour commencer.')
