loadstring([==[
-- DKs Project Wheelie Fishing Macro (Luau port)
-- F6 auto | F7 single | F8 stop | F9 reverse | F10 quit
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local VIM = game:GetService("VirtualInputManager")

local CFG = { cast = 0.82, rest = 4.5, lead = 0.145, bite = 45, debug = false }
local env = getgenv and getgenv() or _G
if env.DKsFishStop then env.DKsFishStop() end

local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
local alive, run, held, holdRight = true, 0, false, true
local casts, caught, misses, skipped = 0, 0, 0, 0
local conns = {}

local Http = game:GetService("HttpService")
local rods = { { "Auto (all rods)", 0, 0 }, { "Starter Rod", 0, 0 }, { "Everglades Rod", 15, 15 },
	{ "Coastal Pro Rod", 30, 30 }, { "Tarpon Series Rod", 45, 50 }, { "Sunsalt Elite Rod", 60, 75 } }
local rodIndex = 1
local tiers = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Unknown" }
local palette = { Common = 0xAEBED4, Uncommon = 0x50DF99, Rare = 0x4595FF, Epic = 0xB282FF,
	Legendary = 0xFFBD54, Mythic = 0xFF657D, Unknown = 0x7A90B0 }
local keep, totals = {}, {}
for _, t in ipairs(tiers) do keep[t], totals[t] = true, 0 end
local hook = ""

local function hex(n) return Color3.fromRGB(math.floor(n / 65536), math.floor(n / 256) % 256, n % 256) end
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "DKsFishing", false, 999
gui.Parent = (gethui and gethui()) or pg
local frame = Instance.new("Frame", gui)
frame.Size, frame.Position = UDim2.fromOffset(340, 300), UDim2.fromOffset(8, 40)
frame.BackgroundColor3, frame.Active = hex(0x10131C), true
pcall(function() frame.Draggable = true end)
Instance.new("UIScale", frame).Scale = math.min(1, workspace.CurrentCamera.ViewportSize.Y / 420)

local pages = {}
local function page(name)
	local p = Instance.new("Frame", frame)
	p.Size, p.BackgroundTransparency, p.Visible = UDim2.fromScale(1, 1), 1, false
	pages[name] = p
	return p
end
local function show(name)
	for n, p in pairs(pages) do p.Visible = n == name end
end
local function make(class, parent, text, x, y, w, h, colour)
	local o = Instance.new(class, parent)
	o.Position, o.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	o.Font, o.TextSize, o.Text, o.TextWrapped = Enum.Font.GothamBold, 12, text, true
	o.TextColor3 = hex(colour or 0xF2F5FF)
	return o
end
local function label(parent, text, x, y, w, h, colour)
	local o = make("TextLabel", parent, text, x, y, w, h, colour)
	o.BackgroundTransparency = 1
	return o
end
local function button(parent, text, x, y, w, fn, bg)
	local b = make("TextButton", parent, text, x, y, w, 30)
	b.BackgroundColor3 = hex(bg or 0x333A49)
	b.MouseButton1Click:Connect(function() fn(b) end)
	return b
end

local main, settings, filters, alerts = page("main"), page("settings"), page("filters"), page("alerts")
label(main, "DKs Project Wheelie Fishing Macro\nUltra Bee 3.0", 8, 8, 324, 42, 0xF5CB7E)
local status = label(main, "Ready to fish", 8, 56, 324, 24)
local counts = label(main, "", 8, 82, 324, 20, 0xADB5C7)
local filterLine = label(main, "All rarities", 8, 104, 324, 20, 0xF5CB7E)
local catchLine = label(main, "No catches yet", 8, 126, 324, 20, 0xADB5C7)
local rodLine = label(main, rods[1][1], 8, 232, 324, 20)
label(main, "F6 Start  F7 Single  F8 Stop  F9 Reverse  F10 Quit", 8, 256, 324, 36, 0xBBC1D2)
local function say(t)
	status.Text = t
	counts.Text = casts .. " casts  /  " .. caught .. " caught  /  " .. misses .. " missed  /  " .. skipped .. " skipped"
end

local casting, rod = false, nil
local function equipRod()
	local player = Players.LocalPlayer
	local char = player.Character
	if not char then return end
	local tool = char:FindFirstChildOfClass("Tool")
	if tool then return tool end
	for _, t in ipairs(player.Backpack:GetChildren()) do
		if t:IsA("Tool") and t.Name:lower():find("rod") then
			char:FindFirstChildOfClass("Humanoid"):EquipTool(t)
			task.wait(0.5)
			return t
		end
	end
end

local function try(fn)
	local ok, err = pcall(fn)
	if not ok then warn("DKs input: " .. tostring(err)) end
end

local function press(want)
	if want == held then return end
	held = want
	local size = workspace.CurrentCamera.ViewportSize
	local x, y = size.X / 2, size.Y / 2
	try(function() VIM:SendMouseButtonEvent(x, y, 0, want, game, 0) end)
	if casting then try(function() VIM:SendTouchEvent(1, want and 0 or 2, x, y) end) end
	if want and casting then
		rod = equipRod()
		if rod then try(function() rod:Activate() end) end
	elseif not want and rod then
		try(function() rod:Deactivate() end)
		rod = nil
	end
end

local function shown(o)
	while o and o ~= pg do
		if o:IsA("GuiObject") and not o.Visible then return false end
		if o:IsA("ScreenGui") and not o.Enabled then return false end
		o = o.Parent
	end
	return o == pg
end

local function centre(o) return o.AbsolutePosition.X + o.AbsoluteSize.X / 2 end

local hookState
local function post(title, body, colour)
	local send = request or http_request or (syn and syn.request)
	if hook == "" or not send then
		if hookState then hookState.Text = send and "Link a webhook first." or "Executor cannot send requests." end
		return
	end
	task.spawn(function()
		local ok, res = pcall(send, { Url = hook, Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = Http:JSONEncode({ allowed_mentions = { parse = {} },
				embeds = { { title = title, description = body, color = colour } } }) })
		local code = ok and res and res.StatusCode or 0
		hookState.Text = (code >= 200 and code < 300) and "Delivered to Discord." or "Could not send. Check the URL."
	end)
end

local function filtering()
	local n = 0
	for i = 1, 6 do if keep[tiers[i]] then n = n + 1 end end
	return n
end

-- the "CLICK" bite prompt
local function drawn(o)
	if o:IsA("TextLabel") or o:IsA("TextButton") then
		if o.TextTransparency > 0.9 and o.BackgroundTransparency > 0.9 then return false end
	elseif o.ImageTransparency > 0.9 then return false end
	while o and (o:IsA("GuiBase2d") or o:IsA("Folder")) do
		if o:IsA("GuiObject") and not o.Visible then return false end
		if o:IsA("LayerCollector") and not o.Enabled then return false end
		o = o.Parent
	end
	return true
end
-- the game's own fishing screen
local function up(...)
	local o = pg:FindFirstChild("FishingHUD")
	for _, name in ipairs({ "Root", ... }) do o = o and o:FindFirstChild(name) end
	return o and shown(o) and o or nil
end
local function findReel()
	local body = up("Fight", "Body")
	if not body then return end
	local c = { fish = body:FindFirstChild("Fish"), bar = body:FindFirstChild("ZoneFill"),
		left = body:FindFirstChild("TrackL"), right = body:FindFirstChild("TrackR") }
	if c.fish and c.bar and c.left and c.right and shown(c.fish) and shown(c.bar) then return c end
end
local function readTier()
	local label = up("Fight", "Body", "Header", "RarityStroke", "Rarity")
	local word = label and label.Text:match("%a+")
	word = word and word:sub(1, 1):upper() .. word:sub(2):lower()
	return word and palette[word] and word or "Unknown"
end

local function key()
	VIM:SendKeyEvent(true, Enum.KeyCode.One, false, game)
	task.wait(0.05)
	VIM:SendKeyEvent(false, Enum.KeyCode.One, false, game)
end
local function tapSlot()
	local o = pg:FindFirstChild("Toolbox")
	for _, name in ipairs({ "Interface", "Hotbar", "Slot1", "Button" }) do o = o and o:FindFirstChild(name) end
	if not o then return end
	local at = o.AbsolutePosition + o.AbsoluteSize / 2 + game:GetService("GuiService"):GetGuiInset()
	VIM:SendMouseButtonEvent(at.X, at.Y, 0, true, game, 0)
	task.wait(0.05)
	VIM:SendMouseButtonEvent(at.X, at.Y, 0, false, game, 0)
end
-- put the rod (slot 1) away and take it out again
local function retract(id)
	press(false)
	local toggle = key
	toggle()
	task.wait(1.2)
	if run == id and up("Fight", "Body") then
		toggle = tapSlot
		toggle()
		task.wait(1.2)
	end
	if run == id then toggle() end
end

local function read(c)
	local x = c.left.AbsolutePosition.X
	local w = c.right.AbsolutePosition.X + c.right.AbsoluteSize.X - x
	return (centre(c.fish) - x) / w * 640, (centre(c.bar) - x) / w * 640, c.bar.AbsoluteSize.X / w * 640
end

local function reel(c, id)
	local oldFish, oldBar = read(c)
	local bv, fv, start = 0, 0, os.clock()
	local moved = start
	say("Reeling")
	while run == id and os.clock() - start < 40 do
		local dt = math.clamp(RunService.Heartbeat:Wait(), 0.009, 0.1)
		if run ~= id or not (shown(c.fish) and shown(c.bar)) then break end
		local fish, bar, span = read(c)
		if math.abs(fish - oldFish) > 0.3 or math.abs(bar - oldBar) > 0.3 then moved = os.clock() end
		if os.clock() - moved > 2.5 or not drawn(c.fish) then break end
		bv = bv + dt / (0.020 + dt) * ((bar - oldBar) / dt - bv)
		fv = fv + dt / (0.044 + dt) * (math.clamp((fish - oldFish) / dt, -550, 550) - fv)
		local margin = math.min(span / 2 + 44, 320)
		local target = math.clamp(fish + math.clamp(CFG.lead * fv, -60, 60), margin, 640 - margin)
		local rel = bv - 0.5 * fv
		local brake = math.clamp(rel * math.abs(rel) / 5100, -135, 135)
		local delta = target - bar - (0.098 + 0.012 * rods[rodIndex][3] / 100) * bv - brake
		if math.abs(delta) > math.max(3, span / 36) then
			press((delta > 0) == holdRight)
		end
		oldFish, oldBar = fish, bar
	end
	press(false)
end

local function stop(msg)
	run = run + 1
	press(false)
	say(msg or "Stopped")
end

local function start(auto)
	stop("Starting in 3s: aim at water")
	local id = run
	task.spawn(function()
		task.wait(3)
		local function cycle()
			casts = casts + 1
			say("Casting")
			equipRod()
			if run ~= id then return end
			casting = true
			press(true)
			task.wait(CFG.cast)
			if run ~= id then return end
			press(false)
			casting = false
			say("Waiting for bite")
			local limit, found = os.clock() + math.max(18, CFG.bite * (1 - rods[rodIndex][2] / 100)), nil
			local tapped = 0
			while run == id and not found and os.clock() < limit do
				RunService.Heartbeat:Wait()
				if run ~= id then return end
				found = findReel()
				if not found and up("Bite", "Body") and os.clock() - tapped > 0.35 then
					say("Bite! Tapping")
					casting = true
					press(true)
					task.wait(0.07)
					press(false)
					casting = false
					tapped = os.clock()
					limit = tapped + 8
				end
			end
			if run ~= id then return end
			if not found then
				misses = misses + 1
				return
			end
			task.wait(0.15)
			local tier = readTier()
			if filtering() < 6 and (tier == "Unknown" or not keep[tier]) then
				skipped = skipped + 1
				say("Skipping " .. tier)
				retract(id)
				return
			end
			reel(found, id)
			local card, wait = nil, os.clock() + 3
			while run == id and not card and os.clock() < wait do
				task.wait(0.1)
				card = up("Catch", "Body")
			end
			if run ~= id then return end
			if card then
				caught = caught + 1
				totals[tier] = totals[tier] + 1
				local name = card:FindFirstChild("TextLabel")
				catchLine.Text = tier .. ": " .. (name and name.Text or "fish")
				post(tier .. " fish caught", "This session: " .. totals[tier] .. " " .. tier .. " | " .. caught .. " total", palette[tier])
			else
				misses = misses + 1
			end
		end
		while run == id do
			local ok, err = pcall(cycle)
			if not ok then
				warn("DKs loop: " .. tostring(err))
				casting = false
				press(false)
			end
			if run ~= id then return end
			if not auto then return stop("Done") end
			say("Recasting")
			task.wait(CFG.rest)
		end
	end)
end

local dir
local function reverse()
	holdRight = not holdRight
	dir.Text = holdRight and "Hold moves right   F9" or "Hold moves left   F9"
end
local function quit()
	stop()
	alive = false
	for _, c in ipairs(conns) do c:Disconnect() end
	gui:Destroy()
end
env.DKsFishStop = function() if alive then quit() end end

-- main tiles
button(main, "START", 8, 154, 104, function() start(true) end, 0x966316)
button(main, "SINGLE", 118, 154, 104, function() start(false) end)
button(main, "STOP", 228, 154, 104, function() stop() end)
button(main, "FILTER", 8, 192, 104, function() show("filters") end)
button(main, "ALERTS", 118, 192, 104, function() show("alerts") end)
button(main, "SETTINGS", 228, 192, 104, function() show("settings") end)

-- settings
button(settings, rods[1][1], 8, 8, 324, function(b)
	rodIndex = rodIndex % #rods + 1
	b.Text, rodLine.Text = rods[rodIndex][1], rods[rodIndex][1]
end)
local refresh = {}
local function stepper(name, y, key, step, lo, hi, scale, unit)
	local l = label(settings, "", 52, y, 236, 30)
	local function draw() l.Text = name .. ": " .. math.floor(CFG[key] * scale * 10 + 0.5) / 10 .. unit end
	local function bump(d) CFG[key] = math.clamp(CFG[key] + d, lo, hi) draw() end
	button(settings, "-", 8, y, 40, function() bump(-step) end)
	button(settings, "+", 292, y, 40, function() bump(step) end)
	table.insert(refresh, draw)
	draw()
end
stepper("Cast duration", 48, "cast", 0.02, 0.3, 1.6, 1000, " ms")
stepper("Recast delay", 86, "rest", 0.5, 1.5, 10, 1, " s")
stepper("Fish prediction", 124, "lead", 0.005, 0, 0.22, 1000, " ms")
dir = button(settings, "Hold moves right   F9", 8, 170, 324, reverse)
button(settings, "Reset settings", 8, 208, 324, function()
	CFG.cast, CFG.rest, CFG.lead = 0.82, 4.5, 0.145
	for _, f in ipairs(refresh) do f() end
	if not holdRight then reverse() end
end)
button(settings, "Done", 8, 258, 324, function() show("main") end, 0x966316)

-- fish filter
label(filters, "Which fish should I reel in? Others are skipped by re-equipping the rod.", 8, 6, 324, 34)
local ticks = {}
local function drawFilter()
	for t, b in pairs(ticks) do b.Text = (keep[t] and "[x] " or "[  ] ") .. t end
	local n = filtering()
	filterLine.Text = n == 6 and "All rarities" or n .. " of 6 rarities"
end
for i = 1, 6 do
	local t = tiers[i]
	ticks[t] = button(filters, t, 8, 10 + i * 34, 324, function() keep[t] = not keep[t] drawFilter() end)
	ticks[t].TextColor3 = hex(palette[t])
end
local function preset(all)
	for _, t in ipairs(tiers) do keep[t] = all or t == "Rare" or t == "Legendary" end
	drawFilter()
end
button(filters, "All", 8, 258, 80, function() preset(true) end)
button(filters, "Rare + Legendary", 94, 258, 150, function() preset(false) end)
button(filters, "Done", 250, 258, 82, function() show("main") end, 0x966316)
drawFilter()

-- catch alerts
label(alerts, "Catch alerts\nDiscord webhook URL (this session only)", 8, 8, 324, 36)
local box = make("TextBox", alerts, "", 8, 50, 324, 30)
box.PlaceholderText, box.ClearTextOnFocus, box.BackgroundColor3 = "Paste webhook URL", false, hex(0x333A49)
hookState = label(alerts, "Offline.", 8, 122, 324, 30, 0xADB5C7)
button(alerts, "Link", 8, 86, 104, function()
	local url = box.Text:match("^%s*(.-)%s*$")
	if url:match("^https://discord%.com/api/webhooks/%d+/[%w%._%-]+$") then
		hook, box.Text, hookState.Text = url, "", "Linked."
	else
		hookState.Text = "That is not a Discord webhook URL."
	end
end)
button(alerts, "Send test", 118, 86, 104, function() post("Test alert", "Catch alerts are connected.", 0x1181FA) end)
button(alerts, "Disconnect", 228, 86, 104, function() hook, hookState.Text = "", "Offline." end)
local sheet = label(alerts, "", 8, 154, 324, 96)
button(alerts, "Back to dashboard", 8, 258, 324, function() show("main") end, 0x966316)
table.insert(conns, RunService.Heartbeat:Connect(function()
	if not alerts.Visible then return end
	local text = "SESSION TOTALS"
	for _, t in ipairs(tiers) do text = text .. "\n" .. t .. "   " .. totals[t] end
	sheet.Text = text
end))
show("main")

table.insert(conns, UIS.InputBegan:Connect(function(input)
	if UIS:GetFocusedTextBox() then return end
	local k = input.KeyCode
	if k == Enum.KeyCode.F6 then start(true)
	elseif k == Enum.KeyCode.F7 then start(false)
	elseif k == Enum.KeyCode.F8 then stop()
	elseif k == Enum.KeyCode.F9 then reverse()
	elseif k == Enum.KeyCode.F10 then quit() end
end))
say("Ready")
]==])()
