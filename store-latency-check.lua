-- Run after loading Claris Growblox Autofarm. This checker never sends BuyItem.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local env = getgenv and getgenv() or _G
local previous = env.ClarisGrowbloxLatencyProbe
if type(previous) == "table" and type(previous.close) == "function" then pcall(previous.close) end

local parent = player:WaitForChild("PlayerGui", 10)
assert(parent, "PlayerGui is unavailable. Run this checker after joining a world.")
local old = parent:FindFirstChild("ClarisStoreLatencyCheck")
if old then old:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name = "ClarisStoreLatencyCheck"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10000
gui.Parent = parent
local state = {cancelled = false, running = false, lines = {}, samples = 0}
env.ClarisGrowbloxLatencyProbe = state

local frame = Instance.new("Frame", gui)
frame.AnchorPoint = Vector2.new(0.5, 0.5)
frame.Position = UDim2.fromScale(0.5, 0.5)
frame.Size = UDim2.fromScale(0.92, 0.84)
frame.BackgroundColor3 = Color3.fromRGB(24, 27, 35)
frame.BorderSizePixel = 0
local limit = Instance.new("UISizeConstraint", frame)
limit.MaxSize = Vector2.new(440, 440)
local corner = Instance.new("UICorner", frame)
corner.CornerRadius = UDim.new(0, 10)
local function label(text, y, height, size)
    local item = Instance.new("TextLabel", frame)
    item.Position = UDim2.fromOffset(12, y)
    item.Size = UDim2.new(1, -24, 0, height)
    item.BackgroundTransparency = 1
    item.TextColor3 = Color3.fromRGB(236, 240, 248)
    item.Font = Enum.Font.SourceSans
    item.TextSize = size
    item.TextWrapped = true
    item.Text = text
    return item
end
label("Claris Store latency check", 8, 28, 20)
label("Read-only balance queries; no gems spent. For purchase timing, buy 1 spray through normal Auto Buy, then show its reply below.", 38, 48, 14)
local scroll = Instance.new("ScrollingFrame", frame)
scroll.Position = UDim2.fromOffset(12, 92)
scroll.Size = UDim2.new(1, -24, 1, -198)
scroll.BackgroundColor3 = Color3.fromRGB(16, 19, 25)
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 6
scroll.CanvasSize = UDim2.new()
local output = Instance.new("TextBox", scroll)
output.Position = UDim2.fromOffset(6, 4)
output.Size = UDim2.new(1, -18, 0, 24)
output.BackgroundTransparency = 1
output.TextColor3 = Color3.fromRGB(225, 233, 244)
output.Font = Enum.Font.Code
output.TextSize = 14
output.TextXAlignment = Enum.TextXAlignment.Left
output.TextYAlignment = Enum.TextYAlignment.Top
output.TextWrapped = true
output.MultiLine = true
output.ClearTextOnFocus = false
output.TextEditable = false
local function button(text, right, y)
    local item = Instance.new("TextButton", frame)
    item.Position = UDim2.new(right and 0.5 or 0, right and 6 or 12, 1, y)
    item.Size = UDim2.new(0.5, -18, 0, 34)
    item.BackgroundColor3 = Color3.fromRGB(45, 83, 130)
    item.TextColor3 = Color3.new(1, 1, 1)
    item.Font = Enum.Font.SourceSans
    item.TextSize = 16
    item.TextWrapped = true
    item.Text = text
    return item
end
local run = button("Run 10 read-only samples", false, -88)
local last = button("Show last BuyItem", true, -88)
local copy = button("Copy report", false, -46)
local close = button("Close", true, -46)
local function cancelled()
    return state.cancelled or env.ClarisGrowbloxLatencyProbe ~= state
end
local function resizeOutput()
    if cancelled() or not gui.Parent then return end
    pcall(function()
        local height = math.max(24, output.TextBounds.Y + 16)
        if output.Size.Y.Offset ~= height then output.Size = UDim2.new(1, -18, 0, height) end
        if scroll.CanvasSize.Y.Offset ~= height + 8 then scroll.CanvasSize = UDim2.fromOffset(0, height + 8) end
        scroll.CanvasPosition = Vector2.new(0, math.max(0, height + 8 - scroll.AbsoluteSize.Y))
    end)
end
local function render()
    if cancelled() or not gui.Parent then return end
    pcall(function() output.Text = table.concat(state.lines, "\n") end)
    resizeOutput()
end
output:GetPropertyChangedSignal("TextBounds"):Connect(resizeOutput)
local function note(text)
    state.lines[#state.lines + 1] = tostring(text)
    render()
end
local function reset(title)
    state.lines = {"Claris Store latency check", os.date("%Y-%m-%d %H:%M:%S"), title, ""}
    render()
end
local function appStore()
    local app = env.ClarisGrowbloxApp
    assert(type(app) == "table" and app.alive and app.userId == player.UserId,
        "Load Claris Growblox Autofarm for this account first.")
    assert(type(app.store) == "table", "Claris Store controls are unavailable.")
    return app, app.store
end
local function milliseconds(value)
    return type(value) == "number" and string.format("%.1f ms", value) or "not available"
end
function state.close()
    state.cancelled = true -- Stop future samples; the API owns any in-flight request.
    if env.ClarisGrowbloxLatencyProbe == state then env.ClarisGrowbloxLatencyProbe = nil end
    gui:Destroy()
end
close.Activated:Connect(state.close)
copy.Activated:Connect(function()
    local clipboard = setclipboard or toclipboard
    if type(clipboard) ~= "function" then copy.Text = "Clipboard unavailable"; return end
    local ok = pcall(clipboard, table.concat(state.lines, "\n"))
    copy.Text = ok and "Copied!" or "Copy failed"
end)
last.Activated:Connect(function()
    if state.running then return end
    reset("Last Auto Buy purchase reply")
    local ok, issue = pcall(function()
        local _, api = appStore()
        local timing = api.lastTiming
        assert(type(timing) == "table", "No timed purchase recorded. Load the latest Autofarm, then buy 1 spray through Auto Buy.")
        note("Item: " .. tostring(timing.key))
        note("Reply outcome: " .. tostring(timing.outcome))
        note("Server reply time: " .. milliseconds(timing.ms))
        note("Buyer wait: " .. milliseconds(timing.observedMs))
        note("Delivery confirmed by Auto Buy: " .. (timing.confirmed and "yes" or "no"))
        note("")
        note("Server reply time includes the network and server processing. Buyer wait also includes local scheduling. This button sends no request.")
    end)
    if not ok then note(tostring(issue)) end
end)
run.Activated:Connect(function()
    if state.running then return end
    state.running, state.samples = true, 0
    run.Text = "Reading..."
    reset("GetGems server reply times (read-only)")
    task.spawn(function()
        local api, beforeSamples
        local ok, result = pcall(function()
            local app
            app, api = appStore()
            assert(type(api.measureLatency) == "function", "Load the latest Claris Autofarm; latency measurement is unavailable in this version.")
            beforeSamples = api.latencySamples
            return api.measureLatency(10, function(ms, index)
                state.samples = state.samples + 1
                if not cancelled() then run.Text = "Reading " .. tostring(index or state.samples) .. "/10..." end
                note("Sample " .. tostring(index or state.samples) .. ": " .. milliseconds(ms))
            end, cancelled)
        end)
        state.running = false
        if cancelled() then return end
        run.Text = "Run 10 read-only samples"
        note("")
        if ok and type(result) == "table" then
            note(tostring(result.count or 0) .. " replies" .. (result.cancelled and " (stopped)" or ""))
            note("Min: " .. milliseconds(result.min) .. " | Median: " .. milliseconds(result.median))
            note("Mean: " .. milliseconds(result.mean) .. " | P95: " .. milliseconds(result.p95))
            note("Max: " .. milliseconds(result.max))
        else
            note("Check stopped: " .. tostring(result))
            local partial = api and api.latencySamples
            if state.samples == 0 and type(partial) == "table" and partial ~= beforeSamples then
                for index, ms in ipairs(partial) do note("Sample " .. index .. ": " .. milliseconds(ms)) end
            end
        end
        note("")
        note("These timings are balance queries. Calendar acceptance needs a real BuyItem reply. Use normal Auto Buy for 1 spray, then Show last BuyItem.")
    end)
end)
reset("Ready. Stop farming and turn Auto Buy off before sampling.")
note("Close stops future samples after the current request settles; it does not cancel a request already sent.")