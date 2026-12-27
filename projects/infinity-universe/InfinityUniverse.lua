-- Infinity Universe 0.1.4 | Creator: @BudanovPrime
-- WindUI (MIT): https://github.com/Footagesus/WindUI
local env = getgenv and getgenv() or _G
local previous = env.InfinityUniverse
if previous and type(previous.Unload) == "function" then previous.Unload() end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local player = Players.LocalPlayer
assert(player, "Infinity Universe: LocalPlayer unavailable")

local app = { alive = true, enabled = false, speed = 60 }
local DEFAULT_WIDTH, DEFAULT_HEIGHT = 480, 320
local MIN_WIDTH, MAX_WIDTH, MIN_HEIGHT, MAX_HEIGHT = 420, 700, 280, 500
-- Numerical guard, not a claim about Roblox's achievable physical speed.
-- Squared Vector3 components stay finite at this bound.
local MAX_FLIGHT_SPEED = 1e18
local function parseSpeed(value)
    local text = tostring(value):match("^%s*(.-)%s*$")
    local number = tonumber(text)
    if not number or number ~= number or number < 0 then return nil end
    if number == math.huge then
        -- Accept numeric overflow, but reject explicit inf/nan spellings.
        if not text:find("%d") or text:lower():find("inf", 1, true) then return nil end
        return MAX_FLIGHT_SPEED
    end
    return math.min(number, MAX_FLIGHT_SPEED)
end
local connections, flight, window = {}, nil, nil
local cleanupWindowInput
local function stopFlight()
    local old = flight
    flight = nil
    if not old then return end
    for _, item in ipairs(old.instances) do item:Destroy() end
    if old.humanoid.Parent then
        old.humanoid.PlatformStand = old.platformStand
        old.humanoid.AutoRotate = old.autoRotate
        if old.humanoid.Health > 0 and not old.platformStand then
            old.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
    end
    if old.root.Parent then
        old.root.AssemblyLinearVelocity = Vector3.zero
        old.root.AssemblyAngularVelocity = Vector3.zero
    end
end
function app.Unload()
    if not app.alive then return end
    app.alive = false
    app.enabled = false
    if cleanupWindowInput then cleanupWindowInput() end
    for _, connection in ipairs(connections) do connection:Disconnect() end
    table.clear(connections)
    stopFlight()
    if window and not window.Destroyed then window:Destroy() end
    if env.InfinityUniverse == app then env.InfinityUniverse = nil end
end
env.InfinityUniverse = app

local function startFlight(character, humanoid, root)
    local state = {
        character = character, humanoid = humanoid, root = root, instances = {},
        platformStand = humanoid.PlatformStand, autoRotate = humanoid.AutoRotate,
    }
    flight = state -- Track partial construction so startup errors can clean up.
    local function own(className)
        local item = Instance.new(className)
        table.insert(state.instances, item)
        return item
    end
    local attachment = own("Attachment")
    attachment.Name = "InfinityFlightAttachment"
    attachment.Parent = root
    local velocity = own("LinearVelocity")
    velocity.Name = "InfinityFlightVelocity"
    velocity.Attachment0 = attachment
    velocity.RelativeTo = Enum.ActuatorRelativeTo.World
    velocity.MaxForce = math.huge
    velocity.VectorVelocity = Vector3.zero
    velocity.Parent = root
    local orientation = own("AlignOrientation")
    orientation.Name = "InfinityFlightOrientation"
    orientation.Attachment0 = attachment
    orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
    orientation.MaxTorque = math.huge
    orientation.Responsiveness = 25
    orientation.CFrame = root.CFrame.Rotation
    orientation.Parent = root
    state.velocity, state.orientation = velocity, orientation
    humanoid.AutoRotate = false
    humanoid.PlatformStand = true
end

local ok, message = xpcall(function()
    local source = game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/d2c9bac5f96f997418d680d19cb759892542e492/dist/main.lua")
    local chunk, compileError = loadstring(source)
    assert(chunk, "WindUI: " .. tostring(compileError))
    local WindUI = chunk()
    window = WindUI:CreateWindow({
        Title = "Infinity Universe", Author = "@BudanovPrime", Icon = "infinity",
        Size = UDim2.fromOffset(DEFAULT_WIDTH, DEFAULT_HEIGHT), Theme = "Dark", NewElements = true,
        SideBarWidth = 160, MinSize = Vector2.new(MIN_WIDTH, MIN_HEIGHT), MaxSize = Vector2.new(MAX_WIDTH, MAX_HEIGHT),
        Resizable = false, AutoScale = false,
        ToggleKey = Enum.KeyCode.RightShift,
        OpenButton = { Title = "Infinity Universe", Icon = "infinity", Enabled = true, Draggable = true },
    })
    window:OnDestroy(function()
        window = nil
        app.Unload()
    end)
    local main = window.UIElements.Main
    local sliders, handles = {}, {}
    local drag, syncingAppearance = nil, false
    local appearance = { theme = "Тёмная", scale = 100, transparency = 0, width = DEFAULT_WIDTH, height = DEFAULT_HEIGHT }
    local appearanceControls = {}
    local palettes = {
        ["Тёмная"] = { base = "Dark", accent = Color3.fromRGB(0, 145, 255) },
        ["Светлая"] = { base = "Light", accent = Color3.fromRGB(0, 112, 220) },
        ["Океан"] = { base = "Dark", accent = Color3.fromRGB(0, 190, 185) },
        ["Фиолетовая"] = { base = "Dark", accent = Color3.fromRGB(165, 105, 255) },
    }
    appearance.accent = palettes[appearance.theme].accent

    local function registerSlider(slider)
        if slider.UIElements and slider.UIElements.SliderContainer then
            table.insert(sliders, slider.UIElements.SliderContainer)
        end
        return slider
    end
    local function contains(gui, point)
        if not gui or not gui.Parent or not gui.Visible then return false end
        local p, s = gui.AbsolutePosition, gui.AbsoluteSize
        return point.X >= p.X and point.Y >= p.Y and point.X <= p.X + s.X and point.Y <= p.Y + s.Y
    end
    local function visibleAt(gui, point)
        if not contains(gui, point) then return false end
        local parent = gui.Parent
        while parent and parent ~= main.Parent do
            if parent:IsA("GuiObject") then
                if not parent.Visible or (parent.ClipsDescendants and not contains(parent, point)) then return false end
            end
            parent = parent.Parent
        end
        return true
    end
    local function pointer(input)
        return Vector2.new(input.Position.X, input.Position.Y)
    end
    local function restoreButton()
        if drag and drag.button and drag.button.Parent then
            drag.button.Interactable = drag.wasInteractable
        end
    end
    local function endDrag()
        if not drag then return end
        restoreButton()
        drag = nil
    end
    cleanupWindowInput = endDrag
    local function syncDimensions()
        syncingAppearance = true
        if appearanceControls.width then appearanceControls.width:Set(appearance.width) end
        if appearanceControls.height then appearanceControls.height:Set(appearance.height) end
        syncingAppearance = false
    end
    local function setDimensions(width, height, immediate)
        appearance.width = math.clamp(math.floor(width + 0.5), MIN_WIDTH, MAX_WIDTH)
        appearance.height = math.clamp(math.floor(height + 0.5), MIN_HEIGHT, MAX_HEIGHT)
        local size = UDim2.fromOffset(appearance.width, appearance.height)
        if immediate then
            main.Size = size
            window.Size = size
        else
            window:SetSize(size)
        end
    end
    -- Large handles stay attached to the window, including after scaling or moving it.
    for _, side in ipairs({ -1, 1 }) do
        local handle = Instance.new("TextButton")
        handle.Name = side == -1 and "ResizeLeft" or "ResizeRight"
        handle.AnchorPoint = Vector2.new(side == -1 and 0 or 1, 1)
        handle.Position = UDim2.new(side == -1 and 0 or 1, side == -1 and 2 or -2, 1, -2)
        handle.Size = UDim2.fromOffset(30, 30)
        handle.BackgroundTransparency = 1
        handle.Text = side == -1 and "◣" or "◢"
        handle.TextSize = 19
        handle.TextColor3 = Color3.fromRGB(145, 155, 175)
        handle.TextTransparency = 0.2
        handle.AutoButtonColor = false
        handle.ZIndex = 1000
        handle.Parent = main
        table.insert(handles, { object = handle, side = side })
    end
    local topbar = main:FindFirstChild("Main") and main.Main:FindFirstChild("Topbar")
    local function controlAt(point)
        for _, slider in ipairs(sliders) do
            if visibleAt(slider, point) then return nil, true end
        end
        local button
        for _, obj in ipairs(main:GetDescendants()) do
            if (obj:IsA("TextBox") or obj:IsA("GuiButton")) and visibleAt(obj, point) then
                if obj:IsA("TextBox") then return nil, true end
                if not button or obj.ZIndex > button.ZIndex then button = obj end
            end
        end
        return button, false
    end
    table.insert(connections, Input.InputBegan:Connect(function(input)
        if drag or not app.alive or window.Closed or not main.Visible then return end
        local kind = input.UserInputType
        local left = kind == Enum.UserInputType.MouseButton1
        local right = kind == Enum.UserInputType.MouseButton2
        local touch = kind == Enum.UserInputType.Touch
        if not left and not right and not touch then return end
        local point = pointer(input)
        if not contains(main, point) then return end
        local side
        for _, handle in ipairs(handles) do
            if contains(handle.object, point) then side = handle.side break end
        end
        -- WindUI already handles the top bar. Text boxes and sliders retain their left-click gestures.
        if not side and not right and contains(topbar, point) then return end
        if touch and not side then return end
        local button, reserved
        if left and not side then
            button, reserved = controlAt(point)
            if reserved then return end
        end
        local scale = main.AbsoluteSize.X / math.max(main.Size.X.Offset, 1)
        if scale <= 0 then return end
        drag = {
            input = input, kind = kind, start = point, position = main.Position,
            size = Vector2.new(appearance.width, appearance.height), scale = scale,
            side = side, button = button, wasInteractable = button and button.Interactable,
            moved = false, origin = main.AbsolutePosition, extent = main.AbsoluteSize,
        }
    end))
    table.insert(connections, Input.InputChanged:Connect(function(input)
        local current = drag
        if not current then return end
        local touch = current.kind == Enum.UserInputType.Touch
        if (touch and input ~= current.input) or
            (not touch and input.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
        if window.Closed or not main.Visible then endDrag() return end
        local delta = pointer(input) - current.start
        if not current.moved and delta.Magnitude < 6 then return end
        if not current.moved then
            current.moved = true
            if current.button and current.button.Parent then current.button.Interactable = false end
        end
        if current.side then
            setDimensions(current.size.X + delta.X * current.side / current.scale,
                current.size.Y + delta.Y / current.scale, true)
            local dx = (appearance.width - current.size.X) * current.scale * current.side / 2
            local dy = (appearance.height - current.size.Y) * current.scale / 2
            local p = current.position
            main.Position = UDim2.new(p.X.Scale, p.X.Offset + dx, p.Y.Scale, p.Y.Offset + dy)
        else
            local p = current.position
            local camera = workspace.CurrentCamera
            local dx, dy = delta.X, delta.Y
            if camera then
                local viewport = camera.ViewportSize
                -- Keep the title area reachable even on a smaller screen.
                dx = math.clamp(dx, 80 - current.origin.X - current.extent.X, viewport.X - 80 - current.origin.X)
                dy = math.clamp(dy, -current.origin.Y, math.max(-current.origin.Y, viewport.Y - 40 - current.origin.Y))
            end
            main.Position = UDim2.new(p.X.Scale, p.X.Offset + dx, p.Y.Scale, p.Y.Offset + dy)
        end
        window.Position = main.Position
    end))
    table.insert(connections, Input.InputEnded:Connect(function(input)
        if not drag then return end
        local matching = input == drag.input or (drag.kind ~= Enum.UserInputType.Touch and input.UserInputType == drag.kind)
        if matching then
            local button, was = drag.button, drag.wasInteractable
            local moved, resized = drag.moved, drag.side ~= nil
            -- Keep a dragged button disabled until Roblox finishes dispatching the release.
            if moved and button and button.Parent then
                drag.button = nil
                task.defer(function() if button.Parent then button.Interactable = was end end)
            end
            endDrag()
            if resized then syncDimensions() end
        end
    end))
    table.insert(connections, Input.WindowFocusReleased:Connect(function()
        local resized = drag and drag.side ~= nil
        endDrag()
        if resized then syncDimensions() end
    end))
    local tab = window:Tab({ Title = "Полёт", Icon = "feather" })
    local flightToggle = tab:Toggle({
        Title = "Полёт", Value = false,
        Callback = function(value)
            if not app.alive then return end
            app.enabled = value == true
            if not app.enabled then stopFlight() end
        end,
    })
    local speedInput
    local syncingSpeed = false
    local speedSlider = registerSlider(tab:Slider({
        Title = "Скорость", Step = 1, IsTextbox = false,
        Value = { Min = 5, Max = 500, Default = 60 },
        Callback = function(value)
            if not app.alive then return end
            local number = parseSpeed(value)
            if not number then return end
            app.speed = math.clamp(number, 5, 500)
            if speedInput then
                syncingSpeed = true
                speedInput:Set(tostring(app.speed))
                syncingSpeed = false
            end
        end,
    }))
    speedInput = tab:Input({
        Title = "Точная скорость", Value = "60", Placeholder = "Например: 1200",
        Callback = function(value)
            if not app.alive or syncingSpeed then return end
            local number = parseSpeed(value)
            if number then
                app.speed = number
                if number == MAX_FLIGHT_SPEED then
                    WindUI:Notify({ Title = "Скорость", Content = "Применён числовой предел: 1e18", Duration = 3 })
                end
            elseif tostring(value):match("%S") then
                WindUI:Notify({ Title = "Скорость", Content = "Введите неотрицательное число", Duration = 3 })
            end
        end,
    })
    function app.Reset()
        if not app.alive then return end
        app.enabled = false
        stopFlight()
        app.speed = 60
        flightToggle:Set(false)
        speedSlider:Set(60)
        syncingSpeed = true
        speedInput:Set("60")
        syncingSpeed = false
    end
    local customization = window:Tab({ Title = "Кастомизация", Icon = "palette" })
    local function applyTheme()
        local palette = palettes[appearance.theme]
        local theme = table.clone(WindUI:GetThemes()[palette.base])
        theme.Name = "InfinityUniverseCustom"
        theme.Primary, theme.Slider, theme.Checkbox = appearance.accent, appearance.accent, appearance.accent
        WindUI:AddTheme(theme)
        WindUI:SetTheme(theme.Name)
    end
    local function applyScale()
        window:SetUIScale(appearance.scale / 100)
    end
    local function applyTransparency()
        window:SetBackgroundTransparency(appearance.transparency / 100)
    end
    appearanceControls.theme = customization:Dropdown({
        Title = "Тема", Values = { "Тёмная", "Светлая", "Океан", "Фиолетовая" }, Value = "Тёмная",
        Callback = function(value)
            if syncingAppearance or not app.alive or not palettes[value] then return end
            appearance.theme, appearance.accent = value, palettes[value].accent
            applyTheme()
            syncingAppearance = true
            if appearanceControls.accent then appearanceControls.accent:Set(appearance.accent) end
            syncingAppearance = false
        end,
    })
    appearanceControls.accent = customization:Colorpicker({
        Title = "Цвет акцента", Default = appearance.accent,
        Callback = function(color)
            if syncingAppearance or not app.alive or typeof(color) ~= "Color3" then return end
            appearance.accent = color
            applyTheme()
        end,
    })
    appearanceControls.scale = registerSlider(customization:Slider({
        Title = "Масштаб интерфейса", Step = 5, Value = { Min = 70, Max = 130, Default = 100 },
        Callback = function(value)
            if syncingAppearance or not app.alive then return end
            local number = tonumber(value)
            if number then appearance.scale = math.clamp(number, 70, 130) applyScale() end
        end,
    }))
    appearanceControls.transparency = registerSlider(customization:Slider({
        Title = "Прозрачность фона", Step = 5, Value = { Min = 0, Max = 70, Default = 0 },
        Callback = function(value)
            if syncingAppearance or not app.alive then return end
            local number = tonumber(value)
            if number then appearance.transparency = math.clamp(number, 0, 70) applyTransparency() end
        end,
    }))
    appearanceControls.width = registerSlider(customization:Slider({
        Title = "Ширина окна", Step = 5, Value = { Min = MIN_WIDTH, Max = MAX_WIDTH, Default = DEFAULT_WIDTH },
        Callback = function(value)
            if syncingAppearance or not app.alive then return end
            local number = tonumber(value)
            if number then setDimensions(number, appearance.height, false) end
        end,
    }))
    appearanceControls.height = registerSlider(customization:Slider({
        Title = "Высота окна", Step = 5, Value = { Min = MIN_HEIGHT, Max = MAX_HEIGHT, Default = DEFAULT_HEIGHT },
        Callback = function(value)
            if syncingAppearance or not app.alive then return end
            local number = tonumber(value)
            if number then setDimensions(appearance.width, number, false) end
        end,
    }))
    local function resetAppearance()
        syncingAppearance = true
        appearance.theme, appearance.accent = "Тёмная", palettes["Тёмная"].accent
        appearance.scale, appearance.transparency = 100, 0
        setDimensions(DEFAULT_WIDTH, DEFAULT_HEIGHT, false)
        applyTheme()
        applyScale()
        applyTransparency()
        appearanceControls.theme:Select(appearance.theme)
        appearanceControls.accent:Set(appearance.accent)
        appearanceControls.scale:Set(100)
        appearanceControls.transparency:Set(0)
        appearanceControls.width:Set(DEFAULT_WIDTH)
        appearanceControls.height:Set(DEFAULT_HEIGHT)
        window:SetToTheCenter()
        window.Position = UDim2.new(0.5, 0, 0.5, 0)
        syncingAppearance = false
    end
    customization:Button({
        Title = "По центру", Icon = "scan",
        Callback = function()
            if app.alive then
                endDrag()
                window:SetToTheCenter()
                window.Position = UDim2.new(0.5, 0, 0.5, 0)
            end
        end,
    })
    customization:Button({
        Title = "Сбросить оформление", Icon = "rotate-ccw",
        Callback = function() if app.alive then resetAppearance() end end,
    })
    local settings = window:Tab({ Title = "Настройки", Icon = "settings" })
    settings:Button({
        Title = "Сбросить настройки", Icon = "rotate-ccw",
        Callback = function() app.Reset() end,
    })
    settings:Button({
        Title = "Выгрузить скрипт", Icon = "power",
        Callback = function() app.Unload() end,
    })
    local function down(key) return Input:IsKeyDown(key) and 1 or 0 end
    table.insert(connections, player.CharacterRemoving:Connect(stopFlight))
    table.insert(connections, RunService.Heartbeat:Connect(function()
        if not app.alive or not app.enabled then return end
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not humanoid or humanoid.Health <= 0 or not root or root.Anchored then
            stopFlight()
            return
        end
        if flight and (flight.character ~= character or flight.root ~= root or flight.humanoid ~= humanoid
            or not flight.velocity.Parent or not flight.orientation.Parent) then stopFlight() end
        if not flight then startFlight(character, humanoid, root) end
        local camera = workspace.CurrentCamera
        local direction = Vector3.zero
        if camera and not Input:GetFocusedTextBox() then
            direction = camera.CFrame.LookVector * (down(Enum.KeyCode.W) - down(Enum.KeyCode.S))
                + camera.CFrame.RightVector * (down(Enum.KeyCode.D) - down(Enum.KeyCode.A))
                + Vector3.yAxis * (down(Enum.KeyCode.Space) - down(Enum.KeyCode.LeftControl) - down(Enum.KeyCode.RightControl))
            if direction.Magnitude > 1 then direction = direction.Unit end
        end
        flight.velocity.VectorVelocity = direction * app.speed
        if camera then flight.orientation.CFrame = camera.CFrame.Rotation end
    end))
end, debug.traceback)
if not ok then
    app.Unload()
    error("Infinity Universe startup failed: " .. tostring(message), 0)
end
