--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Types = require(ReplicatedStorage.Shared.Types)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

type SystemBroadcastPayload = Types.SystemBroadcastPayload

local AnnouncementController = {}

local function escapeRichText(raw: string): string
	local escaped = string.gsub(raw, "&", "&amp;")
	escaped = string.gsub(escaped, "<", "&lt;")
	escaped = string.gsub(escaped, ">", "&gt;")
	return escaped
end

local function isValidHexColor(hex: string?): boolean
	if type(hex) ~= "string" then
		return false
	end
	return string.match(hex, "^#%x%x%x%x%x%x$") ~= nil
end

local function displayInSystemChat(payload: SystemBroadcastPayload): ()
	local textChannels = TextChatService:FindFirstChild("TextChannels")
	local systemChannel = if textChannels then textChannels:FindFirstChild("RBXSystem") else nil
	if not systemChannel or not systemChannel:IsA("TextChannel") then
		return
	end

	local safeMessage = escapeRichText(payload.Message)
	local color = if isValidHexColor(payload.ColorHex)
		then payload.ColorHex :: string
		else "#FFFFFF"
	local formatted = `<font color="{color}"><b>{safeMessage}</b></font>`

	pcall(function()
		systemChannel:DisplaySystemMessage(formatted)
	end)
end

function AnnouncementController.Init(): ()
	-- Sem dependências síncronas
end

function AnnouncementController.Start(): ()
	Remotes.Get("SystemBroadcast").OnClientEvent:Connect(function(payload: SystemBroadcastPayload)
		if type(payload) ~= "table" or type(payload.Message) ~= "string" then
			return
		end
		displayInSystemChat(payload)
	end)
end

return AnnouncementController
