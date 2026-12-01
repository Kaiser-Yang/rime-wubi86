-- Keep recent dictionary commits independently of Rime's mixed commit history.
local property = 'last_chinese_commit'
local size_property = 'chinese_history_size'
local dictionary_types = {
    table = true,
    user_table = true,
    phrase = true,
    user_phrase = true,
    completion = true,
    reverse_lookup = true,
    chinese_history = true,
}

local function history_property(index)
    if index == 1 then return property end
    return property .. '_' .. index
end

local function dictionary_text(candidate)
    if not candidate then return end
    local genuine = candidate
    while genuine:get_dynamic_type() == 'Shadow' or genuine:get_dynamic_type() == 'Uniquified' do
        genuine = genuine:get_genuine()
    end
    if dictionary_types[genuine.type] then return candidate.text end
end

local function push(context, text)
    local size = tonumber(context:get_property(size_property)) or 1
    local texts = { text }
    for index = 1, size do
        local previous = context:get_property(history_property(index))
        if previous ~= '' and previous ~= text and #texts < size then
            texts[#texts + 1] = previous
        end
    end
    for index = 1, size do
        context:set_property(history_property(index), texts[index] or '')
    end
end

local function record(context, candidate)
    local text = dictionary_text(candidate)
    if text then push(context, text) end
end

local function init(env)
    local config = env.engine.schema.config
    env.input = config:get_string('history/input') or 'z'
    env.tag = config:get_string('history/tag') or 'abc'
    env.quality = config:get_double('history/initial_quality') or 1
    env.size = math.max(1, config:get_int('history/size') or 1)
    local context = env.engine.context
    local previous_size = tonumber(context:get_property(size_property)) or 1
    context:set_property(size_property, tostring(env.size))
    for index = env.size + 1, previous_size do
        context:set_property(history_property(index), '')
    end
    env.commit_connection = env.engine.context.commit_notifier:connect(function(context)
        local texts = {}
        for _, segment in ipairs(context.composition:toSegmentation():get_segments()) do
            local text = dictionary_text(segment:get_selected_candidate())
            if text then texts[#texts + 1] = text end
        end
        if #texts > 0 then push(context, table.concat(texts)) end
    end)
end

local function fini(env)
    env.commit_connection:disconnect()
end

local function translate(input, segment, env)
    if input ~= env.input or not segment:has_tag(env.tag) then return end
    for index = 1, env.size do
        local text = env.engine.context:get_property(history_property(index))
        if text == '' then break end
        local candidate = Candidate('chinese_history', segment.start, segment._end, text, '')
        candidate.quality = env.quality
        yield(candidate)
    end
end

return { init = init, fini = fini, func = translate, record = record }
