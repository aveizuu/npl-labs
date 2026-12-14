local config_path = arg[1] or "examples/films.cfg"
local log_path    = arg[2] or "examples/shoot_log.txt"

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function load_films(path)
    local f, err = io.open(path, "r")
    if not f then
        io.stderr:write("Ошибка открытия конфига '" .. path .. "': " .. tostring(err) .. "\n")
        os.exit(1)
    end

    local films = {}
    local line_no = 0
    for raw in f:lines() do
        line_no = line_no + 1
        local line = trim(raw)
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local name, p_str = line:match("^([^=]+)=(.+)$")
            if name and p_str then
                local p = tonumber(trim(p_str))
                if p and p >= 1.0 then
                    films[#films + 1] = { name = trim(name), p = p }
                else
                    io.stderr:write(string.format("Предупреждение: строка %d — некорректный показатель p\n", line_no))
                end
            else
                io.stderr:write(string.format("Предупреждение: строка %d — неверный формат (ожидалось Название=p)\n", line_no))
            end
        end
    end
    f:close()
    return films
end

local function apply_schwarzschild(t_sec, p)
    if t_sec >= 1.0 then
        return t_sec ^ p
    end
    return t_sec
end

local function format_shutter(t_sec)
    if t_sec >= 1.0 then
        return string.format("%.2f с", t_sec)
    elseif t_sec > 0 then
        return string.format("1/%.0f с (%.4f с)", 1.0 / t_sec, t_sec)
    else
        return "0 с"
    end
end

local function read_positive_number(prompt)
    io.write(prompt)
    io.flush()
    local raw = io.read("*l")
    if not raw then return nil end
    raw = trim(raw):gsub(",", ".")
    -- Поддержка дроби вида 1/125
    local num, den = raw:match("^(%d+%.?%d*)%s*/%s*(%d+%.?%d*)$")
    local val
    if num and den and tonumber(den) > 0 then
        val = tonumber(num) / tonumber(den)
    else
        val = tonumber(raw)
    end
    if not val or val <= 0 then
        return nil
    end
    return val
end

local function print_films(films)
    print("\nДоступные фотоплёнки:")
    for i, film in ipairs(films) do
        print(string.format("  %d) %-20s (p = %.2f)", i, film.name, film.p))
    end
end

local function append_log(path, entry)
    local f, err = io.open(path, "a")
    if not f then
        io.stderr:write("Ошибка записи журнала '" .. path .. "': " .. tostring(err) .. "\n")
        return false
    end
    f:write(entry .. "\n")
    f:close()
    return true
end

local function show_log(path)
    local f = io.open(path, "r")
    if not f then
        print("\nЖурнал съёмки пока пуст.")
        return
    end
    print("\n--- Содержимое журнала (" .. path .. ") ---")
    local content = f:read("*a")
    f:close()
    if trim(content) == "" then
        print("(пусто)")
    else
        io.write(content)
    end
    print("------------------------------------------")
end

local films = load_films(config_path)
if #films == 0 then
    io.stderr:write("Ошибка: в конфиге не найдено ни одной корректной плёнки.\n")
    os.exit(1)
end

print("Калькулятор экспопары и поправки Шварцшильда")
print("Конфиг: " .. config_path .. " | Журнал: " .. log_path)

while true do
    print("\nМеню:")
    print("  1) Выполнить расчёт экспозиции")
    print("  2) Показать список плёнок")
    print("  3) Показать журнал съёмки")
    print("  0) Выход")
    io.write("Выбор: ")
    io.flush()

    local cmd = io.read("*l")
    if not cmd then break end
    cmd = trim(cmd)

    if cmd == "0" then
        print("Завершение работы.")
        break
    elseif cmd == "2" then
        print_films(films)
    elseif cmd == "3" then
        show_log(log_path)
    elseif cmd == "1" then
        print_films(films)
        io.write("Номер плёнки: ")
        io.flush()
        local idx = tonumber(trim(io.read("*l") or ""))
        if not idx or not films[idx] then
            print("Ошибка: неверный номер плёнки.")
        else
            local film = films[idx]
            local t_meas = read_positive_number("Измеренная выдержка в секундах (например, 8 или 1/60): ")
            local f_curr = read_positive_number("Текущая диафрагма f/ (например, 4): ")
            local f_targ = read_positive_number("Целевая диафрагма f/ (например, 8): ")

            if not t_meas or not f_curr or not f_targ then
                print("Ошибка: все числовые параметры должны быть положительными.")
            else
                -- Поправка Шварцшильда для измеренной выдержки на текущей диафрагме
                local t_curr_corr = apply_schwarzschild(t_meas, film.p)

                -- Пересчёт базовой выдержки на целевую диафрагму (закон обратных квадратов)
                local t_target_base = t_meas * ((f_targ / f_curr) ^ 2)
                local t_target_corr = apply_schwarzschild(t_target_base, film.p)

                print("\n--- Результат расчёта ---")
                print(string.format("Плёнка: %s (p = %.2f)", film.name, film.p))
                print(string.format("Текущая пара (f/%.1f): измерено %s -> с поправкой %s",
                    f_curr, format_shutter(t_meas), format_shutter(t_curr_corr)))
                print(string.format("Целевая пара (f/%.1f): базовая %s -> с поправкой %s",
                    f_targ, format_shutter(t_target_base), format_shutter(t_target_corr)))

                local timestamp = os.date("%Y-%m-%d %H:%M:%S")
                local log_line = string.format(
                    "[%s] %s (p=%.2f) | f/%.1f %s -> corr %s | target f/%.1f: base %s -> corr %s",
                    timestamp, film.name, film.p,
                    f_curr, format_shutter(t_meas), format_shutter(t_curr_corr),
                    f_targ, format_shutter(t_target_base), format_shutter(t_target_corr)
                )

                if append_log(log_path, log_line) then
                    print("Запись добавлена в журнал: " .. log_path)
                end
            end
        end
    else
        print("Неизвестная команда, выберите 0–3.")
    end
end