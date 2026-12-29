local _, ns = ...
local L, M = ns.L, ns.Media

--[[ Spoken alerts: wherever a sound is picked, the game's own text to speech can say a phrase instead ("Interrupt", or words of
    your own). A phrase is stored as an ordinary sound choice, "say:" and a key or the words, so every alert speaks without knowing
    it; it is said in the voice, at the speed and as loud as Options > Accessibility > Text to Speech has it. Only the sounds of
    single buffs cannot speak: the game plays those by itself, from a file (Vortex_UI_Auras/Sounds.lua).
    A client without a voice says nothing, so there the phrases are not offered and one that was saved is an alert sound. ]]
local PREFIX, LONGEST = "say:", 60
M.PHRASES = { "interrupt", "dispel", "defensive", "heal", "taunt", "move", "spread", "stack", "ready", "health", "buffs", "watch" }
local isPhrase = {}
for _, key in ipairs(M.PHRASES) do isPhrase[key] = true end
local LABEL = {
    interrupt = L.SAY_INTERRUPT, dispel = L.SAY_DISPEL, defensive = L.SAY_DEFENSIVE, heal = L.SAY_HEAL, taunt = L.SAY_TAUNT,
    move = L.SAY_MOVE, spread = L.SAY_SPREAD, stack = L.SAY_STACK, ready = L.SAY_READY, health = L.SAY_HEALTH, buffs = L.SAY_BUFFS,
    watch = L.SAY_WATCH,
}

-- Words fit to be spoken and saved: no codes of the game in them, not too long.
function M.CleanPhrase(words)
    words = tostring(words or ""):gsub("|", ""):gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return words:sub(1, LONGEST)
end

-- The words of a sound choice, or nil when it is a file.
function M:PhraseOf(key)
    local what = type(key) == "string" and key:match("^" .. PREFIX .. "(.+)$")
    if not what then return end
    return LABEL[what] or what
end

function M:CanSpeak()
    local voices = C_VoiceChat and C_VoiceChat.GetTtsVoices and C_VoiceChat.GetTtsVoices()
    return type(voices) == "table" and #voices > 0
end

function M:Say(words)
    if not self:CanSpeak() then
        PlaySoundFile(self:Sound("AlertOnYou"), "Master")
        return
    end
    local voice = C_TTSSettings.GetVoiceOptionID(Enum.TtsVoiceType.Standard)
    if not voice then
        local first = C_VoiceChat.GetTtsVoices()[1]
        voice = first.voiceID
    end
    C_VoiceChat.SpeakText(voice, words, C_TTSSettings.GetSpeechRate(), C_TTSSettings.GetSpeechVolume(), true)
end

-- What a picker offers: the ready phrases, and (own) the words typed into it.
function M:Phrases(out)
    if not self:CanSpeak() then return end
    for _, key in ipairs(self.PHRASES) do
        out[#out + 1] = { value = PREFIX .. key, label = L.SAY_ITEM:format(LABEL[key]), say = LABEL[key], group = "spoken" }
    end
end
function M:OwnPhrase(words)
    words = M.CleanPhrase(words)
    if words == "" or isPhrase[words:lower()] or not self:CanSpeak() then return end
    return { value = PREFIX .. words, label = L.SAY_ITEM:format(words), say = words, group = "spoken" }
end
