local events = CreateFrame("Frame")
local bar, text

local AH_CUT = 0.05 -- auction house consignment cut on sales

local function CutEnabled()
    return AuctionTotalsForeverDB and AuctionTotalsForeverDB.applyCut
end

local function Positive(value)
    return type(value) == "number" and value > 0 and value or nil
end

local function Money(copper)
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    local pennies = copper % 100
    -- inline coin textures; GetCoinTextureString isn't present on this client
    return string.format(
        "%d|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t %02d|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t %02d|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
        gold, silver, pennies)
end

local function Summarize(auctions)
    local sold, active = 0, 0
    local soldCount, activeCount, unknown = 0, 0, 0
    local cut = CutEnabled() and AH_CUT or 0
    for _, auction in ipairs(auctions) do
        -- buyout is the full amount; fall back to bid
        local amount = Positive(auction.buyoutAmount) or Positive(auction.bidAmount)
        if auction.status == Enum.AuctionStatus.Sold then
            soldCount = soldCount + 1
            sold = sold + math.floor((amount or 0) * (1 - cut))
            if not amount then unknown = unknown + 1 end
        elseif auction.status == Enum.AuctionStatus.Active then
            activeCount = activeCount + 1
            active = active + (amount or 0)
            if not amount then unknown = unknown + 1 end
        end
    end
    return sold, active, soldCount, activeCount, unknown
end

-- texture paths, not the missing GetCoinTextureString helper
local SOLD_ICON   = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0:0:0:0|t"
local UNSOLD_ICON = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:0:0:0:0|t"
local TOTAL_ICON  = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:0:0|t"

local function Update()
    if not bar then return end
    if not bar:GetParent():IsVisible() or bar:GetParent():IsDisplayingBids() then
        bar:Hide()
        return
    end
    bar:Show()
    local auctions = C_AuctionHouse.GetOwnedAuctions()
    if not C_AuctionHouse.HasFullOwnedAuctionResults() or not auctions then
        text:SetText("|cffccccccLoading your auctions...|r")
        return
    end
    local sold, active, soldCount, activeCount, unknown = Summarize(auctions)
    local suffix = unknown > 0 and "*" or ""
    text:SetText(string.format(
        "%s |cff55ff77Sold (%d):|r %s   %s |cffeeeeeeUnsold (%d):|r %s   %s |cffffd100Total:|r %s%s",
        SOLD_ICON, soldCount, Money(sold), UNSOLD_ICON, activeCount, Money(active), TOTAL_ICON, Money(sold + active), suffix))
    -- scale down if too wide for the footer
    text:SetScale(1)
    local available = bar:GetWidth() - 8
    local width = text:GetStringWidth()
    if available > 0 and width > available then
        text:SetScale(available / width)
    end
    bar.unknown = unknown
end

local function Initialize()
    AuctionTotalsForeverDB = AuctionTotalsForeverDB or {}
    if bar then return true end
    local frame = AuctionHouseFrame and AuctionHouseFrame.AuctionsFrame
    if not frame or not frame.CancelAuctionButton or not AuctionHouseFrame.MoneyFrameBorder then return false end
    bar = CreateFrame("Frame", nil, frame)
    -- sit right of the currency field
    bar:SetPoint("TOPLEFT", AuctionHouseFrame.MoneyFrameBorder, "TOPRIGHT", 8, 0)
    bar:SetPoint("BOTTOMRIGHT", frame.CancelAuctionButton, "BOTTOMLEFT", -8, 0)
    bar:SetFrameLevel(frame:GetFrameLevel() + 5)
    text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("LEFT", bar, "LEFT", 0, 0)
    text:SetWordWrap(false)
    -- hover area = text only
    local hit = CreateFrame("Frame", nil, bar)
    hit:SetPoint("TOPLEFT", text, "TOPLEFT", 0, 0)
    hit:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", 0, 0)
    hit:SetFrameLevel(bar:GetFrameLevel() + 1)
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Auction Totals", 1, 0.82, 0)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(SOLD_ICON .. "  |cff55ff77Sold|r  what your sold auctions earned.", 1, 1, 1, false)
        GameTooltip:AddLine(UNSOLD_ICON .. "  |cffeeeeeeUnsold|r  what your listed auctions are worth.", 1, 1, 1, false)
        GameTooltip:AddLine(TOTAL_ICON .. "  |cffffd100Total|r  sold and unsold combined.", 1, 1, 1, false)
        if (bar.unknown or 0) > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("* " .. bar.unknown .. " auction(s) have no price yet, so they aren't counted.", 1, 0.65, 0, false)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to toggle the 5% AH cut (currently " .. (CutEnabled() and "|cff55ff77on|r" or "|cffff5555off|r") .. ").", 0.6, 0.6, 0.6, false)
        GameTooltip:Show()
    end)
    hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hit:SetScript("OnMouseUp", function(self)
        AuctionTotalsForeverDB.applyCut = not AuctionTotalsForeverDB.applyCut
        Update()
        self:GetScript("OnEnter")(self)
    end)
    bar:Hide()
    frame:HookScript("OnShow", Update)
    hooksecurefunc(frame, "SetTab", Update)
    bar:HookScript("OnSizeChanged", function() if bar:IsShown() then Update() end end)
    return true
end

events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("OWNED_AUCTIONS_UPDATED")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
events:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_CLOSED" then
        if bar then bar:Hide() end
        return
    end
    if Initialize() then Update() end
end)
