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
uniform vec2 u_size;
uniform float u_time;
uniform float u_cloud_speed;
uniform float u_sky_limit;
uniform float u_smoke_speed;
uniform vec4 u_smoke_rect;
vec4 source(vec2 pixel){
 vec2 uv=mix(u_uv_rect.xy,u_uv_rect.zw,clamp((floor(pixel)+vec2(0.5))/u_size,vec2(0.0),vec2(1.0)));
 return texture2D(gm_BaseTexture,uv);
}
float smoke_mask(vec4 pixel,vec4 sky){return smoothstep(0.035,0.07,pixel.r-sky.r);}
void main(){
 vec2 pixel=(v_vTexcoord-u_uv_rect.xy)/(u_uv_rect.zw-u_uv_rect.xy)*u_size;
 vec4 colour=texture2D(gm_BaseTexture,v_vTexcoord);
 if(pixel.y<u_sky_limit){
  // Move the painted sky/cloud band as one image, with a soft transition only in empty sky.
  float drift=1.0-smoothstep(u_sky_limit-90.0,u_sky_limit,pixel.y);
  vec2 moving=pixel;moving.x=mod(pixel.x-floor(u_time*u_cloud_speed*drift),u_size.x-2.0);
  colour=source(moving);
  // Keep the original sky gradient stationary so wrapping clouds do not leave a vertical seam.
  float gradient_y=clamp(pixel.y/u_sky_limit,0.0,1.0);
  vec3 gradient_top=source(vec2(u_size.x-8.0,2.0)).rgb-source(vec2(8.0,2.0)).rgb;
  vec3 gradient_bottom=source(vec2(u_size.x-8.0,u_sky_limit)).rgb-source(vec2(8.0,u_sky_limit)).rgb;
  vec3 correction=mix(gradient_top,gradient_bottom,gradient_y)*(pixel.x-moving.x)/(u_size.x-16.0);
  colour.rgb=clamp(colour.rgb+correction,vec3(0.0),vec3(1.0));
 }
 if(pixel.x>=u_smoke_rect.x&&pixel.x<=u_smoke_rect.z&&pixel.y>=u_smoke_rect.y&&pixel.y<u_smoke_rect.w){
  vec4 clean_sky=source(vec2(pixel.x-110.0,pixel.y));
  float original=smoke_mask(colour,clean_sky);
  colour=mix(colour,clean_sky,original);
  float height=u_smoke_rect.w-pixel.y;
  float period=69.0;
  vec2 moving=vec2(pixel.x-sin(height*0.065+u_time*0.7)*3.0-height*0.04,
   550.0+mod(pixel.y-550.0+u_time*u_smoke_speed,period));
  moving=floor(moving/2.0)*2.0;
  vec4 puff=source(moving);vec4 puff_sky=source(vec2(moving.x-110.0,moving.y));
  float opacity=smoke_mask(puff,puff_sky);
  opacity*=smoothstep(u_smoke_rect.y,u_smoke_rect.y+24.0,pixel.y);
  opacity*=mix(0.45,0.95,clamp((pixel.y-u_smoke_rect.y)/(u_smoke_rect.w-u_smoke_rect.y),0.0,1.0));
  colour=mix(colour,puff,opacity);
 }
 gl_FragColor=v_vColour*colour;
}

