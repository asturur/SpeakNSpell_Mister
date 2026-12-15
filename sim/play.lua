-- MAME snspellit bridge. Each command is a matrix position (row*5 + column).
-- The host writes commands in a private working directory in press order.
local machine = manager.machine
local input = assert(io.open("keys", "r"))
local position = 0
local active, last
local frame, next_press = 0, 60

-- MAME 0.288 has global named outputs. Newer builds scope them to devices.
local function output(name)
    local display = machine.devices[":display"]
    if display.output then
        local proxy = display:output(name)
        return function() return proxy.value end
    end
    return function() return machine.output:get_value(name) end
end

local grids = {}
for i = 0, 8 do
    local digit = output("digit" .. i)
    local point = output(i .. ".14")
    local tail = output(i .. ".15")
    grids[i+1] = function()
        local mask = digit() | ((point() & 1) << 14) | ((tail() & 1) << 15)
        return string.format("%04x", mask)
    end
end

-- Keep the subscription alive. Allow the initial spoken prompt to finish,
-- then hold each key through several scans and release between letters.
panel_subscription = emu.add_machine_frame_notifier(function()
    frame = frame + 1
    if active and frame == next_press - 5 then
        active:clear_value()
        active = nil
    end
    if frame >= next_press then
        input:seek("set", position)
        local line = input:read("l")
        if line then
            position = input:seek()
            local key = assert(tonumber(line))
            active = machine.ioport.ports[":IN." .. (key // 5)]:field(1 << (key % 5))
            active:set_value(1)
            next_press = frame + 11
        end
    end
    local state = {}
    for i, read in ipairs(grids) do state[i] = read() end
    local message = table.concat(state)
    if message ~= last then
        io.stdout:write("VFD ", message, "\n")
        io.stdout:flush()
        last = message
    end
end)
