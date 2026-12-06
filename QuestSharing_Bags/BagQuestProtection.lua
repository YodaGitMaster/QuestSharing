-- Quest-item checks for vendor selling.
local ns = QuestSharingNS
ns.inModule("bags")
local C, Q, U = ns.compat, ns.questie, ns.optionalUI
local needs

local function collect()
    local byID, byName, byQuest = {}, {}, {}
    local withQuestie = Q.available()
    for _, entry in ipairs(C.entries()) do
        byQuest[entry.questID] = true
        for _, objective in ipairs(C.objectives(entry)) do
            if objective.name and objective.need then byName[objective.name:lower()] = true end
        end
        if withQuestie then
            for _, id in ipairs(Q.questItemIds(entry.questID)) do byID[id] = true end
            local objectives = Q.get("quest", entry.questID, "objectives")
            local items = type(objectives) == "table" and objectives[3]
            for _, objective in ipairs(type(items) == "table" and items or {}) do
                local id = type(objective) == "table" and objective[1] or objective
                if type(id) == "number" then byID[id] = true end
            end
        end
    end
    return {id = byID, name = byName, quest = byQuest}
end

function ns.bagQuestProtected(bag, slot, id, name)
    needs = needs or collect()
    if needs.id[id] or (name and needs.name[name:lower()]) then return true end
    if C_Container and C_Container.GetContainerItemQuestInfo then
        local info = U.call(C_Container.GetContainerItemQuestInfo, bag, slot)
        return type(info) == "table" and (info.isQuestItem or needs.quest[info.questID]) or false
    end
    local questItem, questID = U.call(GetContainerItemQuestInfo, bag, slot)
    return questItem == true or needs.quest[questID] == true
end

for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_ENTERING_WORLD"}) do
    ns.on(event, function() needs = nil end)
end
