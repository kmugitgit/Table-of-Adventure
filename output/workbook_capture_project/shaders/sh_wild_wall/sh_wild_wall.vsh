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
