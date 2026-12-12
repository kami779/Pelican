local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local CoreGui = game:GetService("CoreGui")

local player = Players.LocalPlayer

local function getChar()
	local char = nil
	pcall(function()
		char = player.Character or player.CharacterAdded:Wait()
	end)
	return char
end

local function getRoot()
	local root = nil
	pcall(function()
		local char = getChar()
		if char then
			root = char:FindFirstChild("HumanoidRootPart") or char:WaitForChild("HumanoidRootPart", 5)
		end
	end)
	return root
end

local function getHumanoid()
	local hum = nil
	pcall(function()
		local char = getChar()
		if char then
			hum = char:FindFirstChildWhichIsA("Humanoid") or char:WaitForChild("Humanoid", 5)
		end
	end)
	return hum
end

pcall(function()
	local old = CoreGui:FindFirstChild("KamizinHubGui")
	if old then
		old:Destroy()
	end
end)

local state = {
	autoFarmLevel = false,
	farmSogga = false,
	autoGacha = false,
	gachaCount = 1,
	walkSpeed = 16,
	jumpPower = 50,
	noclip = false,
	savedCFrame = nil,
	hoverBodyPos = nil,
}

local function pressKey(keyCode, holdTime)
	pcall(function()
		VirtualInputManager:SendKeyEvent(true, keyCode, false, game)
		task.wait(holdTime or 0.05)
		VirtualInputManager:SendKeyEvent(false, keyCode, false, game)
	end)
end

local function virtualClick(x, y)
	pcall(function()
		local cam = Workspace.CurrentCamera
		local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
		local px = x or (vp.X * 0.5)
		local py = y or (vp.Y * 0.5)
		VirtualInputManager:SendMouseButtonEvent(px, py, 0, true, game, 1)
		task.wait(0.04)
		VirtualInputManager:SendMouseButtonEvent(px, py, 0, false, game, 1)
	end)
end

local function clickGuiButton(btn)
	if not btn then
		return false
	end
	local clicked = false
	pcall(function()
		if typeof(firesignal) == "function" then
			firesignal(btn.MouseButton1Click)
			firesignal(btn.Activated)
			clicked = true
		end
	end)
	if not clicked then
		pcall(function()
			local pos = btn.AbsolutePosition
			local size = btn.AbsoluteSize
			if size.X > 0 and size.Y > 0 then
				virtualClick(pos.X + size.X * 0.5, pos.Y + size.Y * 0.5)
				clicked = true
			end
		end)
	end
	return clicked
end

local function findButtonByText(keywords)
	local found = nil
	pcall(function()
		local hubGui = CoreGui:FindFirstChild("KamizinHubGui")
		local containers = {player:FindFirstChild("PlayerGui"), CoreGui}
		for _, container in ipairs(containers) do
			if container and not found then
				for _, desc in ipairs(container:GetDescendants()) do
					if (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc.Visible then
						if not hubGui or not desc:IsDescendantOf(hubGui) then
							local combined = ""
							if desc:IsA("TextButton") then
								combined = combined .. " " .. string.lower(desc.Text or "")
							end
							local subLabel = desc:FindFirstChildWhichIsA("TextLabel", true)
							if subLabel then
								combined = combined .. " " .. string.lower(subLabel.Text or "")
							end
							combined = combined .. " " .. string.lower(desc.Name or "")
							for _, kw in ipairs(keywords) do
								if string.find(combined, string.lower(kw), 1, true) then
									found = desc
									break
								end
							end
						end
					end
					if found then
						break
					end
				end
			end
		end
	end)
	return found
end

local function setHover(active, targetCFrame)
	pcall(function()
		local root = getRoot()
		if not root then
			return
		end
		if active then
			if targetCFrame then
				root.CFrame = targetCFrame
			end
			root.AssemblyLinearVelocity = Vector3.zero
			local bp = state.hoverBodyPos
			if not bp or not bp.Parent then
				bp = Instance.new("BodyPosition")
				bp.Name = "KamizinHoverBodyPosition"
				bp.MaxForce = Vector3.new(1e6, 1e6, 1e6)
				bp.P = 1e5
				bp.D = 1e4
				bp.Parent = root
				state.hoverBodyPos = bp
			end
			bp.Position = root.Position
		else
			if state.hoverBodyPos then
				state.hoverBodyPos:Destroy()
				state.hoverBodyPos = nil
			end
		end
	end)
end

local function findQuestNPC(rootPos)
	local bestPart = nil
	pcall(function()
		local bestDist = math.huge
		local char = getChar()
		local questWords = {"quest", "missao", "missão", "npc", "giver"}
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("Model") and obj ~= char then
				local hum = obj:FindFirstChildWhichIsA("Humanoid")
				local hrp = obj:FindFirstChild("HumanoidRootPart") or obj.PrimaryPart
				if hum and hrp and hum.Health > 0 and not Players:GetPlayerFromCharacter(obj) then
					local lowerName = string.lower(obj.Name)
					local matched = false
					for _, word in ipairs(questWords) do
						if string.find(lowerName, word, 1, true) then
							matched = true
							break
						end
					end
					local hasInteract = obj:FindFirstChildWhichIsA("ProximityPrompt", true) ~= nil or obj:FindFirstChildWhichIsA("ClickDetector", true) ~= nil
					if matched or hasInteract then
						local dist = (hrp.Position - rootPos).Magnitude
						if dist < bestDist then
							bestDist = dist
							bestPart = hrp
						end
					end
				end
			end
		end
	end)
	return bestPart
end

local function findBossTarget(rootPos)
	local targetModel, targetHum, targetHRP = nil, nil, nil
	pcall(function()
		local char = getChar()
		local priorityBosses = {"pink absorber", "moai", "obamid"}
		local bestPriority = nil
		local bestPriorityDist = math.huge
		local fallback = nil
		local fallbackDist = math.huge

		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("Model") and obj ~= char then
				local hum = obj:FindFirstChildWhichIsA("Humanoid")
				local hrp = obj:FindFirstChild("HumanoidRootPart") or obj.PrimaryPart
				if hum and hrp and hum.Health > 0 and not Players:GetPlayerFromCharacter(obj) then
					local lowerName = string.lower(obj.Name)
					local dist = (hrp.Position - rootPos).Magnitude
					local isPriority = false
					for _, bName in ipairs(priorityBosses) do
						if string.find(lowerName, bName, 1, true) then
							isPriority = true
							break
						end
					end
					if isPriority and dist < bestPriorityDist then
						bestPriorityDist = dist
						bestPriority = {obj, hum, hrp}
					elseif dist < fallbackDist then
						fallbackDist = dist
						fallback = {obj, hum, hrp}
					end
				end
			end
		end

		local chosen = bestPriority or fallback
		if chosen then
			targetModel, targetHum, targetHRP = chosen[1], chosen[2], chosen[3]
		end
	end)
	return targetModel, targetHum, targetHRP
end

local function findSoggaTarget(rootPos)
	local targetModel, targetHum, targetHRP = nil, nil, nil
	pcall(function()
		local char = getChar()
		local best = nil
		local bestDist = math.huge
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("Model") and obj ~= char then
				if string.find(string.lower(obj.Name), "sogga", 1, true) then
					local hum = obj:FindFirstChildWhichIsA("Humanoid")
					local hrp = obj:FindFirstChild("HumanoidRootPart") or obj.PrimaryPart
					if hum and hrp and hum.Health > 0 then
						local dist = (hrp.Position - rootPos).Magnitude
						if dist < bestDist then
							bestDist = dist
							best = {obj, hum, hrp}
						end
					end
				end
			end
		end
		if best then
			targetModel, targetHum, targetHRP = best[1], best[2], best[3]
		end
	end)
	return targetModel, targetHum, targetHRP
end

-- Loop 1: Farm de Level Auto (Ciclo Completo)
task.spawn(function()
	while true do
		pcall(function()
			if state.autoFarmLevel then
				local root = getRoot()
				if root then
					if not state.savedCFrame then
						state.savedCFrame = root.CFrame
					end

					local npcPart = findQuestNPC(root.Position)
					if npcPart then
						setHover(false)
						root.CFrame = npcPart.CFrame * CFrame.new(0, 0, -3.5)
						task.wait(0.2)
						pressKey(Enum.KeyCode.E, 0.08)
						task.wait(0.35)
						local getQuestBtn = findButtonByText({"get quest", "pegar missao", "pegar missão", "accept", "quest"})
						if getQuestBtn then
							clickGuiButton(getQuestBtn)
							task.wait(0.25)
						end
					end

					local bossModel, bossHum, bossHRP = findBossTarget(root.Position)
					if bossModel and bossHum and bossHRP then
						while state.autoFarmLevel and bossModel.Parent and bossHum.Health > 0 and bossHRP.Parent do
							root = getRoot()
							if not root then
								break
							end
							local hoverCF = CFrame.new(bossHRP.Position + Vector3.new(0, 8, 0), bossHRP.Position)
							setHover(true, hoverCF)
							virtualClick()
							pressKey(Enum.KeyCode.Z, 0.05)
							task.wait(1.2)
						end
					end

					setHover(false)
					root = getRoot()
					if root and state.savedCFrame then
						root.CFrame = state.savedCFrame
					end
				end
			else
				setHover(false)
				if state.savedCFrame then
					local root = getRoot()
					if root then
						root.CFrame = state.savedCFrame
					end
					state.savedCFrame = nil
				end
			end
		end)
		task.wait(0.25)
	end
end)

-- Loop 2: Farm Raça V2 (Sogga)
task.spawn(function()
	while true do
		pcall(function()
			if state.farmSogga then
				local root = getRoot()
				if root then
					local soggaModel, soggaHum, soggaHRP = findSoggaTarget(root.Position)
					if soggaModel and soggaHum and soggaHRP then
						local lastZ = 0
						while state.farmSogga and soggaModel.Parent and soggaHum.Health > 0 and soggaHRP.Parent do
							root = getRoot()
							if not root then
								break
							end
							root.CFrame = CFrame.new(soggaHRP.Position + Vector3.new(0, 6.5, 0), soggaHRP.Position)
							virtualClick()
							if os.clock() - lastZ >= 0.3 then
								lastZ = os.clock()
								task.spawn(function()
									pressKey(Enum.KeyCode.Z, 0.03)
								end)
							end
							task.wait()
						end
					end
				end
			end
		end)
		task.wait(0.15)
	end
end)

-- Loop 3: Gacha Automático (delay de 3 segundos)
task.spawn(function()
	while true do
		pcall(function()
			if state.autoGacha then
				local spinBtn = findButtonByText({"girar", "spin", "roll", "gacha"})
				if spinBtn then
					clickGuiButton(spinBtn)
				end
				task.wait(3)
			else
				task.wait(0.3)
			end
		end)
	end
end)

-- Loop 4: Noclip & Stats
RunService.Stepped:Connect(function()
	pcall(function()
		local char = player.Character
		if not char then
			return
		end

		if state.noclip then
			for _, part in ipairs(char:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CanCollide = false
				end
			end
		end

		local hum = char:FindFirstChildWhichIsA("Humanoid")
		if hum then
			if hum.WalkSpeed ~= state.walkSpeed then
				hum.WalkSpeed = state.walkSpeed
			end
			if hum.UseJumpPower then
				if hum.JumpPower ~= state.jumpPower then
					hum.JumpPower = state.jumpPower
				end
			else
				local targetHeight = state.jumpPower * 0.25
				if hum.JumpHeight ~= targetHeight then
					hum.JumpHeight = targetHeight
				end
			end
		end
	end)
end)

local function collectAllPowers()
	pcall(function()
		local root = getRoot()
		if not root then
			return
		end
		for _, item in ipairs(Workspace:GetDescendants()) do
			if item:IsA("Tool") then
				local handle = item:FindFirstChild("Handle") or item:FindFirstChildWhichIsA("BasePart", true)
				if handle and handle:IsA("BasePart") then
					if typeof(firetouchinterest) == "function" then
						firetouchinterest(root, handle, 0)
						task.wait(0.03)
						firetouchinterest(root, handle, 1)
					else
						root.CFrame = handle.CFrame
					end
				end
			end
		end
	end)
end

local function dropAllPowers()
	pcall(function()
		local char = getChar()
		if not char then
			return
		end
		local backpack = player:FindFirstChild("Backpack")
		local hum = char:FindFirstChildWhichIsA("Humanoid")

		local function dropTool(tool)
			if not tool or not tool:IsA("Tool") then
				return
			end
			if hum and tool.Parent ~= char then
				hum:EquipTool(tool)
				task.wait(0.08)
			end
			if tool.Parent == char then
				pressKey(Enum.KeyCode.Backspace, 0.05)
				task.wait(0.08)
			end
		end

		for _, child in ipairs(char:GetChildren()) do
			if child:IsA("Tool") then
				dropTool(child)
			end
		end

		if backpack then
			for _, child in ipairs(backpack:GetChildren()) do
				if child:IsA("Tool") then
					dropTool(child)
				end
			end
		end
	end)
end

local function spinGachaExact(amount)
	pcall(function()
		local count = math.clamp(tonumber(amount) or 1, 1, 25)
		task.spawn(function()
			for _ = 1, count do
				pcall(function()
					local spinBtn = findButtonByText({"girar", "spin", "roll", "gacha"})
					if spinBtn then
						clickGuiButton(spinBtn)
					else
						virtualClick()
					end
				end)
				task.wait(0.45)
			end
		end)
	end)
end

-- ==========================================
-- UI CONSTRUCTION (Glassmorphism / iOS Dark)
-- ==========================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "KamizinHubGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = CoreGui

local neonPurple = Color3.fromRGB(150, 50, 255)
local glassBg = Color3.fromRGB(15, 15, 20)
local cardBg = Color3.fromRGB(24, 24, 34)
local iosGreen = Color3.fromRGB(52, 199, 89)
local iosOff = Color3.fromRGB(72, 72, 84)

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.new(0, 540, 0, 340)
mainFrame.Position = UDim2.new(0.5, -270, 0.5, -170)
mainFrame.BackgroundColor3 = glassBg
mainFrame.BackgroundTransparency = 0.2
mainFrame.BorderSizePixel = 0
mainFrame.ClipsDescendants = true
mainFrame.Parent = screenGui

local mainCorner = Instance.new("UICorner")
mainCorner.CornerRadius = UDim.new(0, 12)
mainCorner.Parent = mainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = neonPurple
mainStroke.Thickness = 1.5
mainStroke.Transparency = 0.15
mainStroke.Parent = mainFrame

local topBar = Instance.new("Frame")
topBar.Name = "TopBar"
topBar.Size = UDim2.new(1, 0, 0, 42)
topBar.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
topBar.BackgroundTransparency = 0.25
topBar.BorderSizePixel = 0
topBar.Parent = mainFrame

local topCorner = Instance.new("UICorner")
topCorner.CornerRadius = UDim.new(0, 12)
topCorner.Parent = topBar

local titleLabel = Instance.new("TextLabel")
titleLabel.Name = "TitleLabel"
titleLabel.Size = UDim2.new(1, -100, 1, 0)
titleLabel.Position = UDim2.new(0, 16, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Text = "Kamizin Hub"
titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 17
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Parent = topBar

local titleGrad = Instance.new("UIGradient")
titleGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(200, 130, 255)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 50, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(235, 175, 255)),
})
titleGrad.Parent = titleLabel

local minBtn = Instance.new("TextButton")
minBtn.Name = "MinBtn"
minBtn.Size = UDim2.new(0, 30, 0, 26)
minBtn.Position = UDim2.new(1, -72, 0.5, -13)
minBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 48)
minBtn.BackgroundTransparency = 0.2
minBtn.Text = "—"
minBtn.TextColor3 = Color3.fromRGB(235, 235, 245)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.AutoButtonColor = false
minBtn.Parent = topBar

local minCorner = Instance.new("UICorner")
minCorner.CornerRadius = UDim.new(0, 12)
minCorner.Parent = minBtn

local minStroke = Instance.new("UIStroke")
minStroke.Color = neonPurple
minStroke.Thickness = 1
minStroke.Transparency = 0.4
minStroke.Parent = minBtn

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "CloseBtn"
closeBtn.Size = UDim2.new(0, 30, 0, 26)
closeBtn.Position = UDim2.new(1, -36, 0.5, -13)
closeBtn.BackgroundColor3 = Color3.fromRGB(48, 22, 34)
closeBtn.BackgroundTransparency = 0.2
closeBtn.Text = "✕"
closeBtn.TextColor3 = Color3.fromRGB(255, 110, 130)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 13
closeBtn.AutoButtonColor = false
closeBtn.Parent = topBar

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 12)
closeCorner.Parent = closeBtn

local closeStroke = Instance.new("UIStroke")
closeStroke.Color = neonPurple
closeStroke.Thickness = 1
closeStroke.Transparency = 0.4
closeStroke.Parent = closeBtn

pcall(function()
	local dragging = false
	local dragStart = nil
	local startPos = nil

	topBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = mainFrame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	topBar.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			if dragging and dragStart and startPos then
				local delta = input.Position - dragStart
				mainFrame.Position = UDim2.new(
					startPos.X.Scale,
					startPos.X.Offset + delta.X,
					startPos.Y.Scale,
					startPos.Y.Offset + delta.Y
				)
			end
		end
	end)
end)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	pcall(function()
		minimized = not minimized
		local goalSize = minimized and UDim2.new(0, 540, 0, 42) or UDim2.new(0, 540, 0, 340)
		TweenService:Create(mainFrame, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = goalSize}):Play()
	end)
end)

closeBtn.MouseButton1Click:Connect(function()
	pcall(function()
		state.autoFarmLevel = false
		state.farmSogga = false
		state.autoGacha = false
		state.noclip = false
		setHover(false)
		screenGui:Destroy()
	end)
end)

local bodyFrame = Instance.new("Frame")
bodyFrame.Name = "BodyFrame"
bodyFrame.Size = UDim2.new(1, 0, 1, -42)
bodyFrame.Position = UDim2.new(0, 0, 0, 42)
bodyFrame.BackgroundTransparency = 1
bodyFrame.Parent = mainFrame

local sidebar = Instance.new("Frame")
sidebar.Name = "Sidebar"
sidebar.Size = UDim2.new(0, 154, 1, -12)
sidebar.Position = UDim2.new(0, 8, 0, 6)
sidebar.BackgroundColor3 = glassBg
sidebar.BackgroundTransparency = 0.2
sidebar.BorderSizePixel = 0
sidebar.Parent = bodyFrame

local sidebarCorner = Instance.new("UICorner")
sidebarCorner.CornerRadius = UDim.new(0, 12)
sidebarCorner.Parent = sidebar

local sidebarStroke = Instance.new("UIStroke")
sidebarStroke.Color = neonPurple
sidebarStroke.Thickness = 1
sidebarStroke.Transparency = 0.35
sidebarStroke.Parent = sidebar

local sideList = Instance.new("UIListLayout")
sideList.Padding = UDim.new(0, 6)
sideList.SortOrder = Enum.SortOrder.LayoutOrder
sideList.Parent = sidebar

local sidePad = Instance.new("UIPadding")
sidePad.PaddingTop = UDim.new(0, 8)
sidePad.PaddingLeft = UDim.new(0, 8)
sidePad.PaddingRight = UDim.new(0, 8)
sidePad.Parent = sidebar

local contentArea = Instance.new("Frame")
contentArea.Name = "ContentArea"
contentArea.Size = UDim2.new(1, -178, 1, -12)
contentArea.Position = UDim2.new(0, 170, 0, 6)
contentArea.BackgroundTransparency = 1
contentArea.Parent = bodyFrame

local activeIndicator = Instance.new("Frame")
activeIndicator.Name = "ActiveIndicator"
activeIndicator.Size = UDim2.new(0, 4, 0, 22)
activeIndicator.Position = UDim2.new(0, 2, 0, 14)
activeIndicator.BackgroundColor3 = neonPurple
activeIndicator.BorderSizePixel = 0
activeIndicator.ZIndex = 3
activeIndicator.Parent = sidebar

local indCorner = Instance.new("UICorner")
indCorner.CornerRadius = UDim.new(1, 0)
indCorner.Parent = activeIndicator

local tabs = {}

local function createTab(id, icon, labelText, order)
	local page = Instance.new("ScrollingFrame")
	page.Name = "Page_" .. id
	page.Size = UDim2.new(1, 0, 1, 0)
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
