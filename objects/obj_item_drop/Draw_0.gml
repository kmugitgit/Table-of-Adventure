if(!is_struct(drop_data))exit;
var item=inventory_get_item(drop_data.item_id);if(is_undefined(item)||!sprite_exists(item.sprite))exit;
var previous_colour=draw_get_color();var previous_alpha=draw_get_alpha();var previous_filter=gpu_get_texfilter();
gpu_set_texfilter(false);draw_set_color(c_black);draw_set_alpha(0.25);
if(drop_data.phase!="magnet")draw_ellipse(drop_data.home_x-4,drop_data.home_y-1,drop_data.home_x+4,drop_data.home_y+2,false);
var size=global.item_drop_rules.icon_size;
var draw_scale=min(size/sprite_get_width(item.sprite),size/sprite_get_height(item.sprite));
var sprite_frame=variable_struct_exists(item,"sprite_frame")?item.sprite_frame:0;
var bob=drop_data.phase=="ground"?sin(drop_data.age*3)*0.8:0;
var centre_x=drop_data.x;var centre_y=drop_data.y-drop_data.z-5+bob;
draw_set_alpha(1);draw_set_color(c_white);
draw_sprite_ext(item.sprite,sprite_frame,centre_x+(sprite_get_xoffset(item.sprite)-sprite_get_width(item.sprite)/2)*draw_scale,
 centre_y+(sprite_get_yoffset(item.sprite)-sprite_get_height(item.sprite)/2)*draw_scale,draw_scale,draw_scale,0,item.colour,1);
<<<<<<< HEAD
<<<<<<< Updated upstream
=======
>>>>>>> 695f36b1b98705d244f25b07d6a6e31bc6656583
if(drop_data.quantity>1){
 var hero=instance_find(obj_main_chr_girl,0);
 if(hero!=noone){
  var old_font=draw_get_font();var old_h=draw_get_halign();var old_v=draw_get_valign();
  draw_set_font(hero.inventory_quantity_font);draw_set_halign(fa_right);draw_set_valign(fa_bottom);
  var label_x=round(centre_x+size/2+2);var label_y=round(centre_y+size/2+3);var label=string(drop_data.quantity);
  draw_set_color(make_color_rgb(28,20,15));
  draw_text(label_x-1,label_y,label);draw_text(label_x+1,label_y,label);draw_text(label_x,label_y-1,label);draw_text(label_x,label_y+1,label);
  draw_set_color(make_color_rgb(255,234,186));draw_text(label_x,label_y,label);
  draw_set_font(old_font);draw_set_halign(old_h);draw_set_valign(old_v);
<<<<<<< HEAD
=======
// 2개 이상이면 아이콘 오른쪽 아래에 개수를 표시합니다.
if(drop_data.quantity>1&&drop_data.phase!="magnet"){
 var hero=instance_find(obj_main_chr_girl,0);
 if(hero!=noone&&hero.inventory_quantity_font!=-1){
  var previous_font=draw_get_font();var previous_halign=draw_get_halign();var previous_valign=draw_get_valign();
  var count_text=string(drop_data.quantity);
  var count_x=round(centre_x+size*0.5+1);var count_y=round(centre_y+size*0.5+1);
  draw_set_font(hero.inventory_quantity_font);draw_set_halign(fa_right);draw_set_valign(fa_bottom);
  draw_set_color(make_color_rgb(29,22,18));
  draw_text(count_x+1,count_y+1,count_text);draw_text(count_x+1,count_y,count_text);draw_text(count_x,count_y+1,count_text);
  draw_set_color(make_color_rgb(255,232,179));draw_text(count_x,count_y,count_text);
  draw_set_font(previous_font);draw_set_halign(previous_halign);draw_set_valign(previous_valign);
>>>>>>> Stashed changes
=======
>>>>>>> 695f36b1b98705d244f25b07d6a6e31bc6656583
 }
}
gpu_set_texfilter(previous_filter);draw_set_color(previous_colour);draw_set_alpha(previous_alpha);
