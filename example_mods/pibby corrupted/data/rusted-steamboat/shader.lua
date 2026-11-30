function onCreatePost()
    makeLuaSprite("Shader1")
    setSpriteShader("Shader1", "Glitchy")

    makeLuaSprite("Shader2")
    setSpriteShader("Shader2", "shift glitch")

    makeLuaSprite("Shader3")
    setSpriteShader("Shader3", "old film")

    -- ضبط Glitchy بقيمة هادئة
    setShaderFloat("Shader1", "AMT", 0.012)
    setShaderFloat("Shader1", "SPEED", 0.3)

    -- خفض قوة shift glitch لتفادي الشريط الأسود والتشويه العنيف
    setShaderFloat("Shader2", "range", 0.015)
    setShaderFloat("Shader2", "noiseQuality", 200.0)
    setShaderFloat("Shader2", "noiseIntensity", 0.0012)
    setShaderFloat("Shader2", "offsetIntensity", 0.0012)
    setShaderFloat("Shader2", "colorR", 0.12)
    setShaderFloat("Shader2", "colorG", 0.12)
    setShaderFloat("Shader2", "colorB", 0.12)

    runHaxeCode([[
        try {
            game.initLuaShader("Glitchy");
            game.initLuaShader("shift glitch");
            game.initLuaShader("old film");

            var o1 = game.getLuaObject("Shader1");
            var o2 = game.getLuaObject("Shader2");
            var o3 = game.getLuaObject("Shader3");

            if (o1 != null && o1.shader == null) o1.shader = game.createRuntimeShader("Glitchy");
            if (o2 != null && o2.shader == null) o2.shader = game.createRuntimeShader("shift glitch");
            if (o3 != null && o3.shader == null) o3.shader = game.createRuntimeShader("old film");

            var camFilters = [];
            if (o3 != null && o3.shader != null) camFilters.push(new openfl.filters.ShaderFilter(o3.shader));
            if (o1 != null && o1.shader != null) camFilters.push(new openfl.filters.ShaderFilter(o1.shader));
            if (o2 != null && o2.shader != null) camFilters.push(new openfl.filters.ShaderFilter(o2.shader));

            var otherFilters = [];
            if (o3 != null && o3.shader != null) otherFilters.push(new openfl.filters.ShaderFilter(o3.shader));

            if (game.camGame != null) game.camGame.setFilters(camFilters);
            if (game.camHUD != null) game.camHUD.setFilters(camFilters);
            if (game.camOther != null) game.camOther.setFilters(otherFilters);
        } catch (e:Dynamic) {
            trace("Shader error: " + e);
        }
    ]])
end

function onUpdatePost()
    local t = os.clock()
    setShaderFloat("Shader1", "iTime", t)
    setShaderFloat("Shader2", "iTime", t)
    setShaderFloat("Shader3", "iTime", t)
end