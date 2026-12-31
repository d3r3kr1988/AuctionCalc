-- Auction Calc
-- Lightweight auction proceeds calculator for WoW Forever (Interface 16001).
-- All UI frames are created once at PLAYER_LOGIN. Calculations only update
-- existing FontStrings; there are no polling loops or OnUpdate handlers.

local ADDON_NAME = ...
local frame
local inputs = {}
local grossText
local netText
local cutText
local costText
local netLabel
local cutCheckbox
local costCheckbox
local minimapButton
local initialized = false

local function GetNumber(editBox)
    local value = tonumber(editBox:GetText() or "")
    if not value or value < 0 then
        return 0
    end

    -- Keep inputs as whole numbers and avoid values outside Lua's safe
    -- integer range for practical auction calculations.
    value = math.floor(value)
    if value > 900000000 then
        value = 900000000
    end
    return value
end

local function FormatMoney(copper)
    copper = math.floor(copper or 0)
    local negative = copper < 0
    copper = math.abs(copper)

    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local remainder = copper % 100

    local formatted = string.format("%dg %02ds %02dc", gold, silver, remainder)
    if negative then
        return "-" .. formatted
    end
    return formatted
end

local function UpdateResults()
    if not initialized then
        return
    end

    local gold = GetNumber(inputs.gold)
    local silver = GetNumber(inputs.silver)
    local copper = GetNumber(inputs.copper)
    local quantity = GetNumber(inputs.quantity)

    -- Convert everything to integer copper before doing any arithmetic.
    local unitPrice = (gold * 10000) + (silver * 100) + copper
    local gross = unitPrice * quantity

    -- Guard against unreasonable input combinations.
    if gross > 9000000000000000 then
        gross = 9000000000000000
    end

    local cut = 0
    if cutCheckbox:GetChecked() then
        cut = math.floor(gross * 0.05)
    end

    local net = gross - cut
    local materialCost = 0

    if costCheckbox and costCheckbox:GetChecked() then
        local costGold = GetNumber(inputs.costGold)
        local costSilver = GetNumber(inputs.costSilver)
        local costCopper = GetNumber(inputs.costCopper)
        materialCost = (costGold * 10000) + (costSilver * 100) + costCopper
        net = net - materialCost
    end

    grossText:SetText(FormatMoney(gross))
    netText:SetText(FormatMoney(net))

    if netLabel then
        if costCheckbox and costCheckbox:GetChecked() then
            netLabel:SetText("Net profit")
        else
            netLabel:SetText("Net sale")
        end
    end

    cutText:SetText("Auction cut: " .. FormatMoney(cut))
    if costText then
        if costCheckbox and costCheckbox:GetChecked() then
            costText:SetText("Material cost: " .. FormatMoney(materialCost))
            costText:Show()
        else
            costText:SetText("")
            costText:Hide()
        end
    end
end

local function CreateLabel(parent, text, x, y, width, justify)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    label:SetWidth(width or 100)
    label:SetJustifyH(justify or "LEFT")
    label:SetText(text)
    return label
end

local function CreateInput(parent, key, labelText, x, y, width)
    CreateLabel(parent, labelText, x, y, width, "LEFT")

    local box = CreateFrame("EditBox", "AuctionCalc_" .. key .. "Input", parent, "InputBoxTemplate")
    box:SetSize(width, 24)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 24)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(9)
    box:SetText("0")
    box:SetJustifyH("CENTER")

    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            UpdateResults()
        end
    end)

    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)

    inputs[key] = box
    return box
end

local function CreateMinimapButton()
    -- A single, lightweight minimap button. It is not recreated when clicked.
    minimapButton = CreateFrame("Button", "AuctionCalc_MinimapButton", Minimap)
    minimapButton:SetSize(32, 32)
    minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 0, 0)
    minimapButton:SetMovable(true)
    minimapButton:EnableMouse(true)
    minimapButton:RegisterForClicks("LeftButtonUp")
    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = minimapButton:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    minimapButton.icon = icon

    local border = minimapButton:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT")

    minimapButton:SetScript("OnClick", function()
        if frame:IsShown() then
            frame:Hide()
        else
            frame:Show()
        end
    end)

    minimapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Auction Calc")
        GameTooltip:AddLine("Click to show or hide the calculator.", 1, 1, 1)
        GameTooltip:Show()
    end)

    minimapButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function CreateMainWindow()
    -- 1. Create the frame FIRST
    frame = CreateFrame("Frame", "AuctionCalc_MainFrame", UIParent)
    frame:SetSize(300, 420)

    -- 2. Initialize DB and restore position AFTER frame exists
    AuctionCalcDB = AuctionCalcDB or {}

    if AuctionCalcDB.point then
        frame:ClearAllPoints()
        frame:SetPoint(
            AuctionCalcDB.point,
            UIParent,
            AuctionCalcDB.relativePoint or AuctionCalcDB.point,
            AuctionCalcDB.x or 0,
            AuctionCalcDB.y or 0
        )
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end

    frame:SetFrameStrata("DIALOG")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetClampedToScreen(true)
    frame:SetToplevel(true)


    -- Remember whether the user left the calculator open or closed.
    -- AuctionCalcDB is declared in the TOC and loaded before PLAYER_LOGIN.
    AuctionCalcDB = AuctionCalcDB or {}
    if AuctionCalcDB.isShown == nil then
        AuctionCalcDB.isShown = true
    end
    frame:SetScript("OnShow", function()
        AuctionCalcDB.isShown = true
    end)
    frame:SetScript("OnHide", function()
        AuctionCalcDB.isShown = false
    end)

    -- Use the client's built-in 1x1 white texture and tint it. Passing
    -- numeric color arguments to SetTexture is not supported on this client
    -- and can leave the frame transparent.
    local whiteTexture = "Interface\\Buttons\\WHITE8X8"


    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetTexture(whiteTexture)
    background:SetVertexColor(0.035, 0.035, 0.045)
    background:SetAlpha(0.97)
    background:SetAllPoints(frame)

    local borderColor = { 0.62, 0.46, 0.20 }
    local borderTop = frame:CreateTexture(nil, "BORDER")
    borderTop:SetTexture(whiteTexture)
    borderTop:SetVertexColor(unpack(borderColor))
    borderTop:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    borderTop:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    borderTop:SetHeight(2)

    local borderBottom = frame:CreateTexture(nil, "BORDER")
    borderBottom:SetTexture(whiteTexture)
    borderBottom:SetVertexColor(unpack(borderColor))
    borderBottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
    borderBottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    borderBottom:SetHeight(2)

    local borderLeft = frame:CreateTexture(nil, "BORDER")
    borderLeft:SetTexture(whiteTexture)
    borderLeft:SetVertexColor(unpack(borderColor))
    borderLeft:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    borderLeft:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
    borderLeft:SetWidth(2)

    local borderRight = frame:CreateTexture(nil, "BORDER")
    borderRight:SetTexture(whiteTexture)
    borderRight:SetVertexColor(unpack(borderColor))
    borderRight:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    borderRight:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
    borderRight:SetWidth(2)

    local titleBar = CreateFrame("Frame", nil, frame)
    titleBar:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -8)
    titleBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -8)
    titleBar:SetHeight(30)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
        titleBar:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint()
        AuctionCalcDB.point = point
        AuctionCalcDB.relativePoint = relativePoint
        AuctionCalcDB.x = math.floor(x + 0.5)
        AuctionCalcDB.y = math.floor(y + 0.5)
    end)


    local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("CENTER", titleBar, "CENTER", 0, 0)
    title:SetText("Auction Calc")

    local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -3, -3)
    closeButton:SetScript("OnClick", function()
        frame:Hide()
    end)

    CreateLabel(frame, "Unit price", 18, -48, 264, "LEFT")

    local fieldWidth = 72
    local goldInput = CreateInput(frame, "gold", "Gold", 18, -70, fieldWidth)
    local silverInput = CreateInput(frame, "silver", "Silver", 112, -70, fieldWidth)
    local copperInput = CreateInput(frame, "copper", "Copper", 206, -70, fieldWidth)
    local quantityInput = CreateInput(frame, "quantity", "Quantity", 18, -132, 100)

    -- Enter advances through the four existing input boxes.
    goldInput:SetScript("OnEnterPressed", function()
        silverInput:SetFocus()
        silverInput:HighlightText()
    end)
    silverInput:SetScript("OnEnterPressed", function()
        copperInput:SetFocus()
        copperInput:HighlightText()
    end)
    copperInput:SetScript("OnEnterPressed", function()
        quantityInput:SetFocus()
        quantityInput:HighlightText()
    end)
    quantityInput:SetScript("OnEnterPressed", function()
        goldInput:SetFocus()
        goldInput:HighlightText()
    end)

    cutCheckbox = CreateFrame("CheckButton", "AuctionCalc_CutCheckbox", frame, "UICheckButtonTemplate")
    cutCheckbox:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -174)
    cutCheckbox:SetSize(24, 24)
    cutCheckbox:SetChecked(true)
    local cutLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cutLabel:SetPoint("LEFT", cutCheckbox, "RIGHT", 2, 0)
    cutLabel:SetText("Deduct 5% auction cut")
    cutCheckbox:SetScript("OnClick", UpdateResults)

    -- Optional total material cost. The fields are shown only while enabled.
    costCheckbox = CreateFrame("CheckButton", "AuctionCalc_CostCheckbox", frame, "UICheckButtonTemplate")
    costCheckbox:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -202)
    costCheckbox:SetSize(24, 24)
    costCheckbox:SetChecked(false)

    local costLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    costLabel:SetPoint("LEFT", costCheckbox, "RIGHT", 2, 0)
    costLabel:SetText("Include cost")

    local costGoldInput = CreateInput(frame, "costGold", "Gold", 18, -230, fieldWidth)
    local costSilverInput = CreateInput(frame, "costSilver", "Silver", 112, -230, fieldWidth)
    local costCopperInput = CreateInput(frame, "costCopper", "Copper", 206, -230, fieldWidth)

    costGoldInput:Hide()
    costSilverInput:Hide()
    costCopperInput:Hide()

    local function UpdateCostVisibility()
        local showCost = costCheckbox:GetChecked()
        if showCost then
            costGoldInput:Show()
            costSilverInput:Show()
            costCopperInput:Show()
        else
            costGoldInput:Hide()
            costSilverInput:Hide()
            costCopperInput:Hide()
        end
        UpdateResults()
    end

    costCheckbox:SetScript("OnClick", UpdateCostVisibility)

    quantityInput:SetScript("OnEnterPressed", function()
        if costCheckbox:GetChecked() then
            costGoldInput:SetFocus()
            costGoldInput:HighlightText()
        else
            goldInput:SetFocus()
            goldInput:HighlightText()
        end
    end)

    costGoldInput:SetScript("OnEnterPressed", function()
        costSilverInput:SetFocus()
        costSilverInput:HighlightText()
    end)
    costSilverInput:SetScript("OnEnterPressed", function()
        costCopperInput:SetFocus()
        costCopperInput:HighlightText()
    end)
    costCopperInput:SetScript("OnEnterPressed", function()
        goldInput:SetFocus()
        goldInput:HighlightText()
    end)

    local divider = frame:CreateTexture(nil, "ARTWORK")
    divider:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Divider")
    divider:SetSize(260, 16)
    divider:SetPoint("TOP", frame, "TOP", 0, -286)

    CreateLabel(frame, "Gross sale", 18, -304, 110, "LEFT")
    grossText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    grossText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -18, -302)
    grossText:SetWidth(165)
    grossText:SetJustifyH("RIGHT")

    netLabel = CreateLabel(frame, "Net sale", 18, -330, 110, "LEFT")
    netText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    netText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -18, -328)
    netText:SetWidth(165)
    netText:SetJustifyH("RIGHT")

    cutText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    cutText:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -354)
    cutText:SetWidth(264)
    cutText:SetJustifyH("LEFT")

    costText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    costText:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -370)
    costText:SetWidth(264)
    costText:SetJustifyH("LEFT")
    costText:Hide()

    local clearButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    clearButton:SetSize(90, 24)
    clearButton:SetPoint("BOTTOM", frame, "BOTTOM", 0, 14)
    clearButton:SetText("Clear")
    clearButton:SetScript("OnClick", function()
        goldInput:SetText("0")
        silverInput:SetText("0")
        copperInput:SetText("0")
        quantityInput:SetText("0")
        costGoldInput:SetText("0")
        costSilverInput:SetText("0")
        costCopperInput:SetText("0")
        costCheckbox:SetChecked(false)
        UpdateCostVisibility()
        goldInput:ClearFocus()
        UpdateResults()
    end)

    initialized = true
    UpdateResults()

    -- New installations default to visible; later logins/reloads restore
    -- the last visibility state without creating or destroying any frames.
    if AuctionCalcDB.isShown then
        frame:Show()
    else
        frame:Hide()
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        CreateMainWindow()
        CreateMinimapButton()
    end
end)
