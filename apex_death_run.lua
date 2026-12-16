obs = obslua

local deaths = 0
local stock = 0
local meters_per_death = 500
local source_name = ""
local file_path = ""
local format_text = "デス {net}\n{distance_km} km"

local hotkey_inc = obs.OBS_INVALID_HOTKEY_ID
local hotkey_dec = obs.OBS_INVALID_HOTKEY_ID

local function net_deaths()
    return deaths - stock
end

local function signed_number(value)
    if value > 0 then
        return "+" .. tostring(value)
    end
    return tostring(value)
end

local function signed_km(value)
    local text = string.format("%.2f", value)
    if value > 0 then
        return "+" .. text
    end
    return text
end

local function render_text()
    local net = net_deaths()
    local distance_m = net * meters_per_death
    local distance_km = distance_m / 1000.0
    local stock_remain = math.max(stock - deaths, 0)
    local owed = math.max(net, 0)

    local text = format_text
    text = string.gsub(text, "{deaths}", tostring(deaths))
    text = string.gsub(text, "{stock}", tostring(stock))
    text = string.gsub(text, "{stock_remain}", tostring(stock_remain))
    text = string.gsub(text, "{net}", tostring(net))
    text = string.gsub(text, "{net_signed}", signed_number(net))
    text = string.gsub(text, "{owed}", tostring(owed))
    text = string.gsub(text, "{distance_m}", tostring(distance_m))
    text = string.gsub(text, "{distance_km}", signed_km(distance_km))
    text = string.gsub(text, "{owed_km}", string.format("%.2f", owed * meters_per_death / 1000.0))
    text = string.gsub(text, "{stock_km}", string.format("%.2f", stock_remain * meters_per_death / 1000.0))
    return text
end

local function write_file()
    if file_path == nil or file_path == "" then
        return
    end
    local f = io.open(file_path, "w")
    if f ~= nil then
        f:write(render_text())
        f:close()
    end
end

local function update_source()
    if source_name ~= nil and source_name ~= "" then
        local source = obs.obs_get_source_by_name(source_name)
        if source ~= nil then
            local settings = obs.obs_data_create()
            obs.obs_data_set_string(settings, "text", render_text())
            obs.obs_source_update(source, settings)
            obs.obs_data_release(settings)
            obs.obs_source_release(source)
        end
    end
    write_file()
end

local function set_deaths(value)
    if value < 0 then
        value = 0
    end
    deaths = value
    update_source()
end

local function on_inc(pressed)
    if pressed then
        set_deaths(deaths + 1)
    end
end

local function on_dec(pressed)
    if pressed then
        set_deaths(deaths - 1)
    end
end

function script_description()
    return "Apexデス数と走行距離カウンター\nストック（先に走った分）を引いた差引きを表示します。ストックが残っている間はマイナス表記になります。"
end

function script_properties()
    local props = obs.obs_properties_create()

    local p = obs.obs_properties_add_list(
        props,
        "source_name",
        "表示するテキストソース",
        obs.OBS_COMBO_TYPE_EDITABLE,
        obs.OBS_COMBO_FORMAT_STRING
    )
    local sources = obs.obs_enum_sources()
    if sources ~= nil then
        for _, source in ipairs(sources) do
            local id = obs.obs_source_get_unversioned_id(source)
            if id == "text_gdiplus" or id == "text_ft2_source" or id == "text_gdiplus_v2" or id == "text_ft2_source_v2" then
                local name = obs.obs_source_get_name(source)
                obs.obs_property_list_add_string(p, name, name)
            end
        end
        obs.source_list_release(sources)
    end

    obs.obs_properties_add_int(props, "deaths", "現在のデス数", 0, 999999, 1)
    obs.obs_properties_add_int(props, "stock", "ストック（先に走った分）", 0, 999999, 1)
    obs.obs_properties_add_int(props, "meters_per_death", "1デスあたりの距離(m)", 1, 100000, 1)
    obs.obs_properties_add_text(props, "format_text", "表示フォーマット", obs.OBS_TEXT_MULTILINE)
    obs.obs_properties_add_path(props, "file_path", "バックアップ用テキストファイル（任意）", obs.OBS_PATH_FILE_SAVE, "Text (*.txt)", nil)

    obs.obs_properties_add_button(props, "btn_inc", "デス +1", function()
        set_deaths(deaths + 1)
        return true
    end)
    obs.obs_properties_add_button(props, "btn_dec", "デス -1", function()
        set_deaths(deaths - 1)
        return true
    end)
    obs.obs_properties_add_button(props, "btn_update", "表示を更新", function()
        update_source()
        return true
    end)

    return props
end

function script_defaults(settings)
    obs.obs_data_set_default_int(settings, "deaths", 0)
    obs.obs_data_set_default_int(settings, "stock", 0)
    obs.obs_data_set_default_int(settings, "meters_per_death", 500)
    obs.obs_data_set_default_string(settings, "format_text", "デス {net}\n{distance_km} km")
    obs.obs_data_set_default_string(settings, "source_name", "デスカウンター")
end

function script_update(settings)
    deaths = obs.obs_data_get_int(settings, "deaths")
    stock = obs.obs_data_get_int(settings, "stock")
    meters_per_death = obs.obs_data_get_int(settings, "meters_per_death")
    source_name = obs.obs_data_get_string(settings, "source_name")
    format_text = obs.obs_data_get_string(settings, "format_text")
    file_path = obs.obs_data_get_string(settings, "file_path")
    update_source()
end

function script_save(settings)
    obs.obs_data_set_int(settings, "deaths", deaths)
    obs.obs_data_set_int(settings, "stock", stock)

    local inc_array = obs.obs_hotkey_save(hotkey_inc)
    obs.obs_data_set_array(settings, "hotkey_inc", inc_array)
    obs.obs_data_array_release(inc_array)

    local dec_array = obs.obs_hotkey_save(hotkey_dec)
    obs.obs_data_set_array(settings, "hotkey_dec", dec_array)
    obs.obs_data_array_release(dec_array)
end

function script_load(settings)
    deaths = obs.obs_data_get_int(settings, "deaths")
    stock = obs.obs_data_get_int(settings, "stock")
    meters_per_death = obs.obs_data_get_int(settings, "meters_per_death")
    source_name = obs.obs_data_get_string(settings, "source_name")
    format_text = obs.obs_data_get_string(settings, "format_text")
    file_path = obs.obs_data_get_string(settings, "file_path")

    hotkey_inc = obs.obs_hotkey_register_frontend("apex_death_inc", "Apexデス +1", on_inc)
    local inc_array = obs.obs_data_get_array(settings, "hotkey_inc")
    obs.obs_hotkey_load(hotkey_inc, inc_array)
    obs.obs_data_array_release(inc_array)

    hotkey_dec = obs.obs_hotkey_register_frontend("apex_death_dec", "Apexデス -1", on_dec)
    local dec_array = obs.obs_data_get_array(settings, "hotkey_dec")
    obs.obs_hotkey_load(hotkey_dec, dec_array)
    obs.obs_data_array_release(dec_array)

    update_source()
end
