local _G = _G or getfenv(0)

local FullSack = CreateFrame("Frame", "FullSackFrame", UIParent)
FullSack:RegisterEvent("BAG_UPDATE")
FullSack:RegisterEvent("BANKFRAME_OPENED")
FullSack:RegisterEvent("BANKFRAME_CLOSED")
FullSack:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
FullSack:RegisterEvent("UNIT_INVENTORY_CHANGED")
FullSack:RegisterEvent("PLAYER_LOGOUT")
FullSack:RegisterEvent("MAIL_INBOX_UPDATE")
FullSack:RegisterEvent("PLAYER_MONEY")
FullSack:RegisterEvent("PLAYER_LOGIN")
FullSack:RegisterEvent("PLAYER_ENTERING_WORLD")

local character = UnitName("player")
local _, class = UnitClass("player")
local realm = GetRealmName()
character = character..";"..class..";"..realm

local classColors = {}
classColors["WARRIOR"] = "|cffc79c6e"
classColors["DRUID"]   = "|cffff7d0a"
classColors["PALADIN"] = "|cfff58cba"
classColors["WARLOCK"] = "|cff9482c9"
classColors["MAGE"]    = "|cff69ccf0"
classColors["PRIEST"]  = "|cffffffff"
classColors["ROGUE"]   = "|cfffff569"
classColors["HUNTER"]  = "|cffabd473"
classColors["SHAMAN"]  = "|cff0070de"

local GOLD = "|cffffd100"
local SILVER = "|cffb0b0b0"
local COPPER = "|cffc8602c"
local BLUE = "|cff0070de"
local WHITE = "|cffffffff"
local CLOSE = FONT_COLOR_CODE_CLOSE

local bankOpened = false
local superwow = SUPERWOW_VERSION and tonumber(SUPERWOW_VERSION) >= 1.3

local mt = { __index = function() return 0 end }

local original_SetTooltipMoney = SetTooltipMoney
function SetTooltipMoney(tooltip, money)
	if tooltip.insideHook then
		tooltip.tooltipMoney = money or 0
	else
		return original_SetTooltipMoney(tooltip, money)
	end
end

local function ExtendTooltip(tooltip)
	if not tooltip.itemID or not FULLSACK_DATA then
		return
	end
	local id = tonumber(tooltip.itemID)
	if id then
		local totalCount = 0
		local text = ""
		for char in pairs(FULLSACK_DATA) do
			local _, _, charName, charClass, charRealm = strfind(char, "(.+);(.+);(.+)")
			if charRealm == realm then
				local color = classColors[charClass]
				for pos, data in pairs(FULLSACK_DATA[char]) do
					if pos ~= "money" then
						local count = data[id]
						if count > 0 then
							local posStr = pos
							posStr = color..pos..CLOSE
							totalCount = totalCount + count
							text = text..color..charName..WHITE.." (" .. posStr ..WHITE.. ")".." - "..count..CLOSE.."\n"
						end
					end
				end
			end
		end
		if totalCount > 0 then
			text = string.gsub(text, "\n$", "", 1)
			text = text.."\n"..LIGHTYELLOW_FONT_COLOR_CODE.."Total - " .. totalCount..CLOSE
			tooltip:AddLine(" ")
			tooltip:AddLine(text)
		end
	end
	local money = tooltip.tooltipMoney or 0
	if money > 0 then
		original_SetTooltipMoney(tooltip, money)
	end
	tooltip:Show()
end

local IDcache = {}
local function GetItemIDByName(name)
	if not name then return nil end
	if IDcache[name] then
		return IDcache[name] ~= 0 and IDcache[name] or nil
	end
	for itemID = 1, 99999 do
		if GetItemInfo(itemID) == name then
			IDcache[name] = itemID
			return itemID
		end
	end
	IDcache[name] = 0
	return nil
end

local function IDFromLink(link)
	if not link then return nil end
	local _, _, id = strfind(link, "item:(%d+)")
	return tonumber(id)
end

local function HookTooltip(tooltip)
	if type(tooltip.HookScript) == "function" then
		tooltip:HookScript("OnTooltipSetItem", function(self)
			local itemName, itemLink, itemID = self:GetItem()
			self.itemID = itemID or IDFromLink(itemLink)
		end)
		tooltip:HookScript("OnTooltipCleared", function(self)
			self.itemID = nil
			self.tooltipMoney = 0
		end)
		for _, method in pairs({
			"SetBagItem","SetInventoryItem","SetLootRollItem","SetLootItem","SetMerchantItem","SetQuestLogItem",
			"SetQuestItem","SetHyperlink","SetInboxItem","SetCraftItem","SetCraftSpell","SetTradeSkillItem",
			"SetAuctionItem","SetAuctionSellItem","SetTradePlayerItem","SetTradeTargetItem","SetAction","SetBuybackItem"
		}) do
			hooksecurefunc(tooltip, method, ExtendTooltip)
		end
	else
		local original_SetBagItem = tooltip.SetBagItem
		function tooltip.SetBagItem(self, container, slot)
			self.insideHook = true
			local hasCooldown, repairCost = original_SetBagItem(self, container, slot)
			self.insideHook = nil
			self.itemID = IDFromLink(GetContainerItemLink(container, slot))
			ExtendTooltip(self)
			return hasCooldown, repairCost
		end

		local original_SetInventoryItem = tooltip.SetInventoryItem
		function tooltip.SetInventoryItem(self, unit, slot, nameOnly)
			self.insideHook = true
			local hasItem, hasCooldown, repairCost = original_SetInventoryItem(self, unit, slot, nameOnly)
			self.insideHook = nil
			self.itemID = IDFromLink(GetInventoryItemLink(unit, slot))
			ExtendTooltip(self)
			return hasItem, hasCooldown, repairCost
		end

		local original_SetLootRollItem = tooltip.SetLootRollItem
		function tooltip.SetLootRollItem(self, id)
			self.insideHook = true
			original_SetLootRollItem(self, id)
			self.insideHook = nil
			self.itemID = IDFromLink(GetLootRollItemLink(id))
			ExtendTooltip(self)
		end

		local original_SetLootItem = tooltip.SetLootItem
		function tooltip.SetLootItem(self, slot)
			self.insideHook = true
			original_SetLootItem(self, slot)
			self.insideHook = nil
			self.itemID = IDFromLink(GetLootSlotLink(slot))
			ExtendTooltip(self)
		end

		local original_SetMerchantItem = tooltip.SetMerchantItem
		function tooltip.SetMerchantItem(self, merchantIndex)
			self.insideHook = true
			original_SetMerchantItem(self, merchantIndex)
			self.insideHook = nil
			self.itemID = IDFromLink(GetMerchantItemLink(merchantIndex))
			ExtendTooltip(self)
		end

		local original_SetQuestLogItem = tooltip.SetQuestLogItem
		function tooltip.SetQuestLogItem(self, itemType, index)
			self.insideHook = true
			original_SetQuestLogItem(self, itemType, index)
			self.insideHook = nil
			self.itemID = IDFromLink(GetQuestLogItemLink(itemType, index))
			ExtendTooltip(self)
		end

		local original_SetQuestItem = tooltip.SetQuestItem
		function tooltip.SetQuestItem(self, itemType, index)
			self.insideHook = true
			original_SetQuestItem(self, itemType, index)
			self.insideHook = nil
			self.itemID = IDFromLink(GetQuestItemLink(itemType, index))
			ExtendTooltip(self)
		end

		local original_SetHyperlink = tooltip.SetHyperlink
		function tooltip.SetHyperlink(self, arg1)
			self.insideHook = true
			original_SetHyperlink(self, arg1)
			self.insideHook = nil
			self.itemID = IDFromLink(arg1)
			ExtendTooltip(self)
		end

		local original_SetInboxItem = tooltip.SetInboxItem
		function tooltip.SetInboxItem(self, mailID, attachmentIndex)
			self.insideHook = true
			original_SetInboxItem(self, mailID, attachmentIndex)
			self.insideHook = nil
			if GetInboxItemLink then
				self.itemID = IDFromLink(GetInboxItemLink(mailID, attachmentIndex))
			else
				self.itemID = GetItemIDByName(GetInboxItem(mailID, attachmentIndex))
			end
			ExtendTooltip(self)
		end

		local original_SetCraftItem = tooltip.SetCraftItem
		function tooltip.SetCraftItem(self, skill, slot)
			self.insideHook = true
			original_SetCraftItem(self, skill, slot)
			self.nsideHook = nil
			self.itemID = IDFromLink(GetCraftReagentItemLink(skill, slot))
			ExtendTooltip(self)
		end

		local original_SetCraftSpell = tooltip.SetCraftSpell
		function tooltip.SetCraftSpell(self, slot)
			self.insideHook = true
			original_SetCraftSpell(self, slot)
			self.insideHook = nil
			self.itemID = IDFromLink(GetCraftItemLink(slot))
			ExtendTooltip(self)
		end

		local original_SetTradeSkillItem = tooltip.SetTradeSkillItem
		function tooltip.SetTradeSkillItem(self, skillIndex, reagentIndex)
			self.insideHook = true
			original_SetTradeSkillItem(self, skillIndex, reagentIndex)
			self.insideHook = nil
			if reagentIndex then
				self.itemID = IDFromLink(GetTradeSkillReagentItemLink(skillIndex, reagentIndex))
			else
				self.itemID = IDFromLink(GetTradeSkillItemLink(skillIndex))
			end
			ExtendTooltip(self)
		end

		local original_SetAuctionItem = tooltip.SetAuctionItem
		function tooltip.SetAuctionItem(self, atype, index)
			self.insideHook = true
			original_SetAuctionItem(self, atype, index)
			self.insideHook = nil
			self.itemID = IDFromLink(GetAuctionItemLink(atype, index))
			ExtendTooltip(self)
		end

		local original_SetAuctionSellItem = tooltip.SetAuctionSellItem
		function tooltip.SetAuctionSellItem(self)
			self.insideHook = true
			original_SetAuctionSellItem(self)
			self.insideHook = nil
			local name, texture, stackSize, quality, canUse, price, maxStack, link = GetAuctionSellItemInfo()
			if link then
				self.itemID = IDFromLink(link)
			else
				self.itemID = GetItemIDByName(name)
			end
			ExtendTooltip(self)
		end

		local original_SetTradePlayerItem = tooltip.SetTradePlayerItem
		function tooltip.SetTradePlayerItem(self, index)
			self.insideHook = true
			original_SetTradePlayerItem(self, index)
			self.insideHook = nil
			self.itemID = IDFromLink(GetTradePlayerItemLink(index))
			ExtendTooltip(self)
		end

		local original_SetTradeTargetItem = tooltip.SetTradeTargetItem
		function tooltip.SetTradeTargetItem(self, index)
			self.insideHook = true
			original_SetTradeTargetItem(self, index)
			self.insideHook = nil
			self.itemID = IDFromLink(GetTradeTargetItemLink(index))
			ExtendTooltip(self)
		end

		local original_OnHide = tooltip:GetScript("OnHide")
		tooltip:SetScript("OnHide", function()
			if original_OnHide then original_OnHide(tooltip) end
			tooltip.itemID = nil
			tooltip.tooltipMoney = 0
		end)
	end
end

HookTooltip(GameTooltip)
HookTooltip(ItemRefTooltip)

local function wipe(table)
	if type(table) ~= "table" then return end
	for k in pairs(table) do table[k] = nil end
end

local delayedFunctions = {}
local function Delay(func, delay)
	if func then
		delayedFunctions[func] = GetTime() + (delay or 0.2)
	end
end

local function UpdateBags()
	if not FULLSACK_DATA[character] then FULLSACK_DATA[character] = {} end
	if not FULLSACK_DATA[character].bags then FULLSACK_DATA[character].bags = {}; setmetatable(FULLSACK_DATA[character].bags, mt) end
	wipe(FULLSACK_DATA[character].bags)
	for bag = 0, 4 do
		for slot = 1, GetContainerNumSlots(bag) do
			local _, itemCount = GetContainerItemInfo(bag, slot)
			local id = IDFromLink(GetContainerItemLink(bag, slot))
			if itemCount and itemCount < 0 then
				itemCount = -itemCount
			end
			if id and itemCount and itemCount > 0 then
				FULLSACK_DATA[character].bags[id] = FULLSACK_DATA[character].bags[id] + itemCount
			end
		end
	end
end

local function UpdateBagsAndBank()
	if not bankOpened then return end
	if not FULLSACK_DATA[character].bank then FULLSACK_DATA[character].bank = {}; setmetatable(FULLSACK_DATA[character].bank, mt) end
	if not FULLSACK_DATA[character].bags then FULLSACK_DATA[character].bags = {}; setmetatable(FULLSACK_DATA[character].bags, mt) end
	wipe(FULLSACK_DATA[character].bank)
	wipe(FULLSACK_DATA[character].bags)
	local position = "bank"
	for bag = -1, 10 do
		if bag == 0 then position = "bags"
		elseif bag == 5 then position = "bank"
		end
		for slot = 1, GetContainerNumSlots(bag) do
			local _, itemCount = GetContainerItemInfo(bag, slot)
			local id = IDFromLink(GetContainerItemLink(bag, slot))
			if itemCount and itemCount < 0 then
				itemCount = -itemCount
			end
			if id and itemCount and itemCount > 0 then
				FULLSACK_DATA[character][position][id] = FULLSACK_DATA[character][position][id] + itemCount
			end
		end
	end
end

local function UpdateMailbox()
	if not FULLSACK_DATA[character].mailbox then FULLSACK_DATA[character].mailbox = {}; setmetatable(FULLSACK_DATA[character].mailbox, mt) end
	wipe(FULLSACK_DATA[character].mailbox)
	for i = 1, GetInboxNumItems() do
		local itemName, _, count = GetInboxItem(i)
		local id
		if GetInboxItemLink then
			id = IDFromLink(GetInboxItemLink(i))
		else
			id = GetItemIDByName(itemName)
		end
		if id then
			FULLSACK_DATA[character].mailbox[id] = FULLSACK_DATA[character].mailbox[id] + count
		end
	end
end

local function UpdateEquipped()
	if not FULLSACK_DATA[character].equipped then FULLSACK_DATA[character].equipped = {}; setmetatable(FULLSACK_DATA[character].equipped, mt) end
	wipe(FULLSACK_DATA[character].equipped)
	for i = 1, 23 do
		local id = IDFromLink(GetInventoryItemLink("player", i))
		if id then
			FULLSACK_DATA[character].equipped[id] = FULLSACK_DATA[character].equipped[id] + 1
		end
	end
end

local function MoneyToStr(money)
	if GetCoinTextureString then
		return GetCoinTextureString(money)
	end
	local gold = floor(money / (COPPER_PER_SILVER * SILVER_PER_GOLD))
	local silver = floor((money - (gold * COPPER_PER_SILVER * SILVER_PER_GOLD)) / COPPER_PER_SILVER)
	local copper = mod(money, COPPER_PER_SILVER)
	if silver < 10 then
		silver = "0"..silver
	end
	if copper < 10 then
		copper = "0"..copper
	end
	gold = gold..GOLD.."g"..CLOSE
	silver = silver..SILVER.."s"..CLOSE
	copper = copper..COPPER.."c"..CLOSE
	if gold == "0"..GOLD.."g"..CLOSE then
		gold = ""
		if silver == "00"..SILVER.."s"..CLOSE then
			silver = ""
			if copper == "00"..COPPER.."c"..CLOSE then
				copper = "0"..COPPER.."c"..CLOSE
			end
		end
	end
	local str = gold.." "..silver.." "..copper
	return str
end

local function MoneyOnEnter()
	if not FULLSACK_DATA then
		return
	end
	GameTooltip:SetOwner(this, "ANCHOR_RIGHT", -12, 0)
	GameTooltip:SetText("Money")
	local totalCount = 0
	for char, data in pairs(FULLSACK_DATA) do
		for pos in pairs(data) do
			if pos == "money" then
				local count = data[pos][1]
				totalCount = totalCount + count
				local _, _, charName, charClass = strfind(char, "(.+);(.+);")
				local color = classColors[charClass]
				if GameTooltip:NumLines() < 28 and count > 0 then
					GameTooltip:AddDoubleLine(color..charName..":", MoneyToStr(count), 0.65, 0.75, 0.85, 1, 1, 1)
				end
			end
		end
	end
	if totalCount > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddDoubleLine("Total:", MoneyToStr(totalCount), 1, 0.8, 0, 1, 1, 1)
	end
	GameTooltip:Show()
end

local function MoneyOnLeave()
	GameTooltip:Hide()
end

local moneyButtons = {}
local function HookMoneyButtons()
	for k, v in pairs(_G) do
		if type(v) == "table" and (strfind(k, "GoldButton$") or strfind(k, "SilverButton$") or strfind(k, "CopperButton$"))
				and not (strfind(k, "Tooltip") or strfind(k, "Quest") or strfind(k, "Popup")) then
			if not moneyButtons[k] then
				moneyButtons[k] = v
			end
		end
	end
	for k, button in pairs(moneyButtons) do
		button:SetScript("OnEnter", MoneyOnEnter)
		button:SetScript("OnLeave", MoneyOnLeave)
	end
end

function FullSack.PLAYER_ENTERING_WORLD(self, event)
	self:UnregisterEvent(event)
	character = UnitName("player")
	_, class = UnitClass("player")
	realm = GetRealmName()
	character = character..";"..class..";"..realm
	if not FULLSACK_DATA then FULLSACK_DATA = {} end
	if superwow then
		FULLSACK_DATA = assert(loadstring(ImportFile("FullSack") or ""))() or FULLSACK_DATA
	end
	if not FULLSACK_DATA[character] then FULLSACK_DATA[character] = {} end
	if not FULLSACK_DATA[character].bank then FULLSACK_DATA[character].bank = {} end
	if not FULLSACK_DATA[character].bags then FULLSACK_DATA[character].bags = {} end
	if not FULLSACK_DATA[character].mailbox then FULLSACK_DATA[character].mailbox = {} end
	if not FULLSACK_DATA[character].equipped then FULLSACK_DATA[character].equipped = {} end
	FULLSACK_DATA[character].money = { GetMoney() }
	for char, charData in pairs(FULLSACK_DATA) do
		for pos, posData in pairs(charData) do setmetatable(posData, mt) end
	end
	Delay(HookMoneyButtons, 2)
	if AtlasLootTooltip and AtlasLootTooltip2 then
		HookTooltip(AtlasLootTooltip)
		HookTooltip(AtlasLootTooltip2)
	end
	if aux_frame then
		local FullSackTooltip = CreateFrame("Frame", "FullSackTooltipFrame", GameTooltip)
		FullSackTooltip:SetScript("OnShow", function()
			if not aux_frame:IsShown() then return end
			local focus = GetMouseFocus()
			if not focus then return end
			local parent = focus:GetParent()
			if parent and parent.row and parent.row.record then
				GameTooltip.itemID = tonumber(parent.row.record.item_id)
				ExtendTooltip(GameTooltip)
			end
		end)
	end
end

function FullSack.PLAYER_LOGOUT()
	if not superwow then return end
	local chunk = 'return {\n'
	for char in pairs(FULLSACK_DATA) do
		chunk = chunk..'["'..char..'"]={\n'
		for pos in pairs(FULLSACK_DATA[char]) do
			chunk = chunk..'\t["'..pos..'"]={'
			for id, count in pairs(FULLSACK_DATA[char][pos]) do
				if pos == "money" then
					chunk = chunk..count..','
				else
					chunk = chunk..'['..id..']='..count..','
				end
			end
			chunk = gsub(chunk, ',$', '')..'},\n'
		end
		chunk = chunk..'},\n'
	end
	chunk = chunk..'}'
	ExportFile("FullSack", chunk)
end

function FullSack.BAG_UPDATE()
	if bankOpened then
		Delay(UpdateBagsAndBank)
	else
		Delay(UpdateBags)
	end
end

function FullSack.UNIT_INVENTORY_CHANGED(self, event, arg1)
	if arg1 == "player" then
		Delay(UpdateEquipped)
	end
end

function FullSack.BANKFRAME_OPENED()
	bankOpened = true
	UpdateBagsAndBank()
end

function FullSack.BANKFRAME_CLOSED()
	bankOpened = false
end

function FullSack.PLAYERBANKSLOTS_CHANGED()
	Delay(UpdateBagsAndBank)
end

function FullSack.MAIL_INBOX_UPDATE()
	Delay(UpdateMailbox)
end

function FullSack.PLAYER_MONEY()
	if not FULLSACK_DATA then FULLSACK_DATA = {} end
	if not FULLSACK_DATA[character] then FULLSACK_DATA[character] = {} end
	if not FULLSACK_DATA[character].money then FULLSACK_DATA[character].money = {}; setmetatable(FULLSACK_DATA[character].money, mt) end
	FULLSACK_DATA[character].money[1] = GetMoney()
end

FullSack:SetScript("OnEvent", function()
	local handler = FullSack[event]
	if handler then handler(this, event, arg1) end
end)

FullSack:SetScript("OnUpdate", function()
	for f, t in pairs(delayedFunctions) do
		if GetTime() >= t then delayedFunctions[f] = nil; f() end
	end
end)

SLASH_FULLSACK1 = "/fullsack"
SlashCmdList["FULLSACK"] = function(msg)
	local cmd = string.gsub(msg or "", "^%s*(.-)%s*$", "%1")
	cmd = strupper(cmd)
	if cmd == "" then
		DEFAULT_CHAT_FRAME:AddMessage(BLUE.."[FullSack] "..WHITE.."Version "..GetAddOnMetadata("FullSack", "Version"))
		DEFAULT_CHAT_FRAME:AddMessage(BLUE.."[FullSack] "..WHITE.."Available commands:")
		DEFAULT_CHAT_FRAME:AddMessage(BLUE.."[FullSack] "..WHITE.."/fullsack delete <character name> - clears data for specified character (ex. /fullsack delete "..UnitName("player")..")")
		DEFAULT_CHAT_FRAME:AddMessage(BLUE.."[FullSack] "..WHITE.."/fullsack purge - clears all data")
	elseif cmd == "PURGE" then
		FULLSACK_DATA = {}
		FULLSACK_DATA[character] = {}
		DEFAULT_CHAT_FRAME:AddMessage(BLUE.."[FullSack] "..WHITE.."Cleared data for all characters")
	elseif strfind(cmd, "DELETE") then
		local _, _, charToDelete = strfind(cmd, "DELETE (%w+)")
		if not charToDelete then
			DEFAULT_CHAT_FRAME:AddMessage(BLUE.."[FullSack] "..WHITE.."Specify character (ex. /fullsack delete "..UnitName("player")..")")
			return
		end
		for k in pairs(FULLSACK_DATA) do
			local _, _, charRealm = strfind(k, "%w+;%w+;(%w+)")
			if charRealm == realm then
				if strfind(strupper(k), "^"..charToDelete..";") then
					FULLSACK_DATA[k] = nil
					DEFAULT_CHAT_FRAME:AddMessage(BLUE.."[FullSack] "..WHITE.."Cleared data for "..charToDelete)
					return
				end
			end
		end
		DEFAULT_CHAT_FRAME:AddMessage(BLUE.."[FullSack] "..WHITE.."Couldn't find data for "..charToDelete)
	end
end