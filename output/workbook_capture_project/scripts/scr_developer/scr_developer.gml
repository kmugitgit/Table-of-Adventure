/// F5 developer tools. Runtime switches are session-only; edited gameplay data uses normal saves.
function developer_initialize()
{
    if(variable_global_exists("developer"))return;
    global.developer={open:false,tab:0,surface:-1,edit:"",buffer:"",message:"",
        clock_rate:1,noclip:false,speed_override:-1,category:0,item_page:0,item_id:"",quantity:1,
        slot:0,recipe:0,fish:0,teleport_x:0,teleport_y:0};
}
function developer_hero(){return instance_find(obj_main_chr_girl,0);}
function developer_pointer()
{
    var scale=min(display_get_gui_width()/960,display_get_gui_height()/540);
    return {x:(device_mouse_x_to_gui(0)-(display_get_gui_width()-960*scale)/2)/scale,
        y:(device_mouse_y_to_gui(0)-(display_get_gui_height()-540*scale)/2)/scale};
}
function developer_hit(_p,_x,_y,_w,_h){return point_in_rectangle(_p.x,_p.y,_x,_y,_x+_w,_y+_h);}
function developer_items()
{
    inventory_initialize();var result=[];var keys=variable_struct_get_names(global.inventory_definitions);
    // 분류별 아이템 kind. "기타"는 다른 분류에 없는 kind도 모두 보여 줍니다 (새 아이템이 빠지지 않게).
    var groups=developer_item_groups();
    var kind=groups[global.developer.category][0];
    if(kind=="crop"){
        // Explicit display order: struct key enumeration is not ordered.
        var crop_order=["HeartBeet","Hellapeno","CloudPotato","IceCarrot","Magmato"];
        var quality_order=["normal","high"];
        for(var crop_index=0;crop_index<array_length(crop_order);crop_index++){
            for(var quality_index=0;quality_index<array_length(quality_order);quality_index++){
                var item_id="crop_"+crop_order[crop_index]+"_"+quality_order[quality_index];
                if(!is_undefined(inventory_get_item(item_id)))array_push(result,item_id);
            }
        }
        return result;
    }
    var wanted=groups[global.developer.category];var known=[];
    for(var g=0;g<array_length(groups);g++)for(var k=0;k<array_length(groups[g]);k++)array_push(known,groups[g][k]);
    for(var i=0;i<array_length(keys);i++){
        var item=inventory_get_item(keys[i]);
        if(array_contains(wanted,item.kind)||(kind=="item"&&!array_contains(known,item.kind)))array_push(result,item.id);
    }
    array_sort(result,true);return result;
}
/// 아이템 탭 분류 (첫 값이 대표 kind). 이름은 developer_draw의 kinds와 같은 순서입니다.
function developer_item_groups()
{
    return [["seed"],["gear"],["crop"],["prepared"],["food"],["fish"],["item"],["blueprint","structure"]];
}
function developer_give(_item_id,_amount)
{
    var item=inventory_get_item(_item_id);if(is_undefined(item)){global.developer.message="지급할 아이템을 선택하세요.";return 0;}
    var added=0;
    added=_amount-inventory_stack_add(_item_id,_amount);
    if(added>0){codex_discover(item.object_id,variable_struct_exists(item,"quality_id")?item.quality_id:"normal");inventory_notify_gain(_item_id,added);}
    global.developer.message=item.name+" "+string(added)+"개 지급"+(added<_amount?" (가방 공간 부족)":"");
    return added;
}
function developer_number(_key)
{
    var d=global.developer;var c=instance_find(obj_title_menu,0);var h=developer_hero();
    switch(_key){
        case "gold":return global.player_gold;
        case "day":return floor(c.game_minutes/1440)+1;
        case "hour":return floor(c.game_minutes/60) mod 24;
        case "minute":return floor(c.game_minutes) mod 60;
        case "rate":return d.clock_rate;
        case "speed":return h!=noone?h.move_speed*game_get_speed(gamespeed_fps):(d.speed_override<0?60:d.speed_override);
        case "x":return d.teleport_x;case "y":return d.teleport_y;
        case "quantity":return d.quantity;case "slot":return d.slot+1;
        case "price":return cooking_recipe(global.cooking_recipes[d.recipe].id).price;
        case "duration":return global.cooking_recipes[d.recipe].steps[0].seconds;
    }return 0;
}
function developer_set_number(_key,_value)
{
    var d=global.developer;var c=instance_find(obj_title_menu,0);var h=developer_hero();
    switch(_key){
        case "gold":global.player_gold=clamp(floor(_value),0,999999999);break;
        case "day":c.game_minutes=(clamp(floor(_value),1,999998)-1)*1440+c.game_minutes mod 1440;break;
        case "hour":c.game_minutes=floor(c.game_minutes/1440)*1440+clamp(floor(_value),0,23)*60+floor(c.game_minutes) mod 60;break;
        case "minute":c.game_minutes=floor(c.game_minutes/60)*60+clamp(floor(_value),0,59);break;
        case "rate":d.clock_rate=clamp(_value,0,100);break;
        case "speed":d.speed_override=clamp(_value,1,1000);if(h!=noone)h.move_speed=d.speed_override/game_get_speed(gamespeed_fps);break;
        case "x":d.teleport_x=clamp(_value,0,99999);break;case "y":d.teleport_y=clamp(_value,0,99999);break;
        case "quantity":d.quantity=clamp(floor(_value),1,99);break;
        case "slot":d.slot=clamp(floor(_value)-1,0,array_length(global.inventory_slots)-1);break;
        case "price":global.cooking_recipes[d.recipe].price=clamp(floor(_value),0,999999);cooking_register_items();break;
        case "duration":global.cooking_recipes[d.recipe].steps[0].seconds=clamp(_value,0.1,3600);break;
    }
}
function developer_rows()
{
    var d=global.developer;var h=developer_hero();var rows=[];
    switch(d.tab){
        case 0:
            rows=[ ["골드", "gold", "number"],["날짜 (1일부터)","day","number"],
                ["시 (0~23)","hour","number"],["분 (0~59)","minute","number"],
                ["시간 배속 (0=정지)","rate","number"],["이동 속도 (px/초)","speed","number"],
                ["충돌 무시: "+(d.noclip?"켜짐":"꺼짐"),"noclip","action"],
                ["18:00으로 설정","evening","action"],["개발자 배속·이속·충돌 초기화","defaults","action"],
                ["야생 (시작의 숲)으로","survival","action"],["야생 지도 전체 밝히기","reveal_map","action"] ];break;
        case 2:
            rows=[["게임 시간 +4시간","advance","action"],
                ["물뿌리개 물 최대 충전","refill","action"],["모든 씨앗 9개씩 지급","seeds","action"]];break;
        case 3:
            var recipe=global.cooking_recipes[d.recipe];
            rows=[["이전 요리","recipe_prev","action"],["다음 요리","recipe_next","action"],
                ["선택 요리의 재료 9개 지급","ingredient","action"],["선택 요리 완성품 지급","dish","action"],
                ["선택 요리 판매 가격","price","number"],["첫 조리 단계 시간 (초)","duration","number"],
                ["야생 식당: 설계도 + 나무·돌 150개 지급","wild_restaurant_kit","action"]];break;
        case 4:
            rows=[["이전 물고기","fish_prev","action"],["다음 물고기","fish_next","action"],
                ["선택 물고기 지급","fish_give","action"],
                ["나무 낚싯대 지급","rod","action"]];break;
    }return rows;
}
function developer_room(_destination)
{
    var h=developer_hero();if(h!=noone){with(h)inventory_close();}
    global.developer.open=false;global.developer.edit="";room_goto(_destination);
}
function developer_action(_key)
{
    var d=global.developer;var c=instance_find(obj_title_menu,0);var h=developer_hero();
    var recipe=global.cooking_recipes[d.recipe];
    d.message="적용했습니다.";
    switch(_key){
        case "noclip":d.noclip=!d.noclip;break;
        case "defaults":d.clock_rate=1;d.noclip=false;d.speed_override=-1;if(h!=noone){h.move_speed=60/game_get_speed(gamespeed_fps);}break;
        case "evening":developer_set_number("hour",18);developer_set_number("minute",0);break;
        case "survival":developer_room(rm_survival);break;
        case "reveal_map":d.message=wild_minimap_reveal_all_begin();break;
        case "advance":c.game_minutes+=240;break;
        case "refill":for(var i=0;i<array_length(global.inventory_slots);i++){var slot=global.inventory_slots[i];if(is_struct(slot)&&inventory_holds_water(inventory_get_item(slot.id)))slot.water=inventory_water_capacity(slot);}break;
        case "seeds":var crops=global.farming_rules.crops;for(var i=0;i<array_length(crops);i++)developer_give(crops[i].seed_id,9);break;
        case "recipe_prev":d.recipe=(d.recipe+array_length(global.cooking_recipes)-1) mod array_length(global.cooking_recipes);break;
        case "recipe_next":d.recipe=(d.recipe+1) mod array_length(global.cooking_recipes);break;
        case "ingredient":developer_give(cooking_recipe_ingredient_item_id(recipe),9);break;
        case "dish":developer_give(cooking_output_id(recipe,array_length(recipe.steps)-1),d.quantity);break;
        case "fish_prev":d.fish=(d.fish+array_length(global.fishing_entries)-1) mod array_length(global.fishing_entries);break;
        case "fish_next":d.fish=(d.fish+1) mod array_length(global.fishing_entries);break;
        case "fish_give":developer_give(object_get_name(global.fishing_entries[d.fish].id),d.quantity);break;
        case "rod":developer_give(WFISH_ROD,1);break;
        case "give":developer_give(d.item_id,d.quantity);break;
        case "wild_restaurant_kit":
            // 야생 식당 테스트용: 설계도 1장, 건설·업그레이드 재료 (건설 30/15 + 업그레이드 40/20, 60/40)
            developer_give(building_item_id("restaurant"),1);
            for(var k=0;k<2;k++){developer_give("obj_wood",75);developer_give("obj_stone",75);}
            d.message="식당 설계도 1장, 나무·돌 150개씩 지급 (가방 공간이 모자라면 덜 들어가요)";break;
        case "bag":var old=array_length(global.inventory_slots);if(old<INVENTORY_MAX_SLOTS){array_resize(global.inventory_slots,INVENTORY_MAX_SLOTS);for(var i=old;i<INVENTORY_MAX_SLOTS;i++)global.inventory_slots[i]=undefined;}break;
        case "delete_slot":global.inventory_slots[d.slot]=undefined;break;
        case "select_slot":if(h!=noone)h.inventory_selected_slot=d.slot;break;
        case "book":var keys=variable_struct_get_names(global.inventory_definitions);for(var i=0;i<array_length(keys);i++)codex_discover(inventory_get_item(keys[i]).object_id);break;
    }
}
function developer_commit()
{
    var d=global.developer;if(d.edit=="")return;
    var valid=string_length(d.buffer)>0&&string_count(".",d.buffer)<=1;
    for(var i=1;i<=string_length(d.buffer);i++)if(string_pos(string_char_at(d.buffer,i),"0123456789.")==0)valid=false;
    if(valid&&d.buffer!="."){developer_set_number(d.edit,real(d.buffer));d.message="적용했습니다.";}else d.message="올바른 숫자를 입력하세요.";
    d.edit="";
}
function developer_step(_controller)
{
    developer_initialize();var d=global.developer;
    // "야생 지도 전체 밝히기" fills the explored cells a slice per frame (runs while the panel is open too).
    var reveal_done=wild_minimap_reveal_all_step();if(reveal_done!="")d.message=reveal_done;
    if(keyboard_check_pressed(vk_f5)){
        if(d.open){developer_commit();d.open=false;}else{
            d.open=true;d.message="숫자 클릭 → 입력 → Enter 적용 / Esc 취소 / F5 닫기";
            var h=developer_hero();if(h!=noone){with(h)inventory_close();d.teleport_x=round(h.x);d.teleport_y=round(h.y);}
        }
        _controller.gameplay_input_blocked=true;return true;
    }
    if(!d.open)return false;
    _controller.gameplay_input_blocked=true;
    if(keyboard_check_pressed(vk_escape)){
        if(d.edit!="")d.edit="";else d.open=false;return true;
    }
    if(d.edit!=""){
        d.buffer=keyboard_string;
        if(keyboard_check_pressed(vk_enter))developer_commit();return true;
    }
    var point=developer_pointer();var click=mouse_check_button_pressed(mb_left);
    if(!click)return true;
    if(developer_hit(point,882,18,54,28)){d.open=false;return true;}
    for(var i=0;i<5;i++)if(developer_hit(point,24+i*184,60,176,32)){d.tab=i;return true;}
    if(d.tab==1){
        for(var i=0;i<8;i++)if(developer_hit(point,28+i*114,108,108,28)){d.category=i;d.item_page=0;d.item_id="";return true;}
        var items=developer_items();var pages=max(1,ceil(array_length(items)/9));d.item_page=clamp(d.item_page,0,pages-1);
        for(var i=0;i<9;i++)if(d.item_page*9+i<array_length(items)&&developer_hit(point,28,146+i*34,480,30)){d.item_id=items[d.item_page*9+i];return true;}
        if(developer_hit(point,28,458,90,28)){d.item_page=max(0,d.item_page-1);return true;}
        if(developer_hit(point,418,458,90,28)){d.item_page=min(pages-1,d.item_page+1);return true;}
        var controls=[["quantity",true],["give",false],["slot",true],["select_slot",false],["delete_slot",false],["bag",false],["refill",false],["book",false]];
        for(var i=0;i<array_length(controls);i++)if(developer_hit(point,530,146+i*34,400,30)){
            if(controls[i][1]){d.edit=controls[i][0];d.buffer=string(developer_number(d.edit));keyboard_string=d.buffer;}
            else developer_action(controls[i][0]);return true;
        }
    }else{
        var rows=developer_rows();var start_y=d.tab>=3?157:112;
        for(var i=0;i<array_length(rows);i++)if(developer_hit(point,28+(i mod 2)*458,start_y+(i div 2)*44,440,36)){
            var row=rows[i];if(row[2]=="number"){d.edit=row[1];d.buffer=string(developer_number(d.edit));keyboard_string=d.buffer;}
            else developer_action(row[1]);return true;
        }
    }return true;
}
function developer_button(_x,_y,_w,_h,_text,_selected)
{
    var point=developer_pointer();var hover=developer_hit(point,_x,_y,_w,_h);
    draw_set_color(_selected?make_color_rgb(212,168,85):make_color_rgb(108,83,56));draw_rectangle(_x,_y,_x+_w,_y+_h,false);
    draw_set_color(hover?make_color_rgb(60,85,53):make_color_rgb(40,33,28));draw_rectangle(_x+2,_y+2,_x+_w-2,_y+_h-2,false);
    draw_set_color(make_color_rgb(245,221,179));draw_set_halign(fa_left);draw_set_valign(fa_middle);draw_text(_x+10,_y+_h/2+3,_text);
}
function developer_draw()
{
    var d=global.developer;var c=instance_find(obj_title_menu,0);
    var colour=draw_get_color();var alpha=draw_get_alpha();var font=draw_get_font();var halign=draw_get_halign();var valign=draw_get_valign();var filter=gpu_get_texfilter();
    if(!surface_exists(d.surface))d.surface=surface_create(960,540);
    if(surface_set_target(d.surface)){
        gpu_set_texfilter(false);draw_set_alpha(1);draw_clear_alpha(make_color_rgb(24,24,22),1);draw_set_font(c.panel_font);
        draw_set_color(make_color_rgb(255,220,145));draw_set_halign(fa_left);draw_set_valign(fa_middle);
        draw_text(28,32,"개발자 모드 · F5 / ESC 닫기 · 게임 일시정지");
        developer_button(882,18,54,28,"닫기",false);
        var tabs=["세계 · 이동","아이템","농사","식당 · 조리","낚시"];
        for(var i=0;i<5;i++)developer_button(24+i*184,60,176,32,tabs[i],d.tab==i);
        if(d.tab==1){
            var kinds=["씨앗","도구","수확 작물","손질 재료","완성 요리","물고기","재료·기타","건축·설치"];
            for(var i=0;i<8;i++)developer_button(28+i*114,108,108,28,kinds[i],d.category==i);
            var items=developer_items();var pages=max(1,ceil(array_length(items)/9));d.item_page=clamp(d.item_page,0,pages-1);
            for(var i=0;i<9;i++)if(d.item_page*9+i<array_length(items)){
                var item=inventory_get_item(items[d.item_page*9+i]);developer_button(28,146+i*34,480,30,"     "+item.name,d.item_id==item.id);
                codex_draw_item(item,[34,147+i*34,62,175+i*34],true);
            }
            developer_button(28,458,90,28,"이전",false);developer_button(418,458,90,28,"다음",false);
            draw_set_halign(fa_center);draw_set_color(c_white);draw_text(268,475,string(d.item_page+1)+" / "+string(pages));
            var labels=["지급 수량: "+string(d.quantity),"선택 아이템 지급","슬롯 번호: "+string(d.slot+1),"해당 슬롯을 손에 선택","해당 슬롯 아이템 삭제","가방 45칸 해금","물뿌리개 충전","도감 전체 발견 처리"];
            for(var i=0;i<array_length(labels);i++)developer_button(530,146+i*34,400,30,labels[i],false);
        }else{
            if(d.tab==3){draw_set_color(c_white);draw_set_halign(fa_left);draw_text(30,120,"선택 요리: "+global.cooking_recipes[d.recipe].name);}
            if(d.tab==4){var entry=global.fishing_entries[d.fish];var h=developer_hero();draw_set_color(c_white);draw_set_halign(fa_left);draw_text(30,120,"선택: "+entry.name+" / "+string(entry.tier)+"티어");}
            var rows=developer_rows();var start_y=d.tab>=3?157:112;
            for(var i=0;i<array_length(rows);i++){var row=rows[i];developer_button(28+(i mod 2)*458,start_y+(i div 2)*44,440,36,row[0]+(row[2]=="number"?": "+string(developer_number(row[1])):""),false);}
        }
        draw_set_color(make_color_rgb(202,180,143));draw_set_halign(fa_left);draw_set_valign(fa_middle);draw_text_ext(28,514,d.message,14,902);
        if(d.edit!=""){
            draw_set_alpha(0.85);draw_set_color(c_black);draw_rectangle(0,0,960,540,false);draw_set_alpha(1);
            developer_button(230,205,500,110,"숫자 입력: "+d.buffer+"_",true);draw_text(245,292,"Enter 적용 / Esc 취소 (Backspace로 지우기)");
        }
        surface_reset_target();
    }
    var scale=min(display_get_gui_width()/960,display_get_gui_height()/540);
    draw_set_alpha(1);draw_set_color(c_white);gpu_set_texfilter(abs(scale-round(scale))>0.02||scale<1);draw_surface_stretched(d.surface,(display_get_gui_width()-960*scale)/2,(display_get_gui_height()-540*scale)/2,960*scale,540*scale);
    draw_set_color(colour);draw_set_alpha(alpha);draw_set_font(font);draw_set_halign(halign);draw_set_valign(valign);gpu_set_texfilter(filter);
}

// Isolated workbook capture tooling. Never shipped or included in documented source.
function workbook_photo_next(_m)
{
 if(!variable_global_exists("wb_photo_stage"))global.wb_photo_stage=-1;
 global.wb_photo_stage++;
 var st=global.wb_photo_stage;var h=instance_find(obj_main_chr_girl,0);if(h==noone)return;
 if(player_is_dead())player_respawn(h);
 if(st<5&&room!=rm_restaurant_inside){var b=instance_find(obj_restaurant,0);if(b!=noone){global.wb_photo_stage--;restaurant_enter(h,b);}return;}
 cutting_board_close(h);cooking_table_close(h);furnace_close(h);chest_close(h);workbench_close(h);with(h)inventory_close();
 restaurant_service().menu_open=false;_m.menu_page=TitleMenuPage.Playing;_m.item_book_open=false;global.minimap.expanded=false;global.developer.open=false;
 var inst=noone;var label="scene";
 switch(st){
  case 0:
   inst=instance_find(obj_wood_board,0);label="board_empty";
   if(inst!=noone){h.x=inst.x;h.y=inst.y+22;var s=cutting_board_state(h);s.open=true;s.inst=inst;h.inventory_open=true;}break;
  case 1:
   inst=instance_find(obj_cooking_table,0);label="cooking_table";
   if(inst!=noone){h.x=inst.x;h.y=inst.y+22;var s=cooking_table_state(h);s.open=true;s.inst=inst;h.inventory_open=true;}break;
  case 2:
   inst=instance_find(obj_brazier,0);label="furnace_empty";
   if(inst!=noone){h.x=inst.x;h.y=inst.y+22;var s=furnace_state(h);s.open=true;s.inst=inst;h.inventory_open=true;furnace_data(inst.placed_record);}break;
  case 3:h.x=800;h.y=475;label="inside_overview";break;
  case 4:h.x=800;h.y=475;restaurant_service().menu_open=true;h.inventory_open=true;label="menu_registered";break;
  case 5:restaurant_service().open=false;restaurant_exit(h);label="outside_restaurant";break;
  case 6:h.x=226*16+8;h.y=229*16+8;h.inventory_selected_slot=0;label="mature_farm";break;
  case 7:
   inst=instance_find(obj_wood_chest,0);label="chest_contents";
   if(inst!=noone){h.x=inst.x;h.y=inst.y+22;var s=chest_state(h);s.open=true;s.inst=inst;h.inventory_open=true;chest_items(inst.placed_record);}break;
  case 8:
   inst=instance_find(obj_wood_crafting_table,0);label="workbench";
   if(inst!=noone){h.x=inst.x;h.y=inst.y+22;var s=crafting_state(h);s.station_open=true;s.station_inst=inst;h.inventory_open=true;}break;
  case 9:
   label="pond_fishing";h.inventory_selected_slot=4;
   var wx=global.wild_world;var best=100000;var bx=0;var by=0;var wc=0;var wr=0;
   for(var rr=200;rr<260;rr++)for(var cc=200;cc<260;cc++){
    if(!wild_farm_is_water(cc,rr))continue;
    if(wild_farm_is_water(cc,rr+1))continue;
    var dd=point_distance(cc,rr,232,232);if(dd<best){best=dd;bx=cc*16+8;by=(rr+1)*16-6;wc=cc;wr=rr;}
   }
   h.x=bx;h.y=by;global.wb_water_col=wc;global.wb_water_row=wr;break;
  case 10:instance_activate_all();inst=instance_find(obj_copper_ore,0);label="copper_ore";break;
  case 11:instance_activate_all();inst=instance_find(obj_iron_ore,0);label="iron_ore";break;
  case 12:instance_activate_all();inst=instance_find(obj_tree,0);label="forest_tree";break;
  case 13:instance_activate_all();inst=instance_find(obj_berry_bush,0);label="berry_bush";break;
  case 14:h.x=3712;h.y=3725;_m.game_minutes=floor(_m.game_minutes/1440)*1440+21*60+30;label="night_torches";break;
  case 15:h.x=226*16+8;h.y=229*16+8;_m.game_minutes=floor(_m.game_minutes/1440)*1440+7*60;h.inventory_selected_slot=1;label="farm_watering";break;
  case 16:global.minimap.expanded=true;label="explored_map";break;
  default:global.wb_photo_stage=-1;label="complete";break;
 }
 if(st>=10&&st<=13&&inst!=noone){h.x=inst.x;h.y=inst.y+34;h.inventory_selected_slot=st<=11?0:2;}
 h.depth=-round(wild_hero_feet(h));h.facing=HeroFacing.Up;
 global.wb_photo_label=label;global.wb_photo_delay=45;
}
