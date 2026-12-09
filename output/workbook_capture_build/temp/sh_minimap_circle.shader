attribute vec3 in_Position;
attribute vec4 in_Colour;
attribute vec2 in_TextureCoord;
varying vec2 v_vTexcoord;
varying vec4 v_vColour;
void main(){gl_Position=gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION]*vec4(in_Position,1.0);v_vColour=in_Colour;v_vTexcoord=in_TextureCoord;}

//######################_==_YOYO_SHADER_MARKER_==_######################@~
varying vec2 v_vTexcoord;
varying vec4 v_vColour;
uniform vec4 u_uv_rect;
uniform float u_edge;
void main(){
 vec2 local=(v_vTexcoord-u_uv_rect.xy)/(u_uv_rect.zw-u_uv_rect.xy);
 float distance_from_centre=length(local-vec2(0.5));
 if(distance_from_centre>0.5)discard;
 vec4 colour=v_vColour*texture2D(gm_BaseTexture,v_vTexcoord);
 colour.a*=1.0-smoothstep(0.5-u_edge,0.5,distance_from_centre);
 gl_FragColor=colour;
}

