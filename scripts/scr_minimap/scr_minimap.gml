/// One cache pixel per terrain tile; only dirty cells are redrawn after the initial build.
function minimap_initialize(){
 if(variable_global_exists("minimap"))return;
 global.minimap={surface:-1,map:-1,width:0,height:0,rebuild:true,expanded:false,zoom:0,view_surface:-1,centre_col:0,centre_row:0,dragging:false,drag_x:0,drag_y:0,pending:[],marked:[],pixels_updated:0,
  // grass / dirt / wet dirt / water / farmland / watered farmland
  palette:[make_color_rgb(49,121,58),make_color_rgb(153,103,58),make_color_rgb(112,76,46),make_color_rgb(53,136,180),make_color_rgb(115,69,39),make_color_rgb(69,43,29)],
  blank:make_color_rgb(27,31,25),
  // Dominant terrain coverage of each tile in spr_tiles; transparent pixels do not vote.
  materials:[-1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,-1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,-1,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,-1,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,3,-1,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,4,-1,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5,5]};
}
// The wild has no map until its loading screen is done.
function minimap_room_supported(){return room==rm_main||(room==rm_survival&&!wild_world_loading());}
// The survival room colours each tile from its own map data and hides unexplored cells.
function minimap_cell_colour(_map,_col,_row){
 if(room==rm_survival)return wild_minimap_colour(_col,_row);
 return minimap_tile_colour(tilemap_get(_map,_col,_row));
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
   draw_set_color(minimap_cell_colour(_map,col,row));draw_point(col+0.5,row+0.5);m.pixels_updated++;
  }
  m.marked=array_create(mw*mh,false);m.rebuild=false;
 }else{
  for(var i=0;i<array_length(m.pending);i++){
   var cell=m.pending[i];var col=cell mod mw;var row=cell div mw;
   draw_set_color(minimap_cell_colour(_map,col,row));draw_point(col+0.5,row+0.5);m.marked[cell]=false;m.pixels_updated++;
  }
 }
 m.pending=[];surface_reset_target();gpu_set_scissor(scissor);draw_set_color(colour);draw_set_alpha(alpha);return true;
}
function minimap_layout(){
 // 농장과 야생 모두 나무 틀 지도(scr_wild_minimap)를 씁니다.
 if(room==rm_survival||room==rm_main)return wild_map_layout();
 var m=global.minimap;var scale=min(display_get_gui_width()/960,display_get_gui_height()/540);
 var size=64*max(1,floor(2*scale));var dot=size/64;
 var left=round(20*scale);var top=round(20*scale);
 if(m.expanded){
  var whole=ceil(sqrt(sqr(m.width)+sqr(m.height)))+4;
  var base_dot=max(1,floor(min(display_get_gui_width()-80*scale,display_get_gui_height()-100*scale)/whole));
  size=whole*base_dot;dot=base_dot*(1+m.zoom);
  left=floor((display_get_gui_width()-size)/2);top=floor((display_get_gui_height()-size)/2);
 }
 return {left:left,top:top,size:size,dot:dot,scale:scale,radius:size/2,cx:left+size/2,cy:top+size/2};
}
function minimap_pointer(){return {x:device_mouse_x_to_gui(0),y:device_mouse_y_to_gui(0)};}
function minimap_inside(_point,_view){
 if(variable_struct_exists(_view,"rect"))return point_in_rectangle(_point.x,_point.y,_view.left,_view.top,_view.left+_view.w,_view.top+_view.h);
 return point_distance(_point.x,_point.y,_view.cx,_view.cy)<=_view.radius;}
function minimap_step(_controller){
 minimap_initialize();var m=global.minimap;
 if(!minimap_room_supported()||global.developer.open||_controller.item_book_open||_controller.menu_page!=TitleMenuPage.Playing){m.expanded=false;m.dragging=false;return false;}
 if(keyboard_check_pressed(ord("M"))){
  m.expanded=!m.expanded;m.dragging=false;
  if(m.expanded){
   m.zoom=0;var hero=instance_find(obj_main_chr_girl,0);
   m.centre_col=tilemap_get_width(hero.terrain_tilemap)/2;m.centre_row=tilemap_get_height(hero.terrain_tilemap)/2;
   if(room==rm_survival){var open_cell=wild_map_hero_cell(hero);m.centre_col=open_cell.col;m.centre_row=open_cell.row;}
  }
  _controller.gameplay_input_blocked=true;return true;
 }
 if(!m.expanded){m.dragging=false;return false;}
 _controller.gameplay_input_blocked=true;
 // Let the persistent menu controller handle the same ESC press as Pause.
 if(keyboard_check_pressed(vk_escape)){m.expanded=false;m.dragging=false;return false;}
 // Recenter on the player's feet without changing the current zoom.
 if(keyboard_check_pressed(vk_space)){
  var focus_hero=instance_find(obj_main_chr_girl,0);
  if(focus_hero!=noone&&focus_hero.terrain_tilemap!=-1){
   var focus_map=focus_hero.terrain_tilemap;
   var focus_feet=focus_hero.y+(sprite_get_bbox_bottom(focus_hero.sprite_index)-sprite_get_yoffset(focus_hero.sprite_index))*focus_hero.image_yscale;
   m.centre_col=clamp((focus_hero.x-tilemap_get_x(focus_map))/tilemap_get_tile_width(focus_map),0,tilemap_get_width(focus_map));
   m.centre_row=clamp((focus_feet-tilemap_get_y(focus_map))/tilemap_get_tile_height(focus_map),0,tilemap_get_height(focus_map));
  }
  m.dragging=false;return true;
 }
 var point=minimap_pointer();var view=minimap_layout();var wheel=mouse_wheel_up()-mouse_wheel_down();
 if(wheel!=0){
  var old_dot=view.dot;m.zoom=clamp(m.zoom+wheel,0,5);view=minimap_layout();
  // Zoom around the cursor's map position without moving the circular window.
  if(minimap_inside(point,view)){
   m.centre_col+=(point.x-view.cx)/old_dot-(point.x-view.cx)/view.dot;
   m.centre_row+=(point.y-view.cy)/old_dot-(point.y-view.cy)/view.dot;
  }
 }
 if(mouse_check_button_pressed(mb_left)&&minimap_inside(point,view)){m.dragging=true;m.drag_x=point.x;m.drag_y=point.y;}
 if(m.dragging){
  m.centre_col-=(point.x-m.drag_x)/view.dot;m.centre_row-=(point.y-m.drag_y)/view.dot;
  m.drag_x=point.x;m.drag_y=point.y;
  if(mouse_check_button_released(mb_left)||!mouse_check_button(mb_left))m.dragging=false;
 }
 m.centre_col=clamp(m.centre_col,0,m.width);m.centre_row=clamp(m.centre_row,0,m.height);
 return true;
}
function minimap_disc(_cx,_cy,_radius){
 draw_primitive_begin(pr_trianglefan);draw_vertex(_cx,_cy);
 for(var i=0;i<=256;i++)draw_vertex(_cx+lengthdir_x(_radius,i*360/256),_cy+lengthdir_y(_radius,i*360/256));
 draw_primitive_end();
}
function minimap_landmarks(){
 var result=[];var map=global.minimap.map;var tw=tilemap_get_tile_width(map);var th=tilemap_get_tile_height(map);
 for(var i=0;i<instance_number(obj_windmill);i++){
  var building=instance_find(obj_windmill,i);var door=building.windmill_point(0);
  array_push(result,{col:(door.x-tilemap_get_x(map))/tw,row:(door.y-tilemap_get_y(map))/th,kind:"shop",name:"상점",colour:make_color_rgb(242,194,77)});
 }
 for(var i=0;i<instance_number(obj_restaurant_test);i++){
  var building=instance_find(obj_restaurant_test,i);var door=building.restaurant_point(53,203);
  array_push(result,{col:(door.x-tilemap_get_x(map))/tw,row:(door.y-tilemap_get_y(map))/th,kind:"restaurant",name:"식당",colour:make_color_rgb(224,105,78)});
 }
 // 야생 식당: 설계도를 설치한 자리부터 표시합니다 (scr_restaurant).
 var restaurant_marks=restaurant_map_landmarks(map);for(var i=0;i<array_length(restaurant_marks);i++)array_push(result,restaurant_marks[i]);
 if(room==rm_survival){var wild_marks=wild_minimap_landmarks(map);for(var i=0;i<array_length(wild_marks);i++)array_push(result,wild_marks[i]);}
 return result;
}
// Only visible markers can be hovered; choose the nearest if their hit boxes overlap.
function minimap_landmark_hover(_view,_landmarks,_offset_x,_offset_y,_marker,_point){
 if(_point.x<_view.left||_point.x>_view.left+_view.size||_point.y<_view.top||_point.y>_view.top+_view.size)return -1;
 if(global.minimap.expanded&&!minimap_inside(_point,_view))return -1;
 var nearest=-1;var best=1000000000;
 for(var i=0;i<array_length(_landmarks);i++){
  var px=_view.left+round(_offset_x+_landmarks[i].col*_view.dot);var py=_view.top+round(_offset_y+_landmarks[i].row*_view.dot);
  if(_point.x<px-_marker-3||_point.x>px+_marker+3||_point.y<py-_marker*2-2||_point.y>py+_marker+2)continue;
  var distance=point_distance(_point.x,_point.y,px,py);
  if(distance<best){nearest=i;best=distance;}
 }return nearest;
}
function minimap_draw_tooltip(_controller,_view){
 var label=global.minimap.hovered_label;if(!is_struct(label))return;
 draw_set_font(_controller.panel_font);draw_set_halign(fa_left);draw_set_valign(fa_top);draw_set_alpha(1);
 var text_scale=max(1,floor(_view.scale));var width=ceil(string_width(label.name)*text_scale)+12;var height=ceil(string_height(label.name)*text_scale)+8;
 var left=round(clamp(label.x-width/2,6,display_get_gui_width()-width-6));var top=round(clamp(label.y,6,display_get_gui_height()-height-6));
 draw_set_color(make_color_rgb(192,145,78));draw_rectangle(left,top,left+width,top+height,false);
 draw_set_color(make_color_rgb(30,23,17));draw_rectangle(left+1,top+1,left+width-1,top+height-1,false);
 draw_set_color(make_color_rgb(255,233,187));draw_text_transformed(left+6,top+4,label.name,text_scale,text_scale,0);
}
function minimap_render_view(_controller,_hero,_view){
 var m=global.minimap;var map=m.map;
 var feet=_hero.y+(sprite_get_bbox_bottom(_hero.sprite_index)-sprite_get_yoffset(_hero.sprite_index))*_hero.image_yscale;
 var col=(_hero.x-tilemap_get_x(map))/tilemap_get_tile_width(map);var row=(feet-tilemap_get_y(map))/tilemap_get_tile_height(map);
 var centre_col=m.expanded?m.centre_col:floor(col)+0.5;var centre_row=m.expanded?m.centre_row:floor(row)+0.5;
 var offset_x=round(_view.size/2-centre_col*_view.dot);var offset_y=round(_view.size/2-centre_row*_view.dot);
 if(surface_exists(m.view_surface)&&(surface_get_width(m.view_surface)!=_view.size||surface_get_height(m.view_surface)!=_view.size))surface_free(m.view_surface);
 if(!surface_exists(m.view_surface))m.view_surface=surface_create(_view.size,_view.size);
 // Capture the caller's clipping rectangle BEFORE switching targets: the new surface
 // changes the default scissor to its own size, which must never leak back into the GUI.
 var old_scissor=gpu_get_scissor();
 if(!surface_exists(m.view_surface)||!surface_set_target(m.view_surface))return false;
 gpu_set_scissor(0,0,_view.size,_view.size);draw_clear_alpha(m.blank,1);
 draw_set_alpha(1);draw_set_color(c_white);gpu_set_texfilter(false);
 draw_surface_ext(m.surface,offset_x,offset_y,_view.dot,_view.dot,0,c_white,1);
 var landmarks=minimap_landmarks();var marker=max(4,round(4*_view.scale));var text_scale=max(1,floor(_view.scale));
 m.hovered_label=undefined;
 if(_controller.menu_page==TitleMenuPage.Playing&&!_controller.item_book_open&&!global.developer.open&&!m.dragging){
  var hovered=minimap_landmark_hover(_view,landmarks,offset_x,offset_y,marker,minimap_pointer());
  if(hovered!=-1){var hit=landmarks[hovered];m.hovered_label={name:hit.name,x:_view.left+offset_x+hit.col*_view.dot,y:_view.top+offset_y+hit.row*_view.dot+marker+5};}
 }
 for(var i=0;i<array_length(landmarks);i++){
  var landmark=landmarks[i];var px=round(offset_x+landmark.col*_view.dot);var py=round(offset_y+landmark.row*_view.dot);
  // A house with a gold coin for the shop, and a red house with utensils for the restaurant.
  draw_set_color(make_color_rgb(25,20,16));draw_rectangle(px-marker-2,py-marker,px+marker+2,py+marker+2,false);
  draw_triangle(px-marker-3,py-marker,px+marker+3,py-marker,px,py-marker*2-2,false);
  draw_set_color(landmark.colour);draw_rectangle(px-marker,py-marker,px+marker,py+marker,false);
  draw_triangle(px-marker-1,py-marker,px+marker+1,py-marker,px,py-marker*2,false);
  draw_set_color(make_color_rgb(255,245,203));
  if(landmark.kind=="shop")draw_circle(px,py,max(1,marker*0.35),false);
  else {draw_line_width(px-marker/2,py-marker/2,px+marker/2,py+marker/2,max(1,text_scale));draw_line_width(px-marker/2,py+marker/2,px+marker/2,py-marker/2,max(1,text_scale));}

 }
 var px=round(offset_x+col*_view.dot);var py=round(offset_y+row*_view.dot);var player_size=max(2,round(2*_view.scale));
 draw_set_color(c_black);draw_rectangle(px-player_size-1,py-player_size-1,px+player_size+1,py+player_size+1,false);
 draw_set_color(make_color_rgb(255,239,153));draw_rectangle(px-player_size,py-player_size,px+player_size,py+player_size,false);
 surface_reset_target();gpu_set_scissor(old_scissor);return true;
}
function minimap_present(_view){
 var m=global.minimap;var border=max(2,round(3*_view.scale));draw_set_alpha(1);draw_set_color(make_color_rgb(192,145,78));
 if(m.expanded){
  minimap_disc(_view.cx,_view.cy,_view.radius+border);
  var texture=surface_get_texture(m.view_surface);var uv=texture_get_uvs(texture);
  shader_set(sh_minimap_circle);
  shader_set_uniform_f(shader_get_uniform(sh_minimap_circle,"u_uv_rect"),uv[0],uv[1],uv[2],uv[3]);
  shader_set_uniform_f(shader_get_uniform(sh_minimap_circle,"u_edge"),1/_view.size);
  draw_set_color(c_white);draw_surface(m.view_surface,_view.left,_view.top);shader_reset();
 }else{
  draw_rectangle(_view.left-border,_view.top-border,_view.left+_view.size+border,_view.top+_view.size+border,false);
  draw_set_color(c_white);draw_surface(m.view_surface,_view.left,_view.top);
 }
}
function minimap_draw(_controller){
 minimap_initialize();if(!minimap_room_supported())return;
 var hero=instance_find(obj_main_chr_girl,0);if(hero==noone)return;
 wild_minimap_reveal(hero);if(!minimap_update(hero.terrain_tilemap))return;
 var old_colour=draw_get_color();var old_alpha=draw_get_alpha();var old_font=draw_get_font();var old_h=draw_get_halign();var old_v=draw_get_valign();var old_filter=gpu_get_texfilter();var old_shader=shader_current();
 shader_reset();
 // The survival room has its own framed map UI (scr_wild_minimap).
 if(room==rm_survival||room==rm_main)wild_map_draw(_controller,hero);
 else{var view=minimap_layout();
 if(minimap_render_view(_controller,hero,view)){
  if(global.minimap.expanded){draw_set_color(c_black);draw_set_alpha(0.7);draw_rectangle(0,0,display_get_gui_width(),display_get_gui_height(),false);}
  draw_set_color(c_white);draw_set_alpha(1);gpu_set_texfilter(false);minimap_present(view);
  minimap_draw_tooltip(_controller,view);
 }}
 if(old_shader==-1)shader_reset();else shader_set(old_shader);
 draw_set_color(old_colour);draw_set_alpha(old_alpha);draw_set_font(old_font);draw_set_halign(old_h);draw_set_valign(old_v);gpu_set_texfilter(old_filter);
}
function minimap_cleanup(){
 if(!variable_global_exists("minimap"))return;
 if(surface_exists(global.minimap.surface)){surface_free(global.minimap.surface);global.minimap.surface=-1;}
 if(surface_exists(global.minimap.view_surface)){surface_free(global.minimap.view_surface);global.minimap.view_surface=-1;}
}
