local buffers = setmetatable({}, {__index = function(_, k) return k end})

NET = (function()
    local Packets = require(game:GetService("ReplicatedStorage"):WaitForChild("packets"))

    local function convertToString(inputData)
        if type(inputData) == "string" then return inputData end
        if typeof(inputData) == "buffer" then return buffer.tostring(inputData) end
    end

    local netShim = {}

    function netShim.FireServer(_, dataBuffer, actionsList)
        local bufferType = convertToString(dataBuffer)

        if bufferType == "base" then
            if type(actionsList) ~= "table" then return end

            for _, primaryAction in ipairs(actionsList) do
                if type(primaryAction) == "table" then
                    pcall(function()
                        Packets.use.send(primaryAction)
                    end)
                end
            end

        elseif bufferType == "grabball" then
            pcall(function()
                if Packets.findBall then
                    Packets.findBall.send()
                else
                    Packets.use.send({"tackle"})
                end
            end)
        end
    end

    netShim.fireServer = netShim.FireServer
    return netShim
end)()
workspace.map.gkbarriar.Abarriar.CanCollide = false
workspace.map.gkbarriar.Bbarriar.CanCollide = false
workspace.map.Agoal.CanCollide = false
workspace.map.Bgoal.CanCollide = false

local ReplicatedStorage = game.ReplicatedStorage

local plr = game.Players.LocalPlayer
local rep = game:GetService("ReplicatedStorage")
local remote = rep:WaitForChild("Network"):WaitForChild("NetworkSystem"):WaitForChild("Reliable")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local kjFolder = rep.Resources.KJ

local KJVFX = require(rep.client.replication.otherReplication.KJVFX)
local mainreplication = require(rep.client.replication.mainreplication)
local soundUtil = require(rep.util.soundUtil)

local stopped = false
local buffers = buffers

if getgenv().HBM == nil then getgenv().HBM = false end
if type(getgenv().HBM) == "number" then
    getgenv().HBM = math.clamp(getgenv().HBM, 5, 80)
end

local kjPreload = nil

for _, v in pairs(workspace:GetChildren()) do
    if v.Name == "KJ_Preload" then v:Destroy() end
end

local kj = kjFolder["Unlimited Flexworks"]
kj.Archivable = true
kjPreload = kj:Clone()
kjPreload.Name = "KJ_Preload"
kjPreload.Parent = workspace

for _, v in pairs(kjPreload:GetDescendants()) do
    if v:IsA("BasePart") then
        v.CFrame = CFrame.new(0, -500, 0)
        v.Anchored = true
    end
end

local function HasBall()
    return plr.Character and plr.Character:FindFirstChild("Ball")
end

local function Stunned()
    return plr.Character and plr.Character.state.stun.Value
end

local function CancelMove()
    local char = plr.Character
    if char and not char.state.stun.Value then
        char.state.stun.Value = true
        task.wait(0.04)
        char.state.stun.Value = false
    end
end

local function IsOnCD(name)
    local hotbar = plr.PlayerGui:FindFirstChild("Hotbar")
    if not hotbar then return false end
    local btn = hotbar.Backpack.Hotbar:FindFirstChild(name)
    if btn and btn:FindFirstChild("Cooldown") then
        return btn.Cooldown.Visible
    end
    return false
end

local function DoCD(name, duration)
    local hotbar = plr.PlayerGui:FindFirstChild("Hotbar")
    if not hotbar then return end
    local btn = hotbar.Backpack.Hotbar:FindFirstChild(name)
    if btn and btn:FindFirstChild("Cooldown") then
        btn.Cooldown.Visible = true
        btn.Cooldown.Size = UDim2.new(1, 0, -1, 0)
        TweenService:Create(btn.Cooldown, TweenInfo.new(duration, Enum.EasingStyle.Linear), {Size = UDim2.new(1, 0, 0, 0)}):Play()
        task.delay(duration, function() btn.Cooldown.Visible = false end)
    end
end

local lastGoal = 0
local goalCooldown = 30

local function Handball()
    local char = plr.Character
    if not char or Stunned() or not HasBall() or IsOnCD("skill1") then return end
    CancelMove()
    DoCD("skill1", 4)
    local humanoid = char.Humanoid
    local root = char.HumanoidRootPart
    pcall(function() soundUtil:play(kjFolder.Pass.sfx, root) end)
    local track = humanoid:LoadAnimation(kjFolder.Pass.Animation)
    track.Priority = Enum.AnimationPriority.Action4
    track:Play()
    task.delay(1, function() pcall(function() KJVFX.KJHandball(char) end) end)
    task.delay(0.3, function() NET:FireServer(buffer.fromstring(buffers["base"]), {{"skill2"}}) end)
end

local function SignatureDribble()
    local char = plr.Character
    if not char or Stunned() or not HasBall() or IsOnCD("skill2") then return end
    CancelMove()
    DoCD("skill2", 8)

    local humanoid = char.Humanoid
    local root = char.HumanoidRootPart

    local anim = Instance.new("Animation")
    anim.AnimationId = "rbxassetid://137498651201631"
    local track = humanoid:LoadAnimation(anim)
    track.Priority = Enum.AnimationPriority.Action4
    track:Play()

    task.delay(0, function()
        if not char or not char.Parent then return end
        pcall(function() KJVFX.KJSignatureDribble(char) end)
    end)
end

local function StoicBomb()
    local char = plr.Character
    if not char or Stunned() or IsOnCD("skill3") then return end
    if HasBall() then return end

    local ball = workspace.Terrain:FindFirstChild("Ball")
    if not ball then return end

    local root = char.HumanoidRootPart
    local dist = (root.Position - ball.Position).Magnitude
    if dist > 1050 then return end

    CancelMove()
    DoCD("skill3", 0.8)

    local humanoid = char.Humanoid
    local originalCF = root.CFrame
    local grabbedByHBM = false

    if getgenv().HBM and type(getgenv().HBM) == "number" then
        local hbmSize = getgenv().HBM
        if dist <= hbmSize then
            NET:FireServer(buffer.fromstring(buffers["grabball"]))
            task.wait(0.15)
            if HasBall() then
                grabbedByHBM = true
            end
        end
    end

    if not grabbedByHBM then
        local grabbed = false
        local timeout = 0
        local maxTimeout = 300

        while not grabbed and timeout < maxTimeout do
            local currentBall = workspace.Terrain:FindFirstChild("Ball")
            if not currentBall then
                root.CFrame = originalCF
                return
            end

            local targetPos = currentBall.Position + Vector3.new(0, 2, 0)
            root.CFrame = CFrame.new(targetPos, targetPos + Vector3.new(0, 0, -1))
            root.AssemblyLinearVelocity = Vector3.zero

            task.wait(0.1)
            NET:FireServer(buffer.fromstring(buffers["grabball"]))
            task.wait(0.05)

            if HasBall() then
                grabbed = true
                break
            end

            timeout = timeout + 1
        end

        if not grabbed then
            root.CFrame = originalCF
            return
        end
    end

    DoCD("skill3", 15)

    plr:SetAttribute("style", "KJ")
    char.state.stun.Value = true
    humanoid.WalkSpeed = 0
    root.Anchored = true

    local anim = Instance.new("Animation")
    anim.AnimationId = "rbxassetid://123647065656341"
    local track = humanoid:LoadAnimation(anim)
    track.Priority = Enum.AnimationPriority.Action4
    track:Play()

    pcall(function()
        require(rep.client.replication).KJStoicBomb(char)
    end)

    task.wait(3)

    pcall(function() track:Stop() end)
    root.Anchored = false
    humanoid.WalkSpeed = 40
    char.state.stun.Value = false
end

local function Dropkick()
    local char = plr.Character
    if not char or Stunned() or IsOnCD("skill4") then return end

    CancelMove()
    DoCD("skill4", 10)
    local humanoid = char.Humanoid
    local root = char.HumanoidRootPart
    char.state.stun.Value = true

    pcall(function() soundUtil:play(kjFolder["20-20-20 Dropkick"].DropkickUse, root) end)

    local track = humanoid:LoadAnimation(kjFolder["20-20-20 Dropkick"].Use)
    track.Priority = Enum.AnimationPriority.Action4
    track:Play()

    task.spawn(function() pcall(function() KJVFX.KJDropkick(char, char) end) end)

    task.delay(6.97, function()
        if char and char.state then
            char.state.stun.Value = false
        end
    end)
end

local function UnlimitedFlexworks()
    local char = plr.Character
    if not char or not HasBall() or IsOnCD("skill5") then return end
    if tick() - lastGoal < goalCooldown then return end

    CancelMove()
    lastGoal = tick()
    DoCD("skill5", goalCooldown)

    local humanoid = char.Humanoid
    local root = char.HumanoidRootPart
    local kj = kjFolder["Unlimited Flexworks"]

    local music = Instance.new("Sound")
    music.SoundId = "rbxassetid://114816321415107"
    music.Volume = 3.5
    music.MaxDistance = 10000
    music.MinDistance = 10
    music.Parent = root
    music:Play()
    Debris:AddItem(music, 30)

    plr:SetAttribute("style", "KJ")
    humanoid.WalkSpeed = 0
    root.Anchored = true
    root.CFrame = root.CFrame + Vector3.new(0, 60, 0)

    pcall(function() humanoid:LoadAnimation(kj.Animation):Play() end)
    pcall(function() require(rep.client.replication).KJUnlimitedFlexworks(char) end)

    task.wait(29)

    root.CFrame = root.CFrame - Vector3.new(0, 30, 0)
    root.Anchored = false

    local originalCFrame = root.CFrame
    local goal = plr.Team.Name == "A" and workspace.map.Bgoal or workspace.map.Agoal
    local barriar = plr.Team.Name == "A" and workspace.map.gkbarriar.Bbarriar or workspace.map.gkbarriar.Abarriar

    if barriar then
        barriar.CanCollide = false
    end
    if goal then
        goal.CanCollide = false
    end

    if goal and HasBall() then
        root.CFrame = goal.CFrame
        repeat task.wait() until (root.Position - goal.Position).Magnitude < 5
        task.wait(0.1)
        NET:FireServer(buffer.fromstring(buffers["base"]), {{"kick", 20, false, vector.create(0, 1, 0)}})
        root.CFrame = originalCFrame
    end

    humanoid.WalkSpeed = 40
end

local kjFlowOnCD = false
local kjFlowSound = nil

local function KJFlow()
    local char = plr.Character
    if not char or Stunned() or kjFlowOnCD then return end
    if HasBall() then return end

    kjFlowOnCD = true
    char.state.stun.Value = true

    local humanoid = char.Humanoid
    local root = char.HumanoidRootPart

    plr:SetAttribute("style", "KJ")

    local originalSpeed = humanoid.WalkSpeed
    humanoid.WalkSpeed = 0

    local track = humanoid:LoadAnimation(kjFolder["Off Ball Flow"].User)
    track.Priority = Enum.AnimationPriority.Action4
    track:Play()

    task.spawn(function()
        pcall(function() KJVFX.KJOffBallAwk(char) end)
    end)

    if kjFlowSound and kjFlowSound.IsPlaying then
        kjFlowSound:Stop()
        kjFlowSound:Destroy()
    end

    kjFlowSound = Instance.new("Sound")
    kjFlowSound.SoundId = "rbxassetid://81612016582519"
    kjFlowSound.Volume = 3
    kjFlowSound.MaxDistance = 10000
    kjFlowSound.MinDistance = 10
    kjFlowSound.Parent = root
    kjFlowSound:Play()

    task.delay(7.98, function()
        char.state.stun.Value = false
        humanoid.WalkSpeed = originalSpeed or 40
        kjFlowOnCD = false
    end)
end

local function Setup(char)
    if stopped then return end
    repeat task.wait() until plr.Team ~= game.Teams.lobby
    task.wait(0.1)
    local hotbar = plr.PlayerGui:WaitForChild("Hotbar")
    local buttons = hotbar.Backpack.Hotbar

    buttons.skill1.Base.MouseButton1Down:Connect(Handball)
    buttons.skill2.Base.MouseButton1Down:Connect(SignatureDribble)
    buttons.skill3.Base.MouseButton1Down:Connect(StoicBomb)
    buttons.skill4.Base.MouseButton1Down:Connect(Dropkick)
    buttons.skill5.Base.MouseButton1Down:Connect(UnlimitedFlexworks)

    buttons.skill1.Base.ToolName.Text = "Handball"
    buttons.skill2.Base.ToolName.Text = "Signature Dribble"
    buttons.skill3.Base.ToolName.Text = "Stoic Bomb"
    buttons.skill4.Base.ToolName.Text = "20-20-20 Drop-Kick"
    buttons.skill5.Base.ToolName.Text = "Unlimited Flex Shots"

    buttons.skill1.Base.Reuse.Text = "Ball"
    buttons.skill2.Base.Reuse.Text = "Ball"
    buttons.skill3.Base.Reuse.Text = "Off Ball"
    buttons.skill4.Base.Reuse.Text = "Off Ball"
    buttons.skill5.Base.Reuse.Text = "Ball"

    for i = 1, 5 do
        buttons["skill"..i].Base.Reuse.Visible = true
        buttons["skill"..i].Visible = true
    end

    pcall(function()
        hotbar.MagicHealth.Awakening.Text = "20 Series"
        hotbar.MagicHealth.Health.Frame.UIGradient.Color = ColorSequence.new{
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 0, 0))
        }
    end)

    char:GetAttributeChangedSignal("FlowActive"):Connect(function()
        if char:GetAttribute("FlowActive") == true and not stopped then
            char:SetAttribute("FlowActive", false)
            KJFlow()
        end
    end)
end

Setup(plr.Character)
plr.CharacterAdded:Connect(function(char)
    lastGoal = 0
    task.wait(1)
    Setup(char)
end)

UserInputService.InputBegan:Connect(function(input, bg)
    if bg or stopped then return end
    if input.KeyCode == Enum.KeyCode.One then Handball()
    elseif input.KeyCode == Enum.KeyCode.Two then SignatureDribble()
    elseif input.KeyCode == Enum.KeyCode.Three then StoicBomb()
    elseif input.KeyCode == Enum.KeyCode.Four then Dropkick()
    elseif input.KeyCode == Enum.KeyCode.Five then UnlimitedFlexworks()
    elseif input.KeyCode == Enum.KeyCode.G then KJFlow()
    elseif input.KeyCode == Enum.KeyCode.F4 then
        stopped = true
        if kjFlowSound then
            kjFlowSound:Stop()
            kjFlowSound:Destroy()
            kjFlowSound = nil
        end
        print("stopped")
    end
end)

game.StarterGui:SetCore("SendNotification", {
    Title = "Moveset",
    Text = "KJ Moveset loaded!",
    Duration = 5,
    Button1 = "Ok",
})

print("KJ Moveset loaded!")
