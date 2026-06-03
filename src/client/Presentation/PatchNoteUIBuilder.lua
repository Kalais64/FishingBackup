-- PatchNoteUIBuilder.lua
-- Membuat UI Patch Note di panel Settings

local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local PatchNoteConfig = require(RS:WaitForChild("Modules"):WaitForChild("PatchNoteConfig"))

local PatchNoteUIBuilder = {}

-- Warna tema yang selaras dengan GraphicsController
local C = {
    BG        = Color3.fromRGB(20, 20, 23),
    Panel     = Color3.fromRGB(27, 27, 32),
    Card      = Color3.fromRGB(36, 36, 43),
    CardHover = Color3.fromRGB(43, 43, 51),
    Border    = Color3.fromRGB(50, 50, 60),
    Accent    = Color3.fromRGB(70, 130, 255),
    Text      = Color3.fromRGB(255, 255, 255),
    TextSub   = Color3.fromRGB(155, 155, 170),
}

local function mkCorner(parent, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 8)
    c.Parent = parent
    return c
end

local function mkStroke(parent, col, thick)
    local s = Instance.new("UIStroke")
    s.Color = col or C.Border
    s.Thickness = thick or 1.5
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

local function mkTSC(parent, mx, mn)
    local tc = Instance.new("UITextSizeConstraint")
    tc.MaxTextSize = mx or 18
    tc.MinTextSize = mn or 6
    tc.Parent = parent
    return tc
end

local function mkLabel(parent, text, font, color, size, pos, xalign)
    local l                  = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Text                   = text or ""
    l.Font                   = font or Enum.Font.Gotham
    l.TextColor3             = color or C.Text
    l.TextScaled             = true
    l.TextXAlignment         = xalign or Enum.TextXAlignment.Left
    l.TextYAlignment         = Enum.TextYAlignment.Center
    l.Size                   = size or UDim2.new(1, 0, 1, 0)
    l.Position               = pos or UDim2.new(0, 0, 0, 0)
    l.Parent                 = parent
    return l
end

function PatchNoteUIBuilder.Build(parentPanel)
    if not parentPanel then return end

    -- Container tombol di pojok bawah
    local btnContainer = Instance.new("Frame")
    btnContainer.Name = "PatchNoteBtnContainer"
    btnContainer.Size = UDim2.new(0.25, 0, 0.06, 0)
    btnContainer.Position = UDim2.new(0.02, 0, 0.92, 0) -- Pojok kiri bawah panel Settings
    btnContainer.BackgroundColor3 = C.Card
    btnContainer.BorderSizePixel = 0
    btnContainer.Parent = parentPanel
    mkCorner(btnContainer, 6)
    mkStroke(btnContainer, C.Border, 1)

    -- Label teks "Patch Notes"
    local btnText = mkLabel(btnContainer, "Patch Notes: " .. PatchNoteConfig.CurrentVersion, Enum.Font.GothamBold,
        C.TextSub, UDim2.new(1, 0, 1, 0), UDim2.new(0, 0, 0, 0), Enum.TextXAlignment.Center)
    mkTSC(btnText, 14, 8)

    -- Tombol interaktif (Overlay)
    local openBtn = Instance.new("TextButton")
    openBtn.Size = UDim2.new(1, 0, 1, 0)
    openBtn.BackgroundTransparency = 1
    openBtn.Text = ""
    openBtn.ZIndex = 2
    openBtn.Parent = btnContainer

    -- Hover effect
    openBtn.MouseEnter:Connect(function()
        TweenService:Create(btnContainer, TweenInfo.new(0.15), { BackgroundColor3 = C.CardHover }):Play()
        TweenService:Create(btnText, TweenInfo.new(0.15), { TextColor3 = C.Text }):Play()
    end)
    openBtn.MouseLeave:Connect(function()
        TweenService:Create(btnContainer, TweenInfo.new(0.15), { BackgroundColor3 = C.Card }):Play()
        TweenService:Create(btnText, TweenInfo.new(0.15), { TextColor3 = C.TextSub }):Play()
    end)

    -- Popup Container (Hidden default)
    local popupFrame = Instance.new("Frame")
    popupFrame.Name = "PatchNotePopup"
    popupFrame.Size = UDim2.new(0.8, 0, 0.8, 0)
    popupFrame.Position = UDim2.new(0.1, 0, 0.1, 0)
    popupFrame.BackgroundColor3 = C.Panel
    popupFrame.Visible = false
    popupFrame.ZIndex = 50
    popupFrame.Parent = parentPanel
    mkCorner(popupFrame, 10)
    mkStroke(popupFrame, C.Accent, 2)

    -- UIListLayout untuk Popup
    local listLayout = Instance.new("UIListLayout")
    listLayout.SortOrder = Enum.SortOrder.LayoutOrder
    listLayout.Padding = UDim.new(0, 10)
    listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    listLayout.Parent = popupFrame

    local padding = Instance.new("UIPadding")
    padding.PaddingTop = UDim.new(0.05, 0)
    padding.PaddingBottom = UDim.new(0.05, 0)
    padding.PaddingLeft = UDim.new(0.05, 0)
    padding.PaddingRight = UDim.new(0.05, 0)
    padding.Parent = popupFrame

    -- Header Popup
    local popupHeader = Instance.new("Frame")
    popupHeader.Size = UDim2.new(1, 0, 0.1, 0)
    popupHeader.BackgroundTransparency = 1
    popupHeader.LayoutOrder = 1
    popupHeader.Parent = popupFrame

    local titleLbl = mkLabel(popupHeader, "Game Patch Notes", Enum.Font.GothamBold, C.Accent, UDim2.new(0.8, 0, 1, 0),
        UDim2.new(0, 0, 0, 0), Enum.TextXAlignment.Left)
    mkTSC(titleLbl, 24, 12)

    local closePopupBtn = Instance.new("TextButton")
    closePopupBtn.Size = UDim2.new(0.15, 0, 0.8, 0)
    closePopupBtn.Position = UDim2.new(0.85, 0, 0.1, 0)
    closePopupBtn.BackgroundColor3 = Color3.fromRGB(237, 66, 69)
    closePopupBtn.Text = "X"
    closePopupBtn.Font = Enum.Font.GothamBold
    closePopupBtn.TextColor3 = C.Text
    closePopupBtn.TextScaled = true
    closePopupBtn.LayoutOrder = 2
    closePopupBtn.Parent = popupHeader
    mkCorner(closePopupBtn, 6)
    mkTSC(closePopupBtn, 16, 8)

    -- ScrollFrame untuk isi Patch Notes
    local scrollFrame = Instance.new("ScrollingFrame")
    scrollFrame.Size = UDim2.new(1, 0, 0.85, 0)
    scrollFrame.BackgroundTransparency = 1
    scrollFrame.ScrollBarImageColor3 = C.TextSub
    scrollFrame.ScrollBarThickness = 6
    scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0) -- Auto adjust
    scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scrollFrame.LayoutOrder = 3
    scrollFrame.Parent = popupFrame

    local scrollLayout = Instance.new("UIListLayout")
    scrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
    scrollLayout.Padding = UDim.new(0, 15)
    scrollLayout.Parent = scrollFrame

    -- Generate konten Patch Notes
    for i, note in ipairs(PatchNoteConfig.Notes) do
        local noteCard = Instance.new("Frame")
        noteCard.Size = UDim2.new(1, -10, 0, 0)
        noteCard.AutomaticSize = Enum.AutomaticSize.Y
        noteCard.BackgroundColor3 = C.Card
        noteCard.LayoutOrder = i
        noteCard.Parent = scrollFrame
        mkCorner(noteCard, 6)

        local cardLayout = Instance.new("UIListLayout")
        cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
        cardLayout.Padding = UDim.new(0, 5)
        cardLayout.Parent = noteCard

        local cardPadding = Instance.new("UIPadding")
        cardPadding.PaddingTop = UDim.new(0, 10)
        cardPadding.PaddingBottom = UDim.new(0, 10)
        cardPadding.PaddingLeft = UDim.new(0, 15)
        cardPadding.PaddingRight = UDim.new(0, 15)
        cardPadding.Parent = noteCard

        -- Version & Date
        local verLbl = Instance.new("TextLabel")
        verLbl.Size = UDim2.new(1, 0, 0, 20)
        verLbl.BackgroundTransparency = 1
        verLbl.Text = note.Version .. " - " .. note.Date
        verLbl.Font = Enum.Font.GothamBold
        verLbl.TextColor3 = C.Accent
        verLbl.TextScaled = true
        verLbl.TextXAlignment = Enum.TextXAlignment.Left
        verLbl.LayoutOrder = 1
        verLbl.Parent = noteCard
        mkTSC(verLbl, 16, 10)

        -- Changes
        for j, change in ipairs(note.Changes) do
            local changeLbl = Instance.new("TextLabel")
            changeLbl.Size = UDim2.new(1, 0, 0, 0)
            changeLbl.AutomaticSize = Enum.AutomaticSize.Y
            changeLbl.BackgroundTransparency = 1
            changeLbl.Text = "• " .. change
            changeLbl.Font = Enum.Font.Gotham
            changeLbl.TextColor3 = C.Text
            changeLbl.TextSize = 14
            changeLbl.TextWrapped = true
            changeLbl.TextXAlignment = Enum.TextXAlignment.Left
            changeLbl.LayoutOrder = j + 1
            changeLbl.Parent = noteCard
        end
    end

    -- Logic untuk Buka / Tutup
    openBtn.MouseButton1Click:Connect(function()
        popupFrame.Visible = true
        popupFrame.Size = UDim2.new(0.8, 0, 0, 0)
        TweenService:Create(popupFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { Size = UDim2.new(0.8, 0, 0.8, 0) }):Play()
    end)

    closePopupBtn.MouseButton1Click:Connect(function()
        local tw = TweenService:Create(popupFrame, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
            { Size = UDim2.new(0.8, 0, 0, 0) })
        tw:Play()
        tw.Completed:Connect(function()
            popupFrame.Visible = false
        end)
    end)
end

return PatchNoteUIBuilder
