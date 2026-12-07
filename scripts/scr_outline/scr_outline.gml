// 선택한 것의 흰 테두리 (나무·돌·설치물·건물·슬라임).
// 각자 자기 Draw에서 테두리를 그리면 앞에 있는 다른 오브젝트가 테두리를 가립니다.
// 그래서 Draw에서는 outline_request_*로 신청만 하고, 맨 앞 깊이의 obj_outline_overlay가 한꺼번에 그립니다.
// 테두리는 몸 바깥 1픽셀 고리만 그려서 몸 위로는 아무것도 덧칠하지 않습니다.

function outline_requests()
{
    if (!variable_global_exists("outline_list") || !is_array(global.outline_list)) global.outline_list = [];
    return global.outline_list;
}

/// 스프라이트의 테두리를 신청합니다 (그릴 때와 같은 위치·배율).
/// _depth: 신청한 것의 깊이. 주면 그보다 앞(깊이가 작은) 주인공·식당 손님이 테두리를 가립니다.
function outline_request_sprite(_sprite, _image, _x, _y, _xscale, _yscale, _depth = undefined)
{
    array_push(outline_requests(), { kind: 0, sprite: _sprite, image: _image, x: _x, y: _y, xs: _xscale, ys: _yscale, depth: _depth });
}

/// 선반 오토타일 한 칸(16x16)의 테두리를 신청합니다. _x, _y는 칸의 왼쪽 위.
function outline_request_cell(_cell, _x, _y, _depth = undefined)
{
    array_push(outline_requests(), { kind: 1, cell: _cell, x: _x, y: _y, depth: _depth });
}

/// 테두리 위로 보여야 하는 것: 신청한 것보다 앞에 선 주인공과 식당 손님. 그 모양만큼 테두리를 지웁니다.
/// 지금 그리는 대상은 테두리 표면이고, (_left, _top)이 표면의 왼쪽 위에 해당하는 방 좌표입니다.
function outline_cut_occluders(_req, _left, _top)
{
    if (!variable_struct_exists(_req, "depth") || !is_numeric(_req.depth)) return;
    with (obj_main_chr_girl)
    {
        if (depth >= _req.depth) continue;
        draw_sprite_ext(sprite_index, image_index, x - _left, y - _top, image_xscale, image_yscale, 0, c_white, 1);
    }
    if (!object_exists(obj_restaurant_customer)) return;
    with (obj_restaurant_customer)
    {
        if (kind != "customer" || depth >= _req.depth) continue;
        draw_sprite_ext(sprite_index, image_index, x - _left, y - _top, image_xscale, image_yscale, 0, c_white, 1);
    }
}

function outline_draw_silhouette(_req, _dx, _dy)
{
    if (_req.kind == 0)
    {
        draw_sprite_ext(_req.sprite, _req.image, _dx + sprite_get_xoffset(_req.sprite) * _req.xs,
            _dy + sprite_get_yoffset(_req.sprite) * _req.ys, _req.xs, _req.ys, 0, c_white, 1);
    }
    else
    {
        var sheet = wild_sheet_tile(_req.cell);
        draw_sprite_part_ext(spr_wooden_shelf_tile, 0, (sheet mod 9) * BUILD_TILE, (sheet div 9) * BUILD_TILE,
            BUILD_TILE, BUILD_TILE, _dx, _dy, 1, 1, c_white, 1);
    }
}

/// obj_outline_overlay Draw: 신청된 테두리를 모두 그리고 목록을 비웁니다.
function outline_flush()
{
    var list = outline_requests();
    var count = array_length(list);
    if (count == 0) return;
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    for (var i = 0; i < count; i++)
    {
        var req = list[i];
        var left, top, w, h;
        if (req.kind == 0)
        {
            if (!sprite_exists(req.sprite)) continue;
            w = ceil(sprite_get_width(req.sprite) * abs(req.xs));
            h = ceil(sprite_get_height(req.sprite) * abs(req.ys));
            left = req.x - sprite_get_xoffset(req.sprite) * req.xs;
            top = req.y - sprite_get_yoffset(req.sprite) * req.ys;
        }
        else
        {
            w = BUILD_TILE;
            h = BUILD_TILE;
            left = req.x;
            top = req.y;
        }
        var sw = w + 2;
        var sh = h + 2;
        if (!variable_global_exists("outline_surface") || !surface_exists(global.outline_surface)
            || surface_get_width(global.outline_surface) < sw || surface_get_height(global.outline_surface) < sh)
        {
            if (variable_global_exists("outline_surface") && surface_exists(global.outline_surface)) surface_free(global.outline_surface);
            global.outline_surface = surface_create(max(sw, 96), max(sh, 96));
        }
        surface_set_target(global.outline_surface);
        draw_clear_alpha(c_black, 0);
        gpu_set_fog(true, c_white, 0, 1);
        outline_draw_silhouette(req, 0, 1);
        outline_draw_silhouette(req, 2, 1);
        outline_draw_silhouette(req, 1, 0);
        outline_draw_silhouette(req, 1, 2);
        gpu_set_fog(false, c_white, 0, 1);
        // 몸이 있는 자리는 지워서 바깥 고리만 남깁니다.
        gpu_set_blendmode_ext(bm_zero, bm_inv_src_alpha);
        outline_draw_silhouette(req, 1, 1);
        // 앞에 선 주인공·손님 자리도 지워서 테두리가 그 위로 나오지 않게 합니다.
        outline_cut_occluders(req, left - 1, top - 1);
        gpu_set_blendmode(bm_normal);
        surface_reset_target();
        draw_surface_part(global.outline_surface, 0, 0, sw, sh, left - 1, top - 1);
    }
    array_resize(list, 0);
    gpu_set_texfilter(previous_filter);
}
