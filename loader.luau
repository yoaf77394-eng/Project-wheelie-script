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
frame.Size, frame.Position = UDim2.fromOffset(340, 366), UDim2.fromOffset(8, 4)
frame.BackgroundColor3, frame.Active = hex(0x1C1C1E), true
frame.BorderSizePixel, frame.ClipsDescendants = 0, true
local TS = game:GetService("TweenService")
local function tween(o, props, t)
	TS:Create(o, TweenInfo.new(t or 0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props):Play()
end
local function round(o, r)
	Instance.new("UICorner", o).CornerRadius = UDim.new(0, r)
end
round(frame, 20)
local stroke = Instance.new("UIStroke", frame)
stroke.Color, stroke.Transparency = hex(0x545458), 0.4
pcall(function() frame.Draggable = true end)
local uiScale = Instance.new("UIScale", frame)
local base = math.min(1, (workspace.CurrentCamera.ViewportSize.Y - 70) / 366)
uiScale.Scale = base * 0.85
tween(uiScale, { Scale = base }, 0.45)

local pages = {}
local function page(name)
	local p = Instance.new("Frame", frame)
	p.Size, p.BackgroundTransparency, p.Visible = UDim2.fromScale(1, 1), 1, false
	pages[name] = p
	return p
end
local current = "main"
local function show(name)
	current = name
	for n, p in pairs(pages) do p.Visible = n == name end
	pages[name].Position = UDim2.fromOffset(45, 30)
	tween(pages[name], { Position = UDim2.fromOffset(0, 30) }, 0.4)
end
local function make(class, parent, text, x, y, w, h, colour)
	local o = Instance.new(class, parent)
	o.Position, o.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	o.Font, o.TextSize, o.Text, o.TextWrapped = Enum.Font.GothamMedium, 13, text, true
	o.BorderSizePixel = 0
	if class ~= "TextLabel" then round(o, 10) end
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
	b.BackgroundColor3, b.AutoButtonColor = hex(bg or 0x2C2C2E), false
	local function touch(input, alpha)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
			tween(b, { BackgroundTransparency = alpha }, 0.18)
		end
	end
	b.InputBegan:Connect(function(input) touch(input, 0.45) end)
	b.InputEnded:Connect(function(input) touch(input, 0) end)
	b.MouseButton1Click:Connect(function() fn(b) end)
	return b
end

local main, settings, filters, alerts = page("main"), page("settings"), page("filters"), page("alerts")
label(main, "Fishing Script Project Wheelie\nBy Lumpk8", 8, 8, 324, 42, 0xFFFFFF)
local status = label(main, "Ready to fish", 8, 56, 324, 24)
local counts = label(main, "", 8, 82, 324, 20, 0x98989F)
local filterLine = label(main, "All rarities", 8, 104, 324, 20, 0xFFFFFF)
local catchLine = label(main, "No catches yet", 8, 126, 324, 20, 0x98989F)
local rodLine = label(main, rods[1][1], 8, 306, 324, 20)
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

-- backpack: follows the game's own "6/200" counter
local filled, limit, lastSeen, bagSize = 0, 200, nil, nil
local autoSell, selling = false, false
local bike = { mph = 150, hp = 500, on = false, angle = 45 }
local stats = { active = false, played = 0, run = 0, minutes = 0, earned = 0 }
local FISH_AT = Vector3.new(1799.23, 89.68, -1433.10)
local SELL_AT = Vector3.new(698.05, 104.24, -570.50)
local sellWay = 1 -- the press method that last worked
local sellNote = "sell menu did not work"
local function gameCount()
	local o = pg:FindFirstChild("Toolbox")
	for _, name in ipairs({ "Interface", "Hotbar", "BackpackSlot", "Button", "FishCount" }) do
		o = o and o:FindFirstChild(name)
	end
	if not o then return end
	local count, size = o.Text:gsub(",", ""):match("(%d+)%s*/%s*(%d+)")
	return tonumber(count), tonumber(size)
end
local function sync()
	local n, size = gameCount()
	if n and n ~= lastSeen then lastSeen, filled = n, n end
	-- a typed capacity stays until the game's own number changes
	if size and size ~= bagSize then bagSize, limit = size, size end
end

-- presses the game's Sell All; true only if the backpack count drops
local function pressSell()
	local before = gameCount()
	local o = pg:FindFirstChild("FishSell")
	for _, name in ipairs({ "Stage", "Panel", "Summary", "secondary", "TextButton" }) do
		o = o and o:FindFirstChild(name)
	end
	if not o or not before then return false end
	if before == 0 then return true end
	-- open the seller's screen if we are standing next to them
	local char = Players.LocalPlayer.Character
	local me = char and char:FindFirstChild("HumanoidRootPart")
	if me and fireproximityprompt then
		local best, bestScore = nil, math.huge
		for _, p in ipairs(workspace:GetDescendants()) do
			if p:IsA("ProximityPrompt") and p.Parent then
				local words = (p.Name .. p.ActionText .. p.ObjectText .. p.Parent.Name):lower()
				local at = p.Parent:IsA("Attachment") and p.Parent.WorldPosition
					or p.Parent:IsA("BasePart") and p.Parent.Position
				local far = at and (at - me.Position).Magnitude
				if far and far <= p.MaxActivationDistance then
					local match = words:find("sell")
					local score = match and far or far + 10000
					if score < bestScore then best, bestScore = p, score end
				end
			end
		end
		if best then
			pcall(fireproximityprompt, best)
			task.wait(0.15)
		end
	end
	local function sold()
		local untilTime = os.clock() + 1
		while os.clock() < untilTime do
			local now = gameCount()
			if now and now < before then return true end
			task.wait(0.05)
		end
		return false
	end
	local function tap(x, y)
		VIM:SendMouseButtonEvent(x, y, 0, true, game, 0)
		task.wait(0.05)
		VIM:SendMouseButtonEvent(x, y, 0, false, game, 0)
	end
	local function touch(x, y)
		VIM:SendTouchEvent(3, 0, x, y)
		task.wait(0.05)
		VIM:SendTouchEvent(3, 2, x, y)
	end
	local screen = workspace.CurrentCamera.ViewportSize
	local gs = game:GetService("GuiService")
	local inset = gs:GetGuiInset()
	-- wait until the button has finished sliding onto the screen
	local at, last, open = nil, nil, false
	local untilTime = os.clock() + 7
	while not open and os.clock() < untilTime do
		task.wait(0.05)
		at = o.AbsolutePosition + o.AbsoluteSize / 2
		open = shown(o) and at.Y + inset.Y < screen.Y and last ~= nil and (at - last).Magnitude < 1
		last = at
	end
	-- count the presses that really reach the button
	local hits = 0
	local watch = o.Activated:Connect(function() hits = hits + 1 end)
	local ways = {
		function()
			firesignal(o.MouseButton1Down)
			firesignal(o.MouseButton1Up)
			firesignal(o.Activated)
		end,
		function()
			for _, c in ipairs(getconnections(o.Activated)) do c:Fire() end
		end,
	}
	if open then
		table.insert(ways, function() tap(at.X + inset.X, at.Y + inset.Y) end)
		if UIS.TouchEnabled then table.insert(ways, function() touch(at.X + inset.X, at.Y + inset.Y) end) end
		table.insert(ways, function() tap(at.X, at.Y) end)
		if UIS.TouchEnabled then table.insert(ways, function() touch(at.X, at.Y) end) end
	end
	local done = false
	-- try the method that last worked first, then the others
	local first, order = (sellWay - 1) % #ways + 1, {}
	for k = 0, #ways - 1 do
		table.insert(order, (first - 1 + k) % #ways + 1)
	end
	for _, n in ipairs(order) do
		local press = ways[n]
		-- Sell All needs two presses; a third covers one that was missed
		for _ = 1, 3 do
			local ok, err = pcall(press)
			if not ok then
				warn("DKs sell: " .. tostring(err))
				break
			end
			task.wait(0.1)
			local now = gameCount()
			if now and now < before then break end
		end
		if sold() then
			done, sellWay = true, n
			print("DKs sell: method " .. n .. " worked")
			break
		end
		task.wait(0.1)
	end
	watch:Disconnect()
	if not done then
		sellNote = (open and "" or "screen not seen, ") .. hits .. " presses reached Sell All"
	end
	-- close the sell screen: tap the spot above the panel (our menu is hidden so it isn't hit)
	local function stillOpen()
		return shown(o) and o.AbsolutePosition.Y + o.AbsoluteSize.Y / 2 + inset.Y < screen.Y
	end
	local x, y = screen.X * 0.521, screen.Y * 0.081 -- top middle
	if stillOpen() and firesignal then
		-- the game's own "tapped outside the panel" button
		local outside = pg.FishSell:FindFirstChild("ClickOutside")
		if outside then pcall(firesignal, outside.Activated) end
		task.wait(0.4)
	end
	if stillOpen() then
		tap(x, y)
		task.wait(0.4)
	end
	if stillOpen() and UIS.TouchEnabled then
		touch(x, y)
		task.wait(0.4)
	end
	return done
end

local function body()
	local char = Players.LocalPlayer.Character
	return char, char and char:FindFirstChildOfClass("Humanoid"), char and char:FindFirstChild("HumanoidRootPart")
end

-- returns: sold, and false if we could not get back
local function sellAll(once)
	local char = body()
	local count = gameCount()
	if selling or not char or not count then return false end
	if count == 0 then return true end
	selling = true
	local id, home, back = run, char:GetPivot(), nil
	local ok, result = pcall(function()
		for _ = 1, once and 1 or 3 do
			pcall(function() Players.LocalPlayer:RequestStreamAroundAsync(SELL_AT) end)
			char:PivotTo(CFrame.new(SELL_AT) * home.Rotation)
			task.wait(0.25)
			-- a small step, so the seller notices us
			local _, hum, root = body()
			if hum and root then
				hum:MoveTo(SELL_AT + root.CFrame.LookVector * 2)
				task.wait(0.08)
				hum:MoveTo(SELL_AT)
				task.wait(0.08)
			end
			if pressSell() then return true end
			if run ~= id then break end
			task.wait(3)
		end
		return false
	end)
	char:PivotTo(home)
	task.wait(0.1)
	back = (char:GetPivot().Position - home.Position).Magnitude < 5
	selling = false
	if not ok then warn("DKs sell: " .. tostring(result)) end
	return ok and result, back
end

-- settings save themselves to the executor's folder
local FILE, lastSaved = "DKsWheelieConfig.json", nil
local function saveConfig()
	if not writefile then return end
	local data = Http:JSONEncode({ cast = CFG.cast, rest = CFG.rest, lead = CFG.lead, holdRight = holdRight,
		rod = rodIndex, keep = keep, limit = limit, bagSize = bagSize, autoSell = autoSell,
		hook = hook, sellWay = sellWay, minutes = stats.minutes, mph = bike.mph, hp = bike.hp, angle = bike.angle, pick = bike.pick })
	if data ~= lastSaved and pcall(writefile, FILE, data) then lastSaved = data end
end
pcall(function()
	if not (readfile and isfile and isfile(FILE)) then return end
	local d = Http:JSONDecode(readfile(FILE))
	CFG.cast = math.clamp(tonumber(d.cast) or CFG.cast, 0.3, 1.6)
	CFG.rest = math.clamp(tonumber(d.rest) or CFG.rest, 1.5, 10)
	CFG.lead = math.clamp(tonumber(d.lead) or CFG.lead, 0, 0.22)
	if type(d.holdRight) == "boolean" then holdRight = d.holdRight end
	autoSell = d.autoSell == true
	sellWay = tonumber(d.sellWay) or 1
	bike.mph = math.clamp(tonumber(d.mph) or bike.mph, 0, 300)
	bike.hp = math.clamp(tonumber(d.hp) or bike.hp, 0, 1000)
	bike.angle = math.clamp(tonumber(d.angle) or bike.angle, 0, 90)
	if type(d.pick) == "table" and type(d.pick.id) == "string" then bike.pick = d.pick end
	stats.minutes = math.clamp(tonumber(d.minutes) or 0, 0, 1440)
	if type(d.hook) == "string" then hook = d.hook end
	rodIndex = rods[d.rod] and d.rod or 1
	for _, t in ipairs(tiers) do
		if type(d.keep) == "table" and type(d.keep[t]) == "boolean" then keep[t] = d.keep[t] end
	end
	limit, bagSize = tonumber(d.limit) or limit, tonumber(d.bagSize)
	rodLine.Text = rods[rodIndex][1]
end)

local function stop(msg)
	stats.active = false
	run = run + 1
	press(false)
	say(msg or "Stopped")
end

local function start(auto)
	stop("Starting in 3s: aim at water")
	stats.active, stats.run = true, 0
	local char = body()
	if auto and char then char:PivotTo(CFrame.new(FISH_AT) * char:GetPivot().Rotation) end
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
				if not gameCount() then filled = filled + 1 end
				totals[tier] = totals[tier] + 1
				local name = card:FindFirstChild("TextLabel")
				catchLine.Text = tier .. ": " .. (name and name.Text or "fish")
				post(tier .. " fish caught", "This session: " .. totals[tier] .. " " .. tier .. " | " .. caught .. " total", palette[tier])
			else
				misses = misses + 1
			end
		end
		while run == id do
			sync()
			if filled >= limit and autoSell then
				say("Selling")
				local _, back = sellAll()
				if run ~= id then return end
				if back == false then return stop("Could not teleport back") end
				sync()
			end
			if filled >= limit then
				return stop(autoSell and "Could not sell: " .. sellNote or "Backpack full: " .. filled .. "/" .. limit)
			end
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
	saveConfig()
	stop()
	alive = false
	for _, c in ipairs(conns) do c:Disconnect() end
	tween(uiScale, { Scale = base * 0.85 }, 0.2)
	task.delay(0.2, function() gui:Destroy() end)
end
env.DKsFishStop = function() if alive then quit() end end

-- top bar: minimise and close
local heading = label(frame, "Auto Fishing Script V1.0", 14, 5, 170, 24)
heading.TextXAlignment = Enum.TextXAlignment.Left
local function dot(text, right, colour, fn)
	local b = button(frame, text, 0, 0, 24, fn, colour)
	b.Size, b.Position = UDim2.fromOffset(24, 24), UDim2.new(1, -right, 0, 5)
	b.TextColor3, b.TextSize = hex(0x1C1C1E), 18
	b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	return b
end
local small, mini = false, nil
local function minimise()
	small = not small
	mini.Text = small and "+" or "–"
	if small then
		pages[current].Visible = false
		tween(frame, { Size = UDim2.fromOffset(250, 34) })
	else
		tween(frame, { Size = UDim2.fromOffset(340, 366) })
		show(current)
	end
end
mini = dot("–", 64, 0xFEBC2E, minimise)
dot("×", 32, 0xFF5F57, quit)

-- main tiles
button(main, "Start", 8, 154, 104, function() start(true) end, 0x0A84FF)
button(main, "Single", 118, 154, 104, function() start(false) end)
button(main, "Stop", 228, 154, 104, function() stop() end, 0xFF453A)
button(main, "Filter", 8, 192, 104, function() show("filters") end)
button(main, "Alerts", 118, 192, 104, function() show("alerts") end)
button(main, "Settings", 228, 192, 104, function() show("settings") end)

-- backpack
local bag = page("backpack")
local open = button(main, "Backpack", 8, 230, 104, function() show("backpack") end)
label(bag, "The macro stops when Filled reaches Capacity.\nTap a number to type it.", 8, 8, 324, 40, 0xFFFFFF)
local draws = {}
local function counter(name, y, lo, get, set)
	label(bag, name, 8, y, 324, 20)
	local input = make("TextBox", bag, "", 52, y + 24, 236, 30)
	input.BackgroundColor3, input.ClearTextOnFocus = hex(0x2C2C2E), true
	local function draw()
		if not input:IsFocused() then input.Text = tostring(get()) end
	end
	local function put(n)
		set(math.clamp(math.floor(n), lo, math.max(200, bagSize or 0)))
		draw()
	end
	button(bag, "-", 8, y + 24, 40, function() put(get() - 1) end)
	button(bag, "+", 292, y + 24, 40, function() put(get() + 1) end)
	input.FocusLost:Connect(function() put(tonumber(input.Text) or get()) end)
	table.insert(draws, draw)
end
counter("Filled right now", 60, 0, function() return filled end, function(n) filled = n end)
counter("Capacity (stop at)", 130, 1, function() return limit end, function(n) limit = n end)
local function sellText() return autoSell and "Auto Sell: On" or "Auto Sell: Off" end
local toggleSell = button(bag, sellText(), 8, 188, 158, function(b)
	autoSell = not autoSell
	b.Text = sellText()
	tween(b, { BackgroundColor3 = hex(autoSell and 0x30D158 or 0x2C2C2E) })
end, autoSell and 0x30D158 or nil)
button(bag, "Sell now", 174, 188, 158, function(b)
	if selling or b.Text ~= "Sell now" then return end
	b.Text = "Selling..."
	local ok = sellAll(true)
	b.Text = ok and "Sold" or "Could not sell"
	if not ok then say(sellNote) end
	local result = b.Text
	for seconds = 3, 1, -1 do
		b.Text = result .. " (" .. seconds .. ")"
		task.wait(1)
	end
	b.Text = "Sell now"
end)
button(bag, "Use game capacity", 8, 222, 324, function() limit = bagSize or limit end)
button(bag, "Done", 8, 258, 324, function() show("main") end, 0x0A84FF)
table.insert(conns, RunService.Heartbeat:Connect(function()
	sync()
	open.TextSize, open.Text = 11, "Backpack " .. filled .. "/" .. limit
	if bag.Visible then
		for _, draw in ipairs(draws) do draw() end
	end
end))

-- teleports
local places = page("teleports")
button(main, "Teleports", 118, 230, 104, function() show("teleports") end)
label(places, "Teleports\nTeleporting stops the fishing macro.", 8, 8, 324, 40)
for i, place in ipairs({
	{ "Sell Fish", SELL_AT },
	{ "Dealership", Vector3.new(1578.50, 101.45, -536.74) },
	{ "Fish Shop", Vector3.new(4263.79, 102.40, -1308.22) },
	{ "Basketball Court", Vector3.new(4275.55, 103.77, -999.09) },
	{ "Workshop", Vector3.new(73.08, 103.58, -755.08) },
}) do
	button(places, place[1], 8, 20 + i * 40, 324, function()
		local char = body()
		if not char or selling then return end
		stop("Teleported to " .. place[1])
		pcall(function() Players.LocalPlayer:RequestStreamAroundAsync(place[2]) end)
		char:PivotTo(CFrame.new(place[2]) * char:GetPivot().Rotation)
	end)
end
button(places, "Done", 8, 258, 324, function() show("main") end, 0x0A84FF)

-- session stats and auto stop timer
do
	local panel = page("stats")
	button(main, "Stats", 228, 230, 104, function() show("stats") end)
	label(panel, "Session stats", 8, 6, 324, 22)
	local readout = label(panel, "", 8, 32, 324, 82, 0x98989F)
	local timerLine = label(panel, "", 8, 118, 324, 22)
	local box = make("TextBox", panel, "", 8, 184, 324, 30)
	box.PlaceholderText, box.BackgroundColor3 = "Or type minutes, then press done", hex(0x2C2C2E)
	for i, choice in ipairs({ { "Off", 0 }, { "30 min", 30 }, { "1 hour", 60 }, { "2 hours", 120 } }) do
		button(panel, choice[1], 8 + (i - 1) * 82, 146, 78, function() stats.minutes = choice[2] end)
	end
	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then stats.minutes = math.clamp(math.floor(n), 0, 1440) end
		box.Text = ""
	end)
	button(panel, "Done", 8, 258, 324, function() show("main") end, 0x0A84FF)

	local function clock(t)
		t = math.floor(t)
		return string.format("%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60)
	end
	local function cash()
		local o = pg:FindFirstChild("Cash")
		for _, name in ipairs({ "Interface", "CashCard", "Amount" }) do o = o and o:FindFirstChild(name) end
		return o and tonumber((o.Text:gsub("[^%d]", "")))
	end
	table.insert(conns, RunService.Heartbeat:Connect(function(dt)
		-- only increases count, so buying things does not lower the total
		local now = cash()
		if now then
			if stats.cash and now > stats.cash then stats.earned = stats.earned + now - stats.cash end
			stats.cash = now
		end
		if stats.active then
			stats.played, stats.run = stats.played + dt, stats.run + dt
			if stats.minutes > 0 and stats.run >= stats.minutes * 60 then stop("Timer finished") end
		end
		if not panel.Visible then return end
		local rate = stats.played >= 60 and math.floor(caught * 3600 / stats.played) or "after 1 min"
		readout.Text = "Time fished: " .. clock(stats.played) .. "\nFish caught: " .. caught
			.. "\nFish per hour: " .. rate .. "\nMoney earned: $" .. stats.earned
		if stats.minutes == 0 then
			timerLine.Text = "Auto stop: off"
		else
			local left = stats.minutes * 60 - (stats.active and stats.run or 0)
			timerLine.Text = "Auto stop: " .. stats.minutes .. " min  (" .. clock(math.max(0, left)) .. " left)"
		end
	end))
end

-- bike boost
do
	local panel = page("bike")
	button(main, "Bike (Beta)", 8, 268, 158, function() show("bike") end)
	label(panel, "Bike boost\nHold the throttle to speed up.", 8, 6, 324, 36)

	local drag
	local function slider(name, y, key, top, unit, parent)
		local text = label(parent or panel, "", 8, y, 324, 20)
		local track = make("TextButton", parent or panel, "", 20, y + 26, 300, 10)
		track.BackgroundColor3, track.AutoButtonColor = hex(0x48484A), false
		local fill = Instance.new("Frame", track)
		fill.BackgroundColor3, fill.BorderSizePixel = hex(0x0A84FF), 0
		round(fill, 5)
		local knob = make("TextButton", track, "", 0, 0, 24, 24)
		knob.BackgroundColor3, knob.AnchorPoint = hex(0xFFFFFF), Vector2.new(0.5, 0.5)
		knob:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
		local function draw()
			local a = bike[key] / top
			fill.Size, knob.Position = UDim2.fromScale(a, 1), UDim2.fromScale(a, 0.5)
			text.Text = name .. ": " .. bike[key] .. " " .. unit
		end
		local function set(x)
			local a = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
			bike[key] = math.floor(a * top / 5 + 0.5) * 5
			draw()
		end
		local function begin(input)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
				drag = { input = input, set = set }
				frame.Draggable = false
				set(input.Position.X)
			end
		end
		track.InputBegan:Connect(begin)
		knob.InputBegan:Connect(begin)
		draw()
	end
	bike.slider = slider
	slider("Top speed", 48, "mph", 300, "MPH")
	slider("Power", 100, "hp", 1000, "HP")
	table.insert(conns, UIS.InputChanged:Connect(function(input)
		if drag and (input == drag.input or input.UserInputType == Enum.UserInputType.MouseMovement) then
			drag.set(input.Position.X)
		end
	end))
	table.insert(conns, UIS.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if drag and (input == drag.input or kind == Enum.UserInputType.MouseButton1) then
			drag = nil
			frame.Draggable = true
		end
	end))

	local toggle = button(panel, "Boost: Off", 8, 164, 324, function(b)
		bike.on = not bike.on
		b.Text = bike.on and "Boost: On" or "Boost: Off"
		tween(b, { BackgroundColor3 = hex(bike.on and 0x30D158 or 0x2C2C2E) })
	end)
	local info = label(panel, "", 8, 204, 324, 40, 0x98989F)
	button(panel, "Done", 8, 258, 324, function() show("main") end, 0x0A84FF)

	-- returns whether to boost, and the gear (-1 is reverse on A-Chassis)
	local function throttle(seat)
		local ui = pg:FindFirstChild("A-Chassis Interface")
		local values = ui and ui:FindFirstChild("Values")
		local gas = values and (values:FindFirstChild("InputThrottle") or values:FindFirstChild("Throttle"))
		local brake = values and (values:FindFirstChild("InputBrake") or values:FindFirstChild("Brake"))
		local gear = values and values:FindFirstChild("Gear")
		gear = gear and gear.Value
		if gear and gear < 1 then return false, gear end
		if gas then return gas.Value > 0.5 and not (brake and brake.Value > 0.5), gear end
		return seat:IsA("VehicleSeat") and seat.ThrottleFloat > 0.1 or UIS:IsKeyDown(Enum.KeyCode.W), gear
	end

	-- tunes: settings tables found; saved: their values from just before Boost went on
	local tunes, saved = {}, {}
	local function remember(t)
		if type(t) == "table" and type(rawget(t, "SpeedLimit")) == "number" and rawget(t, "SLimitBrake") ~= nil then
			tunes[t] = true
		end
	end
	local function limits(raise)
		if raise then
			for t in pairs(tunes) do
				pcall(function()
					saved[t] = saved[t] or { t.SpeedLimit, t.SLimitBrake, rawget(t, "HPLimit") }
					local was, want = saved[t], math.max(bike.mph * 1.76, 0.1)
					t.SpeedLimit = want
					-- below the bike's own limit, its limiter brakes as normal
					if want > was[1] then t.SLimitBrake = false else t.SLimitBrake = true end
					if was[3] then t.HPLimit = math.min(was[3], bike.hp) end
				end)
			end
		else
			-- restore once, then never touch the bike again
			for t, was in pairs(saved) do
				pcall(function()
					t.SpeedLimit, t.SLimitBrake = was[1], was[2]
					if was[3] then t.HPLimit = was[3] end
				end)
				saved[t] = nil
			end
		end
	end
	-- quitting puts the limiter back
	table.insert(conns, { Disconnect = function() limits(false) end })

	local lastSeat, parts, wheels, target = nil, {}, {}, 0
	table.insert(conns, RunService.Stepped:Connect(function(_, dt)
		local char = Players.LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local seat = hum and hum.SeatPart
		if not seat then
			lastSeat, target, info.Text = nil, 0, "Not on a bike."
			return
		end
		if not bike.on or bike.wheeling then
			limits(false)
			lastSeat, target = nil, 0
			local v = seat.AssemblyLinearVelocity
			info.Text = math.floor(Vector3.new(v.X, 0, v.Z).Magnitude / 1.76) .. " MPH  |  Boost off"
			return
		end
		if seat ~= lastSeat then
			-- every separately moving piece of the bike (body, wheels, rider)
			lastSeat, parts, wheels = seat, {}, {}
			local model = seat
			while model.Parent and model.Parent ~= workspace and model.Parent:IsA("Model") do model = model.Parent end
			local seen = {}
			for _, p in ipairs(model:GetDescendants()) do
				local base = p:IsA("BasePart") and p.AssemblyRootPart
				if base and not seen[base] and not base.Anchored then
					seen[base] = true
					table.insert(parts, base)
				end
			end
			local tune = model:FindFirstChild("A-Chassis Tune", true)
			if tune then pcall(function() remember(require(tune)) end) end
			-- the drive script may hold its own copy of the settings
			if getgc then
				for _, t in ipairs(getgc(true)) do remember(t) end
			end
			local folder = model:FindFirstChild("Wheels", true)
			for _, p in ipairs(folder and folder:GetChildren() or {}) do
				if p:IsA("BasePart") then table.insert(wheels, p) end
			end
		end
		limits(bike.on)
		local look = seat.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude < 0.1 then return end -- bike pointing straight up
		local ahead = flat.Unit
		local velocity = seat.AssemblyLinearVelocity
		local speed = velocity:Dot(ahead)
		local level = Vector3.new(velocity.X, 0, velocity.Z)
		local total, side = level.Magnitude, (level - ahead * speed).Magnitude
		local gas, gear = throttle(seat)
		-- 1.76 studs a second is about 1 mph on A-Chassis speedometers
		info.Text = math.floor(total / 1.76) .. " MPH  |  Throttle " .. (gas and "on" or "off")
			.. "  |  Gear " .. tostring(gear or "?")
		-- never faster than the slider
		local cap = bike.mph * 1.76
		if total > cap + 1 then
			for _, p in ipairs(parts) do
				if p.Parent then
					local v = p.AssemblyLinearVelocity
					local k = cap / total
					p.AssemblyLinearVelocity = Vector3.new(v.X * k, v.Y, v.Z * k)
				end
			end
			target = 0
			return
		end
		if not (bike.on and gas) or speed < -2 or bike.hp == 0 then
			target = 0
			return
		end
		-- hold our own speed so the game's drag cannot pull it back down;
		-- never run far ahead of the real speed, so walls do not build it up
		local top = bike.mph * 1.76
		-- sideways motion counts too, so the total never passes the slider
		local room = math.sqrt(math.max(top * top - side * side, 0))
		target = math.min(room, math.max(target, speed) + bike.hp * 0.2 * math.min(dt, 0.05), speed + 80)
		if target <= speed then return end
		for _, p in ipairs(parts) do
			if p.Parent then
				local v = p.AssemblyLinearVelocity
				p.AssemblyLinearVelocity = v + ahead * (target - v:Dot(ahead))
			end
		end
		local right = seat.CFrame.RightVector
		for _, w in ipairs(wheels) do
			local radius = math.max(w.Size.X, w.Size.Y, w.Size.Z) / 2
			local spin = w.AssemblyAngularVelocity
			w.AssemblyAngularVelocity = spin - right * (spin:Dot(right) + target / radius)
		end
	end))
end

-- auto wheelie
do
	local START = Vector3.new(4196.11, 103.57, -1428.19)
	local FINISH = Vector3.new(8528.49, 101.04, -1440.56)
	local panel = page("wheelie")
	button(main, "Auto Wheelie", 174, 268, 158, function() show("wheelie") end)
	label(panel, "Auto Wheelie", 8, 6, 324, 22)
	bike.slider("Wheelie angle", 34, "angle", 90, "degrees", panel)
	local info = label(panel, bike.pick and "Ready." or "Choose a bike first.", 8, 84, 324, 48, 0x98989F)
	local current, throttle = 0, false

	local function character()
		local char = Players.LocalPlayer.Character
		return char, char and char:FindFirstChildOfClass("Humanoid")
	end
	local function gas(on)
		if on == throttle then return end
		throttle = on
		pcall(function() VIM:SendKeyEvent(on, Enum.KeyCode.W, false, game) end)
		local o = pg:FindFirstChild("A-Chassis Interface")
		for _, name in ipairs({ "Mobile", "Tap", "Throttle" }) do o = o and o:FindFirstChild(name) end
		if o and UIS.TouchEnabled then
			local at = o.AbsolutePosition + o.AbsoluteSize / 2 + game:GetService("GuiService"):GetGuiInset()
			pcall(function() VIM:SendTouchEvent(4, on and 0 or 2, at.X, at.Y) end)
		end
	end
	local function halt(msg)
		current = current + 1
		bike.wheeling = false
		gas(false)
		info.Text = msg or "Stopped."
	end

	-- the game's spawner lists the bikes you own as Card_<id>
	local function dig(...)
		local o = pg:FindFirstChild("VehicleSpawner")
		for _, name in ipairs({ "Interface", ... }) do o = o and o:FindFirstChild(name) end
		return o
	end
	local function owned()
		local list, listed = {}, {}
		local scroll = dig("SpawnerPanelRoot", "SpawnerPanel", "Scroll")
		for _, card in ipairs(scroll and scroll:GetChildren() or {}) do
			local id = card.Name:match("^Card_(.+)$")
			local text = id and card:FindFirstChild("TextLabel")
			-- go by the name on the card: copies of a bike can have different ids
			local name = id and (text and text.Text or id)
			if name and not listed[name] then
				listed[name] = true
				table.insert(list, { id = id, name = name })
			end
		end
		return list
	end

	local garage = page("bikes")
	label(garage, "Choose your bike (no repeats)", 8, 6, 324, 22)
	local rows = Instance.new("ScrollingFrame", garage)
	rows.Position, rows.Size = UDim2.fromOffset(8, 34), UDim2.fromOffset(324, 216)
	rows.BackgroundTransparency, rows.BorderSizePixel, rows.ScrollBarThickness = 1, 0, 4
	button(garage, "Back", 8, 258, 324, function() show("wheelie") end, 0x0A84FF)

	local choose
	local function caption() return bike.pick and "Bike: " .. bike.pick.name or "Choose bike" end
	choose = button(panel, caption(), 8, 140, 324, function()
		show("bikes")
		local list = owned()
		local opener = dig("SpawnerWrap", "SpawnerButton")
		if #list == 0 and opener and firesignal then
			-- the cards only exist once the spawner has been opened
			pcall(firesignal, opener.Activated)
			task.wait(1)
			list = owned()
			pcall(firesignal, opener.Activated)
		end
		rows:ClearAllChildren()
		rows.CanvasSize = UDim2.fromOffset(0, #list * 36)
		if #list == 0 then label(rows, "Open the game's Spawn menu once, then come back.", 0, 0, 316, 40) end
		for i, item in ipairs(list) do
			button(rows, item.name, 0, (i - 1) * 36, 316, function()
				bike.pick = item
				choose.Text = caption()
				info.Text = "Ready."
				show("wheelie")
			end)
		end
	end)

	local function spawnBike()
		game:GetService("ReplicatedStorage").Remotes.Dealership.SpawnBike:FireServer(bike.pick.id, 1)
	end
	local function dismount()
		local _, hum = character()
		local seat = hum and hum.SeatPart
		if not seat then return true end
		hum.Sit, hum.Jump = false, true
		task.wait(0.6)
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then weld:Destroy() end
		task.wait(0.4)
		return hum.SeatPart == nil
	end
	-- your bike is named like "Skarp Fang MX [yourname]"
	local function myseat()
		local tag = "[" .. Players.LocalPlayer.Name .. "]"
		for _, model in ipairs(workspace:GetChildren()) do
			if model.Name:find(tag, 1, true) then
				local seat = model:FindFirstChild("DriveSeat", true)
				if seat and (seat.Position - START).Magnitude < 120 then return seat, model end
			end
		end
	end
	local function mount(id)
		local untilTime = os.clock() + 12
		local found = nil
		while id == current and os.clock() < untilTime do
			local char, hum = character()
			if hum and hum.SeatPart then return hum.SeatPart end
			local seat, model = myseat()
			if seat and hum then
				found = found or os.clock()
				-- give the game a moment to seat you by itself
				if os.clock() - found > 1.5 then
					char:PivotTo(seat.CFrame + Vector3.new(0, 2, 0))
					task.wait(0.4)
					if not hum.SeatPart and fireproximityprompt then
						for _, p in ipairs(model:GetDescendants()) do
							if p:IsA("ProximityPrompt") then pcall(fireproximityprompt, p) end
						end
					end
					task.wait(0.4)
					if not hum.SeatPart then seat:Sit(hum) end
				end
			end
			task.wait(0.5)
		end
	end

	local function ride(seat, id)
		local _, hum = character()
		local model = seat
		while model.Parent and model.Parent ~= workspace and model.Parent:IsA("Model") do model = model.Parent end
		local parts, seen = {}, {}
		for _, p in ipairs(model:GetDescendants()) do
			local root = p:IsA("BasePart") and p.AssemblyRootPart
			if root and not seen[root] and not root.Anchored then
				seen[root] = true
				table.insert(parts, root)
			end
		end
		-- stay just under the bike's own limit
		local cruise = 60
		local tune = model:FindFirstChild("A-Chassis Tune", true)
		if tune then
			pcall(function() cruise = require(tune).SpeedLimit * 0.9 end)
		end
		local unit = ((FINISH - START) * Vector3.new(1, 0, 1)).Unit
		local length = (FINISH - START):Dot(unit)
		local speed, angle, stuck = 0, 0, 0
		gas(true)
		while id == current and hum.SeatPart == seat do
			local _, dt = RunService.Stepped:Wait()
			if id ~= current then break end
			local pos = seat.Position
			local along = (pos - START):Dot(unit)
			if along >= length - 40 then return true end
			-- steer back onto the straight line between the two points
			local aim = (START + unit * (along + 40) - pos) * Vector3.new(1, 0, 1)
			local ahead = aim.Unit
			speed = math.min(cruise, speed + 25 * dt)
			if speed > 15 then angle = math.min(bike.angle, angle + 25 * dt) end
			for _, p in ipairs(parts) do
				local v = p.AssemblyLinearVelocity
				p.AssemblyLinearVelocity = Vector3.new(ahead.X * speed, v.Y, ahead.Z * speed)
			end
			local want = CFrame.lookAt(Vector3.zero, ahead) * CFrame.Angles(math.rad(angle), 0, 0)
			local axis, turn = (want * seat.CFrame.Rotation:Inverse()):ToAxisAngle()
			if turn > math.pi then turn = turn - 2 * math.pi end
			seat.AssemblyRootPart.AssemblyAngularVelocity = axis * turn * 6
			info.Text = "Wheelie " .. math.floor(angle) .. " degrees, " .. math.floor(length - along) .. " studs left"
			stuck = seat.AssemblyLinearVelocity.Magnitude < 5 and stuck + dt or 0
			if stuck > 4 or pos.Y < START.Y - 40 then return false end
		end
		return false
	end

	local function begin(loop)
		if not bike.pick then
			info.Text = "Choose a bike first."
			return
		end
		halt()
		stop("Auto wheelie running")
		local id = current
		bike.wheeling = true
		task.spawn(function()
			local ok, err = pcall(function()
				repeat
					info.Text = "Getting off the bike"
					if not dismount() then return halt("Could not get off the bike.") end
					local char = character()
					if id ~= current or not char then return end
					char:PivotTo(CFrame.lookAt(START, Vector3.new(FINISH.X, START.Y, FINISH.Z)))
					task.wait(1.5)
					info.Text = "Spawning your bike"
					spawnBike()
					local seat = mount(id)
					if id ~= current then return end
					if not seat then return halt(myseat() and "Bike spawned but could not sit." or "Bike did not spawn.") end
					task.wait(1)
					local arrived = ride(seat, id)
					gas(false)
					if id ~= current then return end
					info.Text = arrived and "Reached the end." or "Run stopped early."
					task.wait(1)
				until not loop
				if dismount() and id == current then
					local char = character()
					char:PivotTo(CFrame.new(START))
					halt("Done.")
				end
			end)
			if not ok then
				warn("DKs wheelie: " .. tostring(err))
				halt("Error, see /console")
			end
		end)
	end
	button(panel, "Start", 8, 184, 104, function() begin(true) end, 0x0A84FF)
	button(panel, "Single", 118, 184, 104, function() begin(false) end)
	button(panel, "Stop", 228, 184, 104, function() halt() end, 0xFF453A)
	button(panel, "Done", 8, 258, 324, function() show("main") end, 0x0A84FF)
	table.insert(conns, { Disconnect = function() halt() end })
end

-- settings
button(settings, rods[rodIndex][1], 8, 8, 324, function(b)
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
dir = button(settings, holdRight and "Hold moves right   F9" or "Hold moves left   F9", 8, 170, 324, reverse)
button(settings, "Reset settings", 8, 208, 324, function()
	CFG.cast, CFG.rest, CFG.lead = 0.82, 4.5, 0.145
	for _, f in ipairs(refresh) do f() end
	if not holdRight then reverse() end
end)
button(settings, "Done", 8, 258, 324, function() show("main") end, 0x0A84FF)

-- fish filter
label(filters, "Which fish should I reel in? Others are skipped by re-equipping the rod.", 8, 6, 324, 34)
local ticks = {}
local function drawFilter()
	for t, sw in pairs(ticks) do
		tween(sw.track, { BackgroundColor3 = hex(keep[t] and 0x30D158 or 0x48484A) })
		tween(sw.knob, { Position = UDim2.fromOffset(keep[t] and 22 or 2, 2) })
	end
	local n = filtering()
	filterLine.Text = n == 6 and "All rarities" or n .. " of 6 rarities"
end
for i = 1, 6 do
	local t = tiers[i]
	local row = button(filters, t, 8, 10 + i * 34, 324, function() keep[t] = not keep[t] drawFilter() end)
	row.TextColor3, row.TextXAlignment = hex(palette[t]), Enum.TextXAlignment.Left
	Instance.new("UIPadding", row).PaddingLeft = UDim.new(0, 12)
	local track = Instance.new("Frame", row)
	track.Size, track.Position, track.BorderSizePixel = UDim2.fromOffset(42, 22), UDim2.new(1, -50, 0, 4), 0
	local knob = Instance.new("Frame", track)
	knob.Size, knob.BorderSizePixel, knob.BackgroundColor3 = UDim2.fromOffset(18, 18), 0, hex(0xFFFFFF)
	round(track, 11)
	round(knob, 9)
	ticks[t] = { track = track, knob = knob }
end
local function preset(all)
	for _, t in ipairs(tiers) do keep[t] = all or t == "Rare" or t == "Legendary" end
	drawFilter()
end
button(filters, "All", 8, 258, 80, function() preset(true) end)
button(filters, "Rare + Legendary", 94, 258, 150, function() preset(false) end)
button(filters, "Done", 250, 258, 82, function() show("main") end, 0x0A84FF)
drawFilter()

-- catch alerts
label(alerts, "Catch alerts\nDiscord webhook URL (saved on this device)", 8, 8, 324, 36)
local box = make("TextBox", alerts, "", 8, 50, 324, 30)
box.PlaceholderText, box.ClearTextOnFocus, box.BackgroundColor3 = "Paste webhook URL", false, hex(0x2C2C2E)
hookState = label(alerts, hook ~= "" and "Linked." or "Offline.", 8, 122, 324, 30, 0x98989F)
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
button(alerts, "Back to dashboard", 8, 258, 324, function() show("main") end, 0x0A84FF)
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
task.spawn(function()
	while alive do
		saveConfig()
		task.wait(1)
	end
end)
say("Ready")
]==])()
