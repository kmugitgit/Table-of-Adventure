// 횃불 빛 지도: 빛 지도 픽셀 좌표를 조각 셰이더로 넘깁니다 (scr_wild_time).
attribute vec3 in_Position;
attribute vec4 in_Colour;
attribute vec2 in_TextureCoord;
varying vec2 v_vTexcoord;
varying vec4 v_vColour;
varying vec2 v_vWorld;
void main()
{
    vec4 world = gm_Matrices[MATRIX_WORLD] * vec4(in_Position, 1.0);
    v_vWorld = world.xy;
    gl_Position = gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION] * vec4(in_Position, 1.0);
    v_vColour = in_Colour;
    v_vTexcoord = in_TextureCoord;
}

//######################_==_YOYO_SHADER_MARKER_==_######################@~
// 횃불 빛 지도 (wild_light_draw): 빛마다 가장자리까지 부드럽게 식는 값을 구하고, 겹치면 "1 - 곱"으로
// 합쳐서 겹친 자리가 갑자기 밝아지거나 무늬가 생기지 않게 합니다. 결과 색은 어둠 색(u_base)에서
// 따뜻한 빛 색(u_warm)으로 이어집니다. u_lights: (x, y, 반경) 반복.
varying vec2 v_vTexcoord;
varying vec4 v_vColour;
varying vec2 v_vWorld;
uniform vec3 u_lights[64];
uniform float u_count;
uniform vec3 u_base;
uniform vec3 u_warm;

void main()
{
    float dark = 1.0;
    for (int i = 0; i < 64; i++)
    {
        if (float(i) >= u_count) break;
        vec3 light = u_lights[i];
        float d = distance(v_vWorld, light.xy) / light.z;
        if (d < 1.0)
        {
            float t = 1.0 - d;
            float f = t * t * t * (t * (t * 6.0 - 15.0) + 10.0);   // 가장자리에서 기울기 0 (smootherstep)
            f = mix(f, f * f, 0.35);                                // 안쪽을 더 밝게, 바깥은 더 길게 식힘
            dark *= 1.0 - f;
        }
    }
    float lit = 1.0 - dark;
    vec3 lit_colour = mix(u_warm, vec3(1.0), 0.28 * lit * lit);
    // 밝은 쪽으로 갈수록 어둠 색보다 위로만 올라가게 합니다.
    vec3 result = mix(u_base, max(lit_colour, u_base), lit);
    gl_FragColor = vec4(result, 1.0);
}

