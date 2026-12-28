-- Polypode Data: Tooltip — nombre possédé d'un objet, tous comptes, dans son infobulle

local _, ns = ...
local L = ns.L

-- Sous l'infobulle de tout objet (sacs, liens, cumuls, Baganator...) : « Polypode, tous comptes »
-- et le total, puis qui le possède, où (sacs, banque, équipé) et la date du relevé. Les relevés
-- sont ceux de la fenêtre Données, synchro comprise : personnages des autres comptes, que
-- Syndicator (ligne « Inventaire ») et le jeu ne connaissent pas. Option « Nombre possédé dans
-- les infobulles d'objet » (UI.lua, PolypodeDataDB.itemTooltip, active par défaut).
-- Outils de UI.lua : ns.CharacterName, ns.FormatWhen, ns.EquippedItem, ns.WarbandBanks, ns.GuildBanks.

local MAX_HOLDERS = 8 -- lignes de détail au plus, puis « et n autre(s) »

function ns.ItemTooltipEnabled()
	return not PolypodeDataDB or PolypodeDataDB.itemTooltip ~= false
end

-- Possesseurs de l'objet : liste { name, count, places, at } (le plus grand nombre d'abord) et
-- total. at : date du relevé le plus ancien parmi ceux qui comptent.
function ns.ItemHolders(itemID)
	local holders, total = {}, 0
	local itemKey = "i" .. itemID
	local function Add(name, count, places, at)
		holders[#holders + 1] = { name = name, count = count, places = places, at = at }
		total = total + count
	end
	for key in pairs(ns.GetKeys()) do
		local entry = ns.GetEntry(key)
		local sections, versions = entry and entry.s or {}, entry and entry.t or {}
		local count, places, at = 0, {}, nil
		local function Count(section, n, text)
			if n > 0 then
				count = count + n
				places[#places + 1] = text:format(n)
				local version = tonumber(versions[section])
				at = version and math.min(at or version, version) or at
			end
		end
		Count("B", tonumber((sections.B or {})[itemKey]) or 0, L["sacs %s"])
		Count("K", tonumber((sections.K or {})[itemKey]) or 0, L["banque %s"])
		local equipped = 0
		for _, value in pairs(sections.E or {}) do
			if ns.EquippedItem(value) == itemID then
				equipped = equipped + 1
			end
		end
		Count("E", equipped, L["équipé"] .. (equipped > 1 and " ×%d" or ""))
		if count > 0 then
			Add(ns.CharacterName(key), count, places, at)
		end
	end
	for _, bank in pairs(ns.WarbandBanks()) do
		local count = tonumber(bank.data[itemKey]) or 0
		if count > 0 then
			Add("|cff00ccff" .. L["Bataillon"] .. "|r", count, {}, bank.version)
		end
	end
	for guild, bank in pairs(ns.GuildBanks()) do
		local count = tonumber(bank.data[itemKey]) or 0
		if count > 0 then
			Add("|cff40ff40" .. L["Guilde %s"]:format(guild) .. "|r", count, {}, bank.version)
		end
	end
	table.sort(holders, function(a, b)
		if a.count ~= b.count then
			return a.count > b.count
		end
		return a.name < b.name
	end)
	return holders, total
end

local function AddOwned(tooltip, data)
	if not ns.ItemTooltipEnabled() or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then
		return -- pas les infobulles de comparaison ni celles des autres addons
	end
	local itemID = data and data.id
	if (issecretvalue and issecretvalue(itemID)) or type(itemID) ~= "number" then
		return
	end
	local holders, total = ns.ItemHolders(itemID)
	if total == 0 then
		return
	end
	tooltip:AddDoubleLine(L["Polypode, tous comptes"], tostring(total), 1, 0.82, 0, 1, 1, 1)
	for i, holder in ipairs(holders) do
		if i > MAX_HOLDERS then
			tooltip:AddLine("  " .. L["et %d autre(s)"]:format(#holders - MAX_HOLDERS), 0.6, 0.6, 0.6)
			break
		end
		-- « 260 (sacs 260) » n'apprend rien de plus que « sacs 260 ».
		local where = #holder.places == 1 and holder.places[1]
			or #holder.places > 1 and holder.count .. " (" .. table.concat(holder.places, ", ") .. ")"
			or tostring(holder.count)
		local when = ns.FormatWhen(holder.at)
		tooltip:AddDoubleLine("  " .. holder.name,
			where .. (when ~= "" and "  |cff999999" .. when .. "|r" or ""), 1, 1, 1, 1, 1, 1)
	end
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, AddOwned)
end
