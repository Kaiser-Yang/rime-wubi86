-- Keep untranslated ASCII fragments out of punctuation and dictionary translation.
local function raw_ascii(segmentation, env)
    local marker = env.engine.context:get_property('_raw_ascii_input')
    local raw_start, prefix = marker:match('^(%d+):(.*)$')
    local input = segmentation.input
    if not raw_start or #input <= #prefix or input:sub(1, #prefix) ~= prefix then
        return true
    end
    local start = segmentation:get_current_start_position()
    if start < tonumber(raw_start) or start >= #input then return true end
    local segment = Segment(start, #input)
    segment.tags = Set({ 'raw_ascii' })
    segmentation:add_segment(segment)
    return false
end

return raw_ascii
