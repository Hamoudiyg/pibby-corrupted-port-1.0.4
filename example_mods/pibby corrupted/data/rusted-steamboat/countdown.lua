local countdownStart = false

function onCreate()
    precacheSound('te')
    precacheSound('te end')
    setProperty('skipCountdown', true)

    makeAnimatedLuaSprite('countdown', 'Countdown old', 0, 0)
    addAnimationByPrefix('countdown', 'Idle', 'Counting', 10, false)
    scaleObject('countdown', 2, 2)
    setProperty('countdown.visible', false)
    setProperty('countdown.camera', instanceArg('camOther'), false, true)
    setSpriteShader('countdown', 'old film')
    addLuaSprite('countdown', false)

    if luaSpriteExists('vig') then
        setProperty('vig.zIndex', getProperty('countdown.zIndex') + 1)
    end
end

function onCreatePost()
    runTimer('countdownStart', 1)
end

function onTimerCompleted(t)
    if t == 'countdownStart' then
        setProperty('countdown.visible', true)
        playAnim('countdown', 'Idle', true)
        runTimer('countdownDone', 6)
        playSound('te', 1)
        runTimer('playsound', 1, 4)
        runTimer('playsoundEnd', 5)
    elseif t == 'playsound' then
        playSound('te', 1)
    elseif t == 'playsoundEnd' then
        playSound('te end', 1)
    elseif t == 'countdownDone' then
        removeLuaSprite('countdown', true)
        countdownStart = true
        startCountdown()
    end
end

function onUpdatePost()
    if luaSpriteExists('countdown') then
        setShaderFloat('countdown', 'iTime', os.clock())
    end
end

function onStartCountdown()
    if not countdownStart then
        return Function_Stop
    end
    return Function_Continue
end