/// One cache pixel per terrain tile; only dirty cells are redrawn after the initial build.
function minimap_initialize(){
 if(variable_global_exists("minimap"))return;
 global.minimap={surface:-1,map:-1,width:0,height:0,rebuild:true,expanded:false,zoom:0,pending:[],marked:[],pixels_updated:0,
  // grass / dirt / wet dirt / water / farmland / watered farmland
  palette:[make_color_rgb(49,121,58),make_color_rgb(153,103,58),make_color_rgb(112,76,46),make_color_rgb(53,136,180),make_color_rgb(115,69,39),make_color_rgb(69,43,29)],
  blank:make_color_rgb(27,31,25),
  // Dominant terrain coverage of each tile in spr_tiles; transparent pixels do not vote.
  materials:[-1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,-1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,-1,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,-1,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,-1,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,-1,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5]};
}
function minimap_invalidate(){minimap_initialize();global.minimap.rebuild=true;}
function minimap_tile_changed(_map,_col,_row){
 if(!variable_global_exists("minimap"))return;var m=global.minimap;
 if(m.map!=_map||m.rebuild||_col<0||_row<0||_col>=m.width||_row>=m.height)return;
 var cell=_row*m.width+_col;if(!m.marked[cell]){m.marked[cell]=true;array_push(m.pending,cell);}
}
function minimap_tile_colour(_data){
 var m=global.minimap;var index=tile_get_index(_data);
 if(index<1||index>=array_length(m.materials))return m.blank;
 var material=m.materials[index];return material<0?m.blank:m.palette[material];
}
function minimap_update(_map){
 minimap_initialize();var m=global.minimap;
 if(_map==-1||tilemap_get_tileset(_map)!=ts_all)return false;
 var mw=tilemap_get_width(_map);var mh=tilemap_get_height(_map);
 if(m.map!=_map||m.width!=mw||m.height!=mh){
  if(surface_exists(m.surface))surface_free(m.surface);
  m.surface=-1;m.map=_map;m.width=mw;m.height=mh;m.rebuild=true;
 }
 if(!surface_exists(m.surface)){m.surface=surface_create(mw,mh);m.rebuild=true;}
 if(!surface_exists(m.surface))return false;
 if(!m.rebuild&&array_length(m.pending)==0){m.pixels_updated=0;return true;}
 var colour=draw_get_color();var alpha=draw_get_alpha();var scissor=gpu_get_scissor();
 if(!surface_set_target(m.surface))return false;
 gpu_set_scissor(0,0,mw,mh);draw_set_alpha(1);m.pixels_updated=0;
 if(m.rebuild){
  draw_clear_alpha(m.blank,1);
  for(var row=0;row<mh;row++)for(var col=0;col<mw;col++){
   draw_set_color(minimap_tile_colour(tilemap_get(_map,col,row)));draw_point(col+0.5,row+0.5);m.pixels_updated++;
  }
  m.marked=array_create(mw*mh,false);m.rebuild=false;
 }else{
  for(var i=0;i<array_length(m.pending);i++){
   var cell=m.pending[i];var col=cell mod mw;var row=cell div mw;
   draw_set_color(minimap_tile_colour(tilemap_get(_map,col,row)));draw_point(col+0.5,row+0.5);m.marked[cell]=false;m.pixels_updated++;
  }
 }
 m.pending=[];surface_reset_target();gpu_set_scissor(scissor);draw_set_color(colour);draw_set_alpha(alpha);return true;
}
function minimap_step(_controller){
 minimap_initialize();var m=global.minimap;
 if(room!=rm_main){m.expanded=false;return false;}
 if(global.developer.open||_controller.item_book_open||_controller.menu_page!=TitleMenuPage.Playing){m.expanded=false;return false;}
 if(keyboard_check_pressed(ord("M"))){m.expanded=!m.expanded;if(m.expanded)m.zoom=0;_controller.gameplay_input_blocked=true;return true;}
 if(m.expanded){
  if(keyboard_check_pressed(vk_escape))m.expanded=false;
  else m.zoom=clamp(m.zoom+mouse_wheel_up()-mouse_wheel_down(),0,5);
  _controller.gameplay_input_blocked=true;return true;
 }
 return false;
}
function minimap_disc(_cx,_cy,_radius){
 draw_primitive_begin(pr_trianglefan);draw_vertex(_cx,_cy);
 for(var i=0;i<=128;i++)draw_vertex(_cx+lengthdir_x(_radius,i*360/128),_cy+lengthdir_y(_radius,i*360/128));
 draw_primitive_end();
}
function minimap_draw(_controller){
 minimap_initialize();if(room!=rm_main)return;
 var hero=instance_find(obj_main_chr_girl,0);if(hero==noone||!minimap_update(hero.terrain_tilemap))return;
 var m=global.minimap;var map=hero.terrain_tilemap;
 var col=clamp(floor((hero.x-tilemap_get_x(map))/tilemap_get_tile_width(map)),0,m.width-1);
 var feet=hero.y+(sprite_get_bbox_bottom(hero.sprite_index)-sprite_get_yoffset(hero.sprite_index))*hero.image_yscale;
 var row=clamp(floor((feet-tilemap_get_y(map))/tilemap_get_tile_height(map)),0,m.height-1);
 var old_colour=draw_get_color();var old_alpha=draw_get_alpha();var old_font=draw_get_font();var old_h=draw_get_halign();var old_v=draw_get_valign();var old_filter=gpu_get_texfilter();
 var scale=min(display_get_gui_width()/960,display_get_gui_height()/540);
 var tiles=64;var dot=max(1,floor(2*scale));var left=round(20*scale);var top=round(20*scale);
 var origin_col=col-floor(tiles/2);var origin_row=row-floor(tiles/2);
 if(m.expanded){
  tiles=ceil(sqrt(sqr(m.width)+sqr(m.height)))+4;if(tiles mod 2!=0)tiles++;
  dot=max(1,floor(min(display_get_gui_width()-80*scale,display_get_gui_height()-100*scale)/tiles));
  // Integer dot sizes keep terrain pixels crisp at every wheel zoom level.
  // Level zero shows the whole map; zoomed views focus on the player's position.
  var zoom_factor=1+m.zoom;
  tiles=ceil(tiles/zoom_factor);if(tiles mod 2!=0)tiles++;
  dot*=zoom_factor;
  left=floor((display_get_gui_width()-tiles*dot)/2);top=floor((display_get_gui_height()-tiles*dot)/2);
  origin_col=m.zoom==0?floor((m.width-tiles)/2):col-floor(tiles/2);
  origin_row=m.zoom==0?floor((m.height-tiles)/2):row-floor(tiles/2);
  draw_set_color(c_black);draw_set_alpha(0.7);draw_rectangle(0,0,display_get_gui_width(),display_get_gui_height(),false);
 }
 var size=tiles*dot;var radius=size/2;var border=max(2,round(3*scale));
 draw_set_alpha(1);gpu_set_texfilter(false);draw_set_color(make_color_rgb(192,145,78));
 if(m.expanded)minimap_disc(left+radius,top+radius,radius+border);
 else draw_rectangle(left-border,top-border,left+size+border,top+size+border,false);
 draw_set_color(m.blank);
 if(m.expanded)minimap_disc(left+radius,top+radius,radius);else draw_rectangle(left,top,left+size,top+size,false);
 draw_set_color(c_white);
 // Clip each logical row to a circle, without shaders or fractional pixel sampling.
 for(var line=0;line<tiles;line++){
  var source_row=origin_row+line;if(source_row<0||source_row>=m.height)continue;
  var first=0;var last=tiles-1;
  if(m.expanded){var dy=line+0.5-tiles/2;var half=sqrt(max(0,sqr(tiles/2)-sqr(dy)));first=ceil(tiles/2-half);last=floor(tiles/2+half)-1;}
  first=max(first,-origin_col);last=min(last,m.width-1-origin_col);
  if(last>=first)draw_surface_part_ext(m.surface,origin_col+first,source_row,last-first+1,1,left+first*dot,top+line*dot,dot,dot,c_white,1);
 }
 var px=round(left+(col-origin_col+0.5)*dot);var py=round(top+(row-origin_row+0.5)*dot);var marker=max(2,dot);
 draw_set_color(c_black);draw_rectangle(px-marker-1,py-marker-1,px+marker+1,py+marker+1,false);
 draw_set_color(make_color_rgb(255,239,153));draw_rectangle(px-marker,py-marker,px+marker,py+marker,false);
 draw_set_font(_controller.panel_font);draw_set_halign(fa_center);draw_set_valign(fa_top);draw_set_color(make_color_rgb(255,231,185));
 draw_set_color(old_colour);draw_set_alpha(old_alpha);draw_set_font(old_font);draw_set_halign(old_h);draw_set_valign(old_v);gpu_set_texfilter(old_filter);
}
function minimap_cleanup(){
 if(variable_global_exists("minimap")&&surface_exists(global.minimap.surface)){surface_free(global.minimap.surface);global.minimap.surface=-1;}
}
