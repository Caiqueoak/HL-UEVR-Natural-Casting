local voice=require("helpers/voice_recognition")
local events,timers={},{}
local enabled=true
local controller=voice.new({
    enabled=function() return enabled end,
    dispatch=function(event) events[#events+1]=event end,
    settings=function() events[#events+1]="VoiceSettings" end,
    delay=function(ms,fn) assert(ms==500); timers[#timers+1]=fn end,
    log=function() end,
})
local function expect(value)
    assert(table.concat(events,",")==value,table.concat(events,","))
    events={}
end
controller.sync("configuration",false)
expect("VoiceStart,VoiceSettings")
controller.sync("startup",false)
expect("VoiceSettings")
controller.sync("level change",true)
expect("VoiceStart,VoiceSettings")
controller.restart("manual restart")
expect("VoiceStop")
controller.sync("level change",true)
expect("")
timers[1]()
expect("VoiceStart,VoiceSettings")
controller.restart("manual restart")
expect("VoiceStop")
enabled=false
controller.stop("disabled",true)
expect("VoiceStop")
timers[2]()
expect("")
enabled=true
controller.sync("configuration",false)
expect("VoiceStart,VoiceSettings")
controller.restart("manual restart")
expect("VoiceStop")
controller.restart("second restart")
expect("VoiceStop")
timers[3]()
expect("")
timers[4]()
expect("VoiceStart,VoiceSettings")
controller.stop("script reset",true)
expect("VoiceStop")
print("Upstream voice lifecycle / restart cancellation passed")
