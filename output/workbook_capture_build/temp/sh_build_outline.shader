attribute vec3 in_Position;
attribute vec4 in_Colour;
attribute vec2 in_TextureCoord;
varying vec2 v_vTexcoord;
varying vec4 v_vColour;
void main(){gl_Position=gm_Matrices[MATRIX_WORLD_VIEW_PROJECTION]*vec4(in_Position,1.0);v_vColour=in_Colour;v_vTexcoord=in_TextureCoord;}

//######################_==_YOYO_SHADER_MARKER_==_######################@~
// 건축 구역 흰 테두리: 불투명 픽셀 바로 옆(상하좌우)에 있는, 불투명하지 않은 픽셀만 흰색으로 칠합니다.
// 반투명 픽셀(그림자 등)은 테두리를 만들지 않고, 테두리 자리에 있으면 흰색으로 덮입니다.
varying vec2 v_vTexcoord;
varying vec4 v_vColour;
uniform vec2 u_texel;
void main(){
 if(texture2D(gm_BaseTexture,v_vTexcoord).a>=0.99)discard;
 float n=max(
  max(texture2D(gm_BaseTexture,v_vTexcoord+vec2(u_texel.x,0.0)).a,texture2D(gm_BaseTexture,v_vTexcoord-vec2(u_texel.x,0.0)).a),
  max(texture2D(gm_BaseTexture,v_vTexcoord+vec2(0.0,u_texel.y)).a,texture2D(gm_BaseTexture,v_vTexcoord-vec2(0.0,u_texel.y)).a));
 if(n<0.99)discard;
 gl_FragColor=vec4(1.0,1.0,1.0,v_vColour.a);
}

