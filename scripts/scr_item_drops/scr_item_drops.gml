/// Ground drops: harvest -> bounce -> leave radius -> re-enter -> magnetic pickup.
function item_drops_initialize(){
 if(!variable_global_exists("item_drops"))global.item_drops=[];
 if(!variable_global_exists("item_drop_next_uid"))global.item_drop_next_uid=1;
 if(!variable_global_exists("item_drop_rules"))global.item_drop_rules={pickup_radius:44,launch_seconds:0.42,launch_height:10,initial_speed:75,acceleration:650,icon_size:14,retry_seconds:0.5};
}
function item_drops_reset(){
 item_drops_initialize();with(obj_item_drop)instance_destroy();global.item_drops=[];global.item_drop_next_uid=1;
}
function item_drop_hero_point(_hero){
 return {x:_hero.x,y:_hero.y+(sprite_get_bbox_bottom(_hero.sprite_index)-sprite_get_yoffset(_hero.sprite_index))*_hero.image_yscale};
}
// Drops are picked up as soon as the hero is near; inventory_drop_held disarms player-thrown stacks.
function item_drop_create(_item_id,_quantity,_px,_py,_room_name,_slot_data=undefined,_armed=true){
 item_drops_initialize();var definition=inventory_get_item(_item_id);
 if(is_undefined(definition)||!is_numeric(_quantity)||_quantity<1||!is_numeric(_px)||!is_numeric(_py)||!room_exists(asset_get_index(building_room_base(_room_name))))return false;
 var drop={uid:global.item_drop_next_uid,item_id:_item_id,quantity:floor(_quantity),room_name:_room_name,
  home_x:_px+random_range(-3,3),home_y:_py+random_range(-2,2),start_x:_px,start_y:_py,x:_px,y:_py,
  phase:"launch",armed:_armed,age:0,z:0,speed:0,retry:0,
  stack_data:is_struct(_slot_data)?inventory_copy_stack(_slot_data,floor(_quantity)):inventory_make_slot(_item_id,floor(_quantity))};
 global.item_drop_next_uid++;array_push(global.item_drops,drop);
 if(building_room_key()==_room_name)instance_create_depth(drop.x,drop.y,-round(drop.home_y),obj_item_drop,{drop_data:drop});
 return true;
}
function item_drops_sync(){
 item_drops_initialize();with(obj_item_drop)instance_destroy();
 if(!room_is_field())return;
 for(var i=0;i<array_length(global.item_drops);i++){
  var drop=global.item_drops[i];if(drop.room_name!=building_room_key())continue;
  drop.phase="ground";drop.x=drop.home_x;drop.y=drop.home_y;drop.z=0;drop.speed=0;drop.retry=0;
  instance_create_depth(drop.x,drop.y,-round(drop.home_y),obj_item_drop,{drop_data:drop});
 }
}
function item_drop_has_space(_item_id){
 var item=inventory_get_item(_item_id);
 for(var i=0;i<array_length(global.inventory_slots);i++){
  var slot=global.inventory_slots[i];
  if(!is_struct(slot)||(slot.id==_item_id&&inventory_item_stackable(item)&&slot.quantity<99))return true;
 }return false;
}
function item_drop_remove(_uid){
 for(var i=0;i<array_length(global.item_drops);i++)if(global.item_drops[i].uid==_uid){array_delete(global.item_drops,i,1);return;}
}
// Stackable items use normal merging; equipment retains its water and area settings.
function item_drop_store(_drop){
 var item=inventory_get_item(_drop.item_id);
 if(inventory_item_stackable(item))return inventory_stack_add(_drop.item_id,_drop.quantity);
 var remaining=_drop.quantity;
 while(remaining>0){var target=inventory_empty_slot();if(target==-1)break;
  global.inventory_slots[target]=inventory_copy_stack(_drop.stack_data,1);remaining--;
 }
 return remaining;
}
// Nearby settled stacks merge like inventory stacks; different quality IDs never merge.
function item_drop_merge(_drop){
 var item=inventory_get_item(_drop.item_id);if(!inventory_item_stackable(item))return false;
 for(var i=0;i<array_length(global.item_drops);i++){
  var target=global.item_drops[i];
  if(target.uid>=_drop.uid||target.phase!="ground"||target.item_id!=_drop.item_id||target.room_name!=_drop.room_name||target.quantity>=99)continue;
  if(point_distance(target.home_x,target.home_y,_drop.home_x,_drop.home_y)>12)continue;
  var moved=min(99-target.quantity,_drop.quantity);target.quantity+=moved;_drop.quantity-=moved;
  // A newly discarded item must still obey the leave-and-reenter pickup rule.
  target.armed=target.armed&&_drop.armed;
  if(_drop.quantity==0){item_drop_remove(_drop.uid);return true;}
 }
 return false;
}
// Returns true when the object is removed by pickup or merging.
function item_drop_advance(_drop,_hero,_seconds){
 var rules=global.item_drop_rules;var dt=clamp(_seconds,0,0.05);_drop.age+=dt;
 var player=item_drop_hero_point(_hero);var distance=point_distance(player.x,player.y,_drop.home_x,_drop.home_y);
 if(_drop.phase=="launch"){
  var fraction=clamp(_drop.age/rules.launch_seconds,0,1);
  _drop.x=lerp(_drop.start_x,_drop.home_x,1-sqr(1-fraction));_drop.y=lerp(_drop.start_y,_drop.home_y,fraction);
  _drop.z=sin(fraction*pi)*rules.launch_height;
  if(fraction>=1){_drop.phase="ground";_drop.z=0;}
  return false;
 }
 if(_drop.phase=="ground"){
  if(item_drop_merge(_drop))return true;
  if(distance>rules.pickup_radius)_drop.armed=true;
  _drop.retry=max(0,_drop.retry-dt);
  // Never arm because a timer expired: the player must really leave the pickup circle.
  if(_drop.armed&&distance<=rules.pickup_radius&&_drop.retry<=0&&item_drop_has_space(_drop.item_id)){
   _drop.phase="magnet";_drop.speed=rules.initial_speed;
  }return false;
 }
 if(_drop.phase=="magnet"){
  var target_y=player.y-9;var remaining=point_distance(_drop.x,_drop.y,player.x,target_y);
  _drop.speed+=rules.acceleration*dt;
  var move=min(remaining,_drop.speed*dt);
  if(remaining>0){_drop.x+=(player.x-_drop.x)/remaining*move;_drop.y+=(target_y-_drop.y)/remaining*move;}
  _drop.z=0;
  if(remaining<=max(2,move)){
   var quantity=_drop.quantity;var uncollected=item_drop_store(_drop);var added=quantity-uncollected;
   if(added>0){
    inventory_notify_gain(_drop.item_id,added);
    // Several drops can land in the same frame: play one pickup sound per 60 ms.
    if(!variable_global_exists("item_pickup_sfx_time")||current_time-global.item_pickup_sfx_time>=60){
     global.item_pickup_sfx_time=current_time;sfx_play(snd_pickup_item,0.06);
    }
   }
   _drop.quantity=uncollected;
   if(uncollected==0){item_drop_remove(_drop.uid);return true;}
   // A bag that fills during flight cannot destroy the uncollected portion.
   _drop.phase="ground";_drop.x=_drop.home_x;_drop.y=_drop.home_y;_drop.speed=0;_drop.retry=rules.retry_seconds;
  }
 }return false;
}
function item_drops_snapshot(){
 item_drops_initialize();var result=[];
 for(var i=0;i<array_length(global.item_drops);i++){
  var drop=global.item_drops[i];array_push(result,{item_id:drop.item_id,quantity:drop.quantity,room_name:drop.room_name,x:drop.home_x,y:drop.home_y,armed:drop.armed,stack_data:inventory_copy_stack(drop.stack_data,drop.quantity)});
 }return result;
}
function item_drops_restore(_saved){
 item_drops_reset();if(!is_array(_saved))return;
 for(var i=0;i<array_length(_saved);i++){
  var saved=_saved[i];if(!is_struct(saved))continue;
  var item_id=variable_struct_get(saved,"item_id");var qty=variable_struct_get(saved,"quantity");
  var room_name=variable_struct_get(saved,"room_name");var px=variable_struct_get(saved,"x");var py=variable_struct_get(saved,"y");
  if(!is_string(item_id)||!is_numeric(qty)||qty<1||qty>999999||!is_string(room_name)||!is_numeric(px)||!is_numeric(py)||abs(px)>1000000||abs(py)>1000000)continue;
  item_id=inventory_migrate_item_id(item_id);if(is_undefined(inventory_get_item(item_id))||!room_exists(asset_get_index(building_room_base(room_name))))continue;
  var armed=variable_struct_get(saved,"armed");
  var stack=inventory_make_slot(item_id,floor(qty));var saved_stack=variable_struct_get(saved,"stack_data");var definition=inventory_get_item(item_id);
  // 나무 물뿌리개(water_capacity)는 도구가 아니어도 물을 저장합니다.
  if(is_struct(saved_stack)&&definition.kind!="tool"&&inventory_holds_water(definition)){saved_stack.id=item_id;stack.water=inventory_water_amount(saved_stack);}
  if(is_struct(saved_stack)&&definition.kind=="tool"){
   if(definition.tool_kind=="can"){saved_stack.id=item_id;stack.water=inventory_water_amount(saved_stack);}
   var area=variable_struct_get(saved_stack,"area_level");if(is_numeric(area))stack.area_level=clamp(floor(area),0,definition.tier);
  }
  var drop={uid:global.item_drop_next_uid,item_id:item_id,quantity:floor(qty),room_name:room_name,home_x:px,home_y:py,
   start_x:px,start_y:py,x:px,y:py,phase:"ground",armed:is_bool(armed)?armed:false,age:0,z:0,speed:0,retry:0,stack_data:stack};
  global.item_drop_next_uid++;array_push(global.item_drops,drop);
 }
 item_drops_sync();
}
/// Tiny 3x5 pixel digits for ground stacks.
function item_drop_draw_small_number(_right, _bottom, _value, _colour, _outline){
 static glyphs=["111101101101111","010110010010111","111001111100111","111001111001111","101101111001001","111100111001111","111100111101111","111001001010010","111101111101111","111101111001111"];
 var text=string(_value);var count=string_length(text);var left=_right-count*4+1;var top=_bottom-4;
 // No outline or background: the bright digits read on their own.
 draw_set_color(_colour);
 for(var i=0;i<count;i++){
  var digit=ord(string_char_at(text,i+1))-ord("0");if(digit<0||digit>9)continue;
  var glyph=glyphs[digit];var gx=left+i*4;
  for(var cell=0;cell<15;cell++){
   if(string_char_at(glyph,cell+1)!="1")continue;
   draw_rectangle(gx+(cell mod 3),top+(cell div 3),gx+(cell mod 3),top+(cell div 3),false);
  }
 }
}
