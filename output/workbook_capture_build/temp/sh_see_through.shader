// 가림 투명 구멍: 각 픽셀의 방 좌표를 조각 셰이더로 넘깁니다 (scr_see_through).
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
// 가림 투명 구멍 (scr_see_through): 주인공을 가린 오브젝트를 주인공 둘레의 원 안에서만 투명하게 그립니다.
// u_hole = (중심 x, 중심 y, 반지름, 세기 0~1). 가장자리는 부드럽게 이어집니다.
varying vec2 v_vTexcoord;
varying vec4 v_vColour;
varying vec2 v_vWorld;
uniform vec4 u_hole;

void main()
{
    vec4 colour = v_vColour * texture2D(gm_BaseTexture, v_vTexcoord);
    float d = distance(v_vWorld, u_hole.xy);
    float outside = smoothstep(u_hole.z * 0.6, u_hole.z, d);
    colour.a *= mix(1.0, mix(0.22, 1.0, outside), u_hole.w);
    gl_FragColor = colour;
}

