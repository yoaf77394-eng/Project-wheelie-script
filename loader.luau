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
local rodLine = label(main, rods[1][1], 8, 266, 324, 20)
label(main, "F6 Start  F7 Single  F8 Stop  F9 Reverse  F10 Quit", 8, 290, 324, 36, 0x636366)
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
local autoSell, route, selling, recording = false, nil, false, false
local sellNote = "check your route"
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
					if (match or route) and score < bestScore then best, bestScore = p, score end
				end
			end
		end
		if best then
			pcall(fireproximityprompt, best)
			task.wait(1.5)
		end
	end
	local function sold()
		local untilTime = os.clock() + 1.5
		while os.clock() < untilTime do
			local now = gameCount()
			if now and now < before then return true end
			task.wait(0.2)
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
		task.wait(0.25)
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
		table.insert(ways, function() touch(at.X + inset.X, at.Y + inset.Y) end)
		table.insert(ways, function() tap(at.X, at.Y) end)
		table.insert(ways, function() touch(at.X, at.Y) end)
	end
	gui.Enabled = false -- so our menu cannot catch the taps
	local done = false
	for n, press in ipairs(ways) do
		-- Sell All needs two presses; a third covers one that was missed
		for _ = 1, 3 do
			local ok, err = pcall(press)
			if not ok then
				warn("DKs sell: " .. tostring(err))
				break
			end
			task.wait(0.7)
			local now = gameCount()
			if now and now < before then break end
		end
		if sold() then
			done = true
			print("DKs sell: method " .. n .. " worked")
			break
		end
		task.wait(1)
	end
	watch:Disconnect()
	gui.Enabled = true
	if not done then
		sellNote = (open and "" or "screen not seen, ") .. hits .. " presses reached Sell All"
	end
	-- close the sell screen: tap the spot above the panel (our menu is hidden so it isn't hit)
	local function stillOpen()
		return shown(o) and o.AbsolutePosition.Y + o.AbsoluteSize.Y / 2 + inset.Y < screen.Y
	end
	local x, y = screen.X * 0.521, screen.Y * 0.081 -- top middle
	gui.Enabled = false
	task.wait(0.1)
	tap(x, y)
	task.wait(0.7)
	if stillOpen() then
		touch(x, y)
		task.wait(0.7)
	end
	if stillOpen() and firesignal then
		-- the game's own "tapped outside the panel" button
		local outside = pg.FishSell:FindFirstChild("ClickOutside")
		if outside then pcall(firesignal, outside.Activated) end
		task.wait(0.7)
	end
	gui.Enabled = true
	return done
end

local function body()
	local char = Players.LocalPlayer.Character
	return char, char and char:FindFirstChildOfClass("Humanoid"), char and char:FindFirstChild("HumanoidRootPart")
end

-- follow the recorded steps; returns whether it arrived and how far it got
local function follow(points, id)
	local _, hum, root = body()
	if not (hum and root) then return false, 0 end
	for n, p in ipairs(points) do
		local target = Vector3.new(p[1], p[2], p[3])
		if p[4] == 1 then hum.Jump = true end
		local best, since = math.huge, os.clock()
		while true do
			if run ~= id then
				hum:MoveTo(root.Position)
				return false, n - 1
			end
			local gap = target - root.Position
			local flat = Vector3.new(gap.X, 0, gap.Z).Magnitude
			if flat < 2.5 then break end
			if flat < best - 0.5 then
				best, since = flat, os.clock()
			elseif os.clock() - since > 3 then
				return false, n - 1
			elseif os.clock() - since > 1 then
				hum.Jump = true
			end
			hum:MoveTo(target)
			task.wait()
		end
	end
	return true, #points
end

-- returns: sold, and false if we could not get back
local function sellAll()
	local char = body()
	local count = gameCount()
	if selling or recording or not char or not count then return false end
	if count == 0 then return true end
	local home = char:GetPivot()
	local first = route and Vector3.new(route[1][1], route[1][2], route[1][3])
	if first and (home.Position - first).Magnitude > 25 then
		warn("DKs sell: stand where you started recording the route")
		return false
	end
	selling = true
	local id, reached, back = run, 0, nil
	local ok, result = pcall(function()
		if route then
			local arrived
			arrived, reached = follow(route, id)
			if not arrived then return false end
			task.wait(0.5)
		end
		for attempt = 1, 3 do
			if pressSell() then return true end
			if run ~= id or attempt == 3 then break end
			-- step back and walk in again to reopen the seller
			if route then
				local first, out, again = math.max(1, reached - 4), {}, {}
				for n = reached - 1, first, -1 do table.insert(out, route[n]) end
				for n = first + 1, reached do table.insert(again, route[n]) end
				if follow(out, id) then follow(again, id) end
			end
			task.wait(1.5)
		end
		return false
	end)
	if route and run == id then
		-- retrace only the steps we actually took
		local steps = {}
		for n = reached, 1, -1 do table.insert(steps, route[n]) end
		table.insert(steps, { home.X, home.Y, home.Z })
		back = follow(steps, id)
		if back then char:PivotTo(CFrame.new(char:GetPivot().Position) * home.Rotation) end
	end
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
		place = game.PlaceId, route = route })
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
	if d.place == game.PlaceId and type(d.route) == "table" and #d.route > 1 then route = d.route end
	rodIndex = rods[d.rod] and d.rod or 1
	for _, t in ipairs(tiers) do
		if type(d.keep) == "table" and type(d.keep[t]) == "boolean" then keep[t] = d.keep[t] end
	end
	limit, bagSize = tonumber(d.limit) or limit, tonumber(d.bagSize)
	rodLine.Text = rods[rodIndex][1]
end)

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
				if back == false then return stop("Could not walk back") end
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
local open = button(main, "Backpack", 8, 230, 324, function() show("backpack") end)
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
	b.Text = "Selling..."
	local ok = sellAll()
	b.Text = ok and "Sold" or "Could not sell"
	if not ok then say(sellNote) end
	task.wait(2)
	b.Text = "Sell now"
end)
button(bag, "Use game capacity", 8, 222, 158, function() limit = bagSize or limit end)
button(bag, route and "Redo route" or "Record route", 174, 222, 158, function(b)
	if recording then
		recording = false
		return
	end
	local _, hum, root = body()
	if not (hum and root) or selling then return end
	stop()
	recording, b.Text = true, "Finish route"
	task.spawn(function()
		local points, last = {}, nil
		local function add()
			local p = root.Position
			local jump = hum:GetState() == Enum.HumanoidStateType.Jumping and 1 or 0
			table.insert(points, { p.X, p.Y, p.Z, jump })
			last = p
		end
		while recording and alive and root.Parent do
			if not last or (root.Position - last).Magnitude >= 3 then add() end
			task.wait(0.1)
		end
		if root.Parent then add() end
		recording = false
		if #points > 2 then route = points end
		b.Text = route and "Redo route" or "Record route"
	end)
end)
button(bag, "Done", 8, 258, 324, function() show("main") end, 0x0A84FF)
table.insert(conns, RunService.Heartbeat:Connect(function()
	sync()
	open.Text = "Backpack  " .. filled .. "/" .. limit
	if bag.Visible then
		for _, draw in ipairs(draws) do draw() end
	end
end))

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
label(alerts, "Catch alerts\nDiscord webhook URL (this session only)", 8, 8, 324, 36)
local box = make("TextBox", alerts, "", 8, 50, 324, 30)
box.PlaceholderText, box.ClearTextOnFocus, box.BackgroundColor3 = "Paste webhook URL", false, hex(0x2C2C2E)
hookState = label(alerts, "Offline.", 8, 122, 324, 30, 0x98989F)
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
	if k == Enum.KeyCode.LeftControl or k == Enum.KeyCode.RightControl then minimise()
	elseif k == Enum.KeyCode.F6 then start(true)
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
