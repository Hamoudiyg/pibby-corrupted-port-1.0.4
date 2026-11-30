#pragma header

#ifdef GL_ES
precision highp float;
#endif

uniform float iTime;
uniform int invert;

void main()
{
    vec2 uv = openfl_TextureCoordv.xy;
    vec2 fragCoord = openfl_TextureCoordv * openfl_TextureSize;
    vec2 iResolution = openfl_TextureSize;
    vec4 color = flixel_texture2D(bitmap, fragCoord.xy / iResolution.xy);
    float alpha = flixel_texture2D(bitmap, uv).a;

    if (invert == 0)
    {
        gl_FragColor = color;
    }
    else
    {
        gl_FragColor = vec4(alpha - color.rgb, alpha);
    }
}