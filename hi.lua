getgenv().earthbladiprivate = {
    Controls = {
        CamlockKey = Enum.KeyCode.Q,
    },
    Targeting = {
        Camlock = {
            Enabled = true,
            PredictionX = 0,  
            PredictionY = 0.15,  
            PredictionZ = 0,  
            SmoothingValue = 0.04,
            TargetPart = "Head",
            OffsetX = 0,
            OffsetY = 0,
            OffsetZ = 0,
            
            -- НАСТРОЙКИ SHAKE (ТОЛЬКО ДЛЯ CAMLOCK) - СЛУЧАЙНАЯ ТРЯСКА
            Shake = {
                Enabled = false,  -- Включить/выключить тряску
                ShakeX = 1,   -- Максимальная тряска по оси X
                ShakeY = 1.3,   -- Максимальная тряска по оси Y
                ShakeZ = 1,   -- Максимальная тряска по оси Z
                UpdateRate = 17,  -- Частота обновления тряски (кадров)
            },
            
            JumpAdjustment = 7,
            FallAdjustment = 4,
            JumpSmoothing = 0.08,
            FallSmoothing = 0.08,
            PartMode = "Default",
            ClosestPartTarget = "All",
        },
    },
    SilentAim = {
        Enabled = true,
        PredictionEnabled = true,
        TargetPart = "Head",
        Radius = math.huge,
        RandomParts = {
            Enabled = false,
            Parts = {"Head", "UpperTorso", "LowerTorso"}
        },
        Prediction = {
            PredictionMode = "AutoSpeedPredict", -- "Default", "AutoSpeedPredict"
            Velocity_X = 0.0345,
            Velocity_Y = 0.02853,
            Velocity_Z = 0.0314,
            AutoSpeedPredict = {
                {min = 5, max = 10, value = 0.018},
                {min = 10, max = 15, value = 0.0265},
                {min = 15, max = 20, value = 0.0293},
                {min = 20, max = 25, value = 0.0296},
                {min = 25, max = 30, value = 0.0317},
                {min = 30, max = 35, value = 0.0327},
                {min = 35, max = 40, value = 0.0333},
                {min = 40, max = 45, value = 0.0342},
                {min = 45, max = 50, value = 0.0348},
                {min = 50, max = 55, value = 0.0354},
                {min = 55, max = 75, value = 0.036},
                {min = 75, max = 100, value = 0.0364},
                {min = 100, max = 135, value = 0.0397},
                {min = 135, max = 165, value = 0.042},
                {min = 165, max = 200, value = 0.044}
            }
        }
    },
    Checks = {
        DisableOnTargetDeath = true,
        DisableOnPlayerDeath = false,
        CheckIfKo = false,
    },
}

if not getgenv().Loaded then
    local uis = game:GetService("UserInputService")
    local Players = game:GetService("Players")
    local LocalPlayer = Players.LocalPlayer
    local Mouse = LocalPlayer:GetMouse()
    local Camera = workspace.CurrentCamera
    local RunService = game:GetService("RunService")

    local CamlockTarget = nil
    local CamlockToggle = false
    local LastFiredTick = 0
    local CurrentRandomPart = nil
    local CurrentShakeOffset = Vector3.new(0, 0, 0)
    local ShakeFrameCounter = 0

    local function GetClosestPlayer()
        local closest, minDist = nil, math.huge
        for _, plr in pairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
                local pos, visible = Camera:WorldToScreenPoint(plr.Character.HumanoidRootPart.Position)
                if visible then
                    local dist = (Vector2.new(pos.X, pos.Y) - Vector2.new(Mouse.X, Mouse.Y)).Magnitude
                    if dist < minDist then
                        closest, minDist = plr, dist
                    end
                end
            end
        end
        return closest
    end

    local function GetClosestPart(character, targetSettings)
        local camMode = targetSettings.PartMode
        local camTargetPart = targetSettings.TargetPart
        local closestPartTarget = targetSettings.ClosestPartTarget
        
        if camMode == "Default" then
            return character:FindFirstChild(camTargetPart)
        elseif camMode == "ClosestPoint" then
            local partsToCheck = {}
            
            if closestPartTarget == "All" then
                local allParts = {
                    "Head", "UpperTorso", "LowerTorso", "HumanoidRootPart",
                    "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm",
                    "LeftUpperArm", "RightUpperArm", "LeftFoot", "RightFoot",
                    "LeftLowerLeg", "RightLowerLeg", "LeftUpperLeg", "RightUpperLeg"
                }
                for _, partName in ipairs(allParts) do
                    local part = character:FindFirstChild(partName)
                    if part then
                        table.insert(partsToCheck, part)
                    end
                end
            else
                for partName in closestPartTarget:gmatch("[^,%s]+") do
                    local part = character:FindFirstChild(partName:trim())
                    if part then
                        table.insert(partsToCheck, part)
                    end
                end
            end
            
            if #partsToCheck == 0 then
                return character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head")
            end
            
            local closestPart, minDist = nil, math.huge
            for _, part in ipairs(partsToCheck) do
                local pos, visible = Camera:WorldToScreenPoint(part.Position)
                if visible then
                    local dist = (Vector2.new(pos.X, pos.Y) - Vector2.new(Mouse.X, Mouse.Y)).Magnitude
                    if dist < minDist then
                        closestPart, minDist = part, dist
                    end
                end
            end
            
            return closestPart or partsToCheck[1]
        end
        
        return character:FindFirstChild("Head")
    end

    local function GetPredictionValue(velocityMagnitude)
        local predictionSettings = getgenv().earthbladiprivate.SilentAim.Prediction
        
        if predictionSettings.PredictionMode == "Default" then
            return 1
        end
        
        local autoSpeedTable = predictionSettings.AutoSpeedPredict
        
        for _, range in ipairs(autoSpeedTable) do
            if velocityMagnitude >= range.min and velocityMagnitude <= range.max then
                return range.value
            end
        end
        
        -- Если скорость выше максимального диапазона
        if velocityMagnitude > autoSpeedTable[#autoSpeedTable].max then
            return autoSpeedTable[#autoSpeedTable].value
        end
        
        -- Если скорость ниже минимального диапазона
        return autoSpeedTable[1].value
    end

    local function UpdateShake()
        local shakeSettings = getgenv().earthbladiprivate.Targeting.Camlock.Shake
        
        if not shakeSettings.Enabled then
            CurrentShakeOffset = Vector3.new(0, 0, 0)
            return
        end
        
        ShakeFrameCounter = ShakeFrameCounter + 1
        
        -- Обновляем тряску через определенное количество кадров
        if ShakeFrameCounter >= shakeSettings.UpdateRate then
            ShakeFrameCounter = 0
            
            -- Генерируем случайную тряску с помощью math.random
            local shakeX = (math.random() * 2 - 1) * shakeSettings.ShakeX  -- От -ShakeX до +ShakeX
            local shakeY = (math.random() * 2 - 1) * shakeSettings.ShakeY  -- От -ShakeY до +ShakeY
            local shakeZ = (math.random() * 2 - 1) * shakeSettings.ShakeZ  -- От -ShakeZ до +ShakeZ
            
            CurrentShakeOffset = Vector3.new(shakeX, shakeY, shakeZ)
        end
    end

    local function Camlock()
        if CamlockToggle and CamlockTarget and CamlockTarget.Character then
            local char = CamlockTarget.Character
            local hum = char:FindFirstChild("Humanoid")
            
            if hum and hum.Health > 0 then
                local targetSettings = getgenv().earthbladiprivate.Targeting.Camlock
                local part = GetClosestPart(char, targetSettings)
                
                if part then
                    -- Обновляем тряску каждый кадр
                    UpdateShake()
                    
                    local predictionX = targetSettings.PredictionX
                    local predictionY = targetSettings.PredictionY
                    local predictionZ = targetSettings.PredictionZ
                    local smoothing = targetSettings.SmoothingValue
                    local jumpAdj = targetSettings.JumpAdjustment
                    local fallAdj = targetSettings.FallAdjustment
                    local jumpSmoothing = targetSettings.JumpSmoothing
                    local fallSmoothing = targetSettings.FallSmoothing
                    
                    local offsetX = targetSettings.OffsetX
                    local offsetY = targetSettings.OffsetY
                    local offsetZ = targetSettings.OffsetZ

                    -- Базовое предсказание
                    local pos = part.Position
                    pos += Vector3.new(part.Velocity.X * predictionX, part.Velocity.Y * predictionY, part.Velocity.Z * predictionZ)
                    
                    -- Добавляем обычные оффсеты
                    local offsetVector = Vector3.new(offsetX, offsetY, offsetZ)
                    local camCFrame = Camera.CFrame
                    local worldOffset = camCFrame:VectorToWorldSpace(offsetVector)
                    pos = pos + worldOffset
                    
                    -- ДОБАВЛЯЕМ СЛУЧАЙНУЮ ТРЯСКУ (ТОЛЬКО ДЛЯ CAMLOCK)
                    local worldShakeOffset = camCFrame:VectorToWorldSpace(CurrentShakeOffset)
                    pos = pos + worldShakeOffset

                    -- Используем HumanoidState для плавного применения adjustment
                    local humanoidState = hum:GetState()
                    
                    -- Определяем целевое смещение и сглаживание
                    local targetAdjustment = Vector3.new(0, 0, 0)
                    local targetSmoothing = smoothing
                    
                    if humanoidState == Enum.HumanoidStateType.Jumping then
                        targetAdjustment = Vector3.new(0, jumpAdj, 0)
                        targetSmoothing = jumpSmoothing
                    elseif humanoidState == Enum.HumanoidStateType.Freefall then
                        targetAdjustment = Vector3.new(0, fallAdj, 0)
                        targetSmoothing = fallSmoothing
                    end
                    
                    -- Инициализируем или получаем текущее смещение
                    if not CurrentAdjustment then
                        CurrentAdjustment = Vector3.new(0, 0, 0)
                    end
                    
                    -- Плавный переход к целевому смещению
                    local transitionSpeed = 1 * targetSmoothing
                    CurrentAdjustment = CurrentAdjustment:Lerp(targetAdjustment, transitionSpeed)
                    
                    -- Применяем плавное смещение к позиции
                    local finalPos = pos + CurrentAdjustment
                    
                    -- Плавное движение камеры
                    Camera.CFrame = Camera.CFrame:Lerp(CFrame.new(Camera.CFrame.Position, finalPos), targetSmoothing)
                end
            else
                -- Сбрасываем смещение если цель мертва
                CurrentAdjustment = nil
                CurrentShakeOffset = Vector3.new(0, 0, 0)
            end
        else
            -- Сбрасываем смещение при отключении камлока или потере цели
            CurrentAdjustment = nil
            CurrentShakeOffset = Vector3.new(0, 0, 0)
        end
    end

    RunService.RenderStepped:Connect(Camlock)

    uis.InputBegan:Connect(function(input, gpe)
        if gpe then return end
        if input.KeyCode == getgenv().earthbladiprivate.Controls.CamlockKey then
            CamlockToggle = not CamlockToggle
            CamlockTarget = CamlockToggle and GetClosestPlayer() or nil
            if CamlockToggle and CamlockTarget then
                local mode = getgenv().earthbladiprivate.Targeting.Camlock.PartMode
                local shakeEnabled = getgenv().earthbladiprivate.Targeting.Camlock.Shake.Enabled
                print("🔒 Camlock активирован на " .. CamlockTarget.Name .. " | Режим: " .. mode .. " | Shake: " .. tostring(shakeEnabled))
            else
                print("🔓 Camlock деактивирован")
            end
        end
    end)

    local grm = getrawmetatable(game)
    setreadonly(grm, false)
    local oldIndex = grm.__index

    grm.__index = function(self, key)
        if not checkcaller() and self == Mouse and getgenv().earthbladiprivate.SilentAim.Enabled then
            if CamlockToggle and CamlockTarget and CamlockTarget.Character then
                local silentAimSettings = getgenv().earthbladiprivate.SilentAim
                local camSettings = getgenv().earthbladiprivate.Targeting.Camlock
                local char = CamlockTarget.Character

                if getgenv().earthbladiprivate.Checks.DisableOnTargetDeath and (char.Humanoid.Health <= 0 or char:WaitForChild("BodyEffects")["K.O"].Value) then
                    CamlockTarget = nil
                    return
                end

                local targetPart
                local randomPartsEnabled = silentAimSettings.RandomParts.Enabled
                
                if randomPartsEnabled and silentAimSettings.RandomParts.Parts and #silentAimSettings.RandomParts.Parts > 0 then
                    targetPart = char:FindFirstChild(silentAimSettings.RandomParts.Parts[math.random(1, #silentAimSettings.RandomParts.Parts)])
                else
                    targetPart = GetClosestPart(char, camSettings)
                end

                if not targetPart then
                    targetPart = char:FindFirstChild(silentAimSettings.TargetPart)
                end

                if targetPart then
                    local predictedPos = targetPart.Position
                    if silentAimSettings.PredictionEnabled then
                        local predictionSettings = silentAimSettings.Prediction
                        local velocity = targetPart.Velocity
                        
                        if predictionSettings.PredictionMode == "AutoSpeedPredict" then
                            local velocityMagnitude = velocity.Magnitude
                            local predictionMultiplier = GetPredictionValue(velocityMagnitude)
                            
                            predictedPos += Vector3.new(
                                velocity.X * predictionSettings.Velocity_X * predictionMultiplier,
                                velocity.Y * predictionSettings.Velocity_Y * predictionMultiplier,
                                velocity.Z * predictionSettings.Velocity_Z * predictionMultiplier
                            )
                        else
                            predictedPos += Vector3.new(
                                velocity.X * predictionSettings.Velocity_X,
                                velocity.Y * predictionSettings.Velocity_Y,
                                velocity.Z * predictionSettings.Velocity_Z
                            )
                        end
                    end
                    
                    -- ДЛЯ SILENT AIM НЕ ДОБАВЛЯЕМ SHAKE - только обычные оффсеты
                    local offsetX = camSettings.OffsetX
                    local offsetY = camSettings.OffsetY
                    local offsetZ = camSettings.OffsetZ
                    local camCFrame = Camera.CFrame
                    local worldOffset = camCFrame:VectorToWorldSpace(Vector3.new(offsetX, offsetY, offsetZ))
                    predictedPos = predictedPos + worldOffset

                    if key == "Hit" then
                        return CFrame.new(predictedPos, predictedPos + (targetPart.Position - Camera.CFrame.Position).Unit)
                    elseif key == "Target" then
                        return targetPart
                    end
                end
            end
        end
        return oldIndex(self, key)
    end

    getgenv().Loaded = true
    print("✅ earthbladiprivate загружен! Настройки:")
    print("   - Режим Camlock: " .. getgenv().earthbladiprivate.Targeting.Camlock.PartMode)
    print("   - Режим Prediction: " .. getgenv().earthbladiprivate.SilentAim.Prediction.PredictionMode)
    print("   - Shake включен: " .. tostring(getgenv().earthbladiprivate.Targeting.Camlock.Shake.Enabled))
    print("   - Shake значения: X=" .. getgenv().earthbladiprivate.Targeting.Camlock.Shake.ShakeX .. 
          ", Y=" .. getgenv().earthbladiprivate.Targeting.Camlock.Shake.ShakeY .. 
          ", Z=" .. getgenv().earthbladiprivate.Targeting.Camlock.Shake.ShakeZ)
    print("   - Нажми " .. tostring(getgenv().earthbladiprivate.Controls.CamlockKey) .. " для активации")
    
else
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "earthbladiprivate",
        Text = "Updated",
        Duration = 0.1
    })
end
