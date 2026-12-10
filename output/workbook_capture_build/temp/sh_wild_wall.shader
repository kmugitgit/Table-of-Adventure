// Wild wall and side layers: passes the world position of each pixel to the fragment shader.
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
// Shading of the wild wall layers (see wild_wall_layer_shader).
// u_mode 0, wall layer: tops (above u_side_y) darkened by u_top_shade so they read higher than
//   the floor; the side row (16 px from u_side_y) gets a shadow under the lip, then darkens
//   toward the foot, and the first/last pixels of a strip end are darker (u_ends per column
//   from u_col0: +1 left end, +2 right end).
// u_mode 1, floor sides: the same side shading in every 16 px row.
// u_mode 2, wall foot in the water: the dark end of the side shading, carried on.
// u_hole (x, y, radius, strength): see-through circle around the hidden hero (scr_see_through).
varying vec2 v_vTexcoord;
varying vec4 v_vColour;
varying vec2 v_vWorld;
uniform float u_mode;
uniform float u_side_y;
uniform float u_top_shade;
uniform float u_col0;
uniform float u_ends[64];
uniform vec4 u_hole;
const vec3 shade_colour = vec3(18.0, 10.0, 24.0) / 255.0;

float side_shade(float py)
{
    if (py < 3.0) return (3.0 - py) * 30.0 / 255.0;
    return min(py - 3.0, 12.0) * 8.0 / 255.0;
}

void main()
{
    vec4 colour = v_vColour * texture2D(gm_BaseTexture, v_vTexcoord);
    float a;
    if (u_mode > 1.5)
    {
        a = (100.0 + 2.0 * floor(mod(v_vWorld.y, 16.0))) / 255.0;
    }
    else if (u_mode > 0.5)
    {
        a = side_shade(floor(mod(v_vWorld.y, 16.0)));
    }
    else
    {
        float py = floor(v_vWorld.y - u_side_y);
        if (py < 0.0) a = u_top_shade;
        else
        {
            a = side_shade(py);
            float col = floor(v_vWorld.x / 16.0) - u_col0;
            float ends = 0.0;
            for (int k = 0; k < 64; k++)
                if (float(k) == col) ends = u_ends[k];
            float px = floor(mod(v_vWorld.x, 16.0));
            if (mod(ends, 2.0) > 0.5 && px < 4.0) a += (4.0 - px) * 0.05;
            if (ends > 1.5 && px > 11.0) a += (px - 11.0) * 0.05;
        }
    }
    colour.rgb = mix(colour.rgb, shade_colour, clamp(a, 0.0, 0.85));
    float hole_out = smoothstep(u_hole.z * 0.6, u_hole.z, distance(v_vWorld, u_hole.xy));
    colour.a *= mix(1.0, mix(0.22, 1.0, hole_out), u_hole.w);
    gl_FragColor = colour;
}

