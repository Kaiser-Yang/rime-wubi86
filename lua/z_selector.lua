-- NOTE: Place this before the speller to avoid z is accepted by the history

local chinese_history = require('chinese_history')

local reject = 0
local accept = 1
local pass_to_next = 2

local is_desktop = true
local punctuation_to_commit = {
    [44] = '，',
    [46] = '。',
    [63] = '？',
    [58] = '：',
    [59] = '；',
    [40] = '（',
    [41] = '）',
    [33] = '！',
    [92] = '、',
}

-- date and dati support [+]/-[digits] after special function keys to get relative time/date
-- e.g.
--  date[f]1 and fdate1d means one day later than current date
--  date[f]-1 means one day earlier than current date
--  dati[f]1 means one month later than current datetime
--  dati[f]-1 means one year later than current datetime
SpecialFunctionToKey = {
    time = 'timef?', -- HH:mm:ss
    date = 'datef?', -- yyyy-MM-dd
    dati = 'datif?', -- yyyy-MM-dd HH:mm:ss
}

local function z_selector(key_event, env)
    local context = env.engine.context
    local input = context.input
    local marker = context:get_property('_raw_ascii_input')
    local _, prefix = marker:match('^(%d+):(.*)$')
    if prefix and (#input <= #prefix or input:sub(1, #prefix) ~= prefix) then
        context:set_property('_raw_ascii_input', '')
        prefix = nil
    end
    if key_event:release() or key_event:ctrl() or key_event:alt() then return pass_to_next end
    if key_event.keycode <= 32 or key_event.keycode >= 127 then return pass_to_next end
    local key_text = string.char(key_event.keycode)
    local is_number = key_event.keycode >= 48 and key_event.keycode <= 57
    local is_minus = key_event.keycode == 45
    local is_plus = key_event.keycode == 43
    if (input == '.' or input == ':') and (is_number or input == key_text) then
        local segment = context.composition:toSegmentation():get_at(0)
        if segment and segment:has_tag('punct_number') then
            -- Repeating the separator should use Rime's original punctuation binding.
            if input == key_text then return pass_to_next end
            -- The speller precedes the punctuator, so commit numeric continuation here.
            env.engine:commit_text(input .. key_text)
            context:clear()
            return accept
        end
    end
    local no_input = not input or #input == 0
    if no_input and (is_number or is_minus or is_plus) then
        env.engine:commit_text(key_text)
        return accept
    end
    if no_input then return pass_to_next end
    if is_number or is_minus or is_plus then
        for _, key in pairs(SpecialFunctionToKey) do
            if input:match('^' .. key) then
                -- This if means we can select by numbers after inputting a non-capital letter
                if #input > #key and input:sub(#input, #input):match('[a-y]') then break end
                context:push_input(key_text)
                return accept
            end
        end
    end
    local composition = context.composition:back()
    local candidate_count = 0
    if context:has_menu() and composition and composition.menu then
        -- Load enough lazy candidates to distinguish one candidate from multiple.
        composition.menu:prepare(2)
        candidate_count = composition.menu:candidate_count()
    end
    local punctuation = punctuation_to_commit[key_event.keycode]
    if
        punctuation
        and candidate_count > 0
        and (key_event.keycode ~= 59 or not is_desktop or candidate_count == 1)
    then
        local candidate = composition.menu:get_candidate_at(0)
        env.engine:commit_text(candidate.text .. punctuation)
        -- Direct commits bypass the context's commit notifier.
        chinese_history.record(context, candidate)
        context:clear()
        return accept
    end
    local dest = 9999
    local page_size = env.engine.schema.page_size
    if is_number then
        if not is_desktop then
            context:push_input(key_text)
            return accept
        end
        dest = key_event.keycode - 48
        if dest == 0 then dest = 10 end -- 0 for select the 10-th item
    elseif key_event.keycode == 122 and not input:match('^z') then
        -- We use 'z' to select the third item
        dest = 3
    elseif
        (key_event.keycode == 59 and is_desktop or key_event.keycode == 47 and not is_desktop)
        and not input:match('^z')
    then
        -- On desktop, we use ';' to select the second item;
        -- On phone, we use '/' to select the second item;
        dest = 2
    end
    if
        candidate_count > 0
        and dest <= page_size
        and math.floor(composition.selected_index / page_size) * page_size + dest - 1
            < candidate_count
    then
        context:select(composition.selected_index + dest - 1)
        return accept
    end
    -- Punctuation not handled by commit or selection keeps the input fragment literal.
    if key_text:match('%p') and not prefix then
        local start = composition and composition.start or 0
        context:set_property('_raw_ascii_input', start .. ':' .. input)
    end
    context:push_input(key_text)
    return accept
end
return z_selector
