from pathlib import Path
import shutil,json
root=Path('.').resolve();dst=root/'output/workbook_capture_project';dst.mkdir(exist_ok=True)
for folder in ['objects','scripts','rooms','options','datafiles','sprites','sounds','tilesets','shaders']:
 shutil.copytree(root/folder,dst/folder,dirs_exist_ok=True)
for p in root.glob('*.yyp'):shutil.copy2(p,dst/p.name)
for p in root.glob('*.resource_order'):shutil.copy2(p,dst/p.name)
p=dst/'objects/obj_main_chr_girl/Step_0.gml';s=p.read_text(encoding='utf-8-sig')
needle='// Normalize diagonal input so it doesn\'t move faster than a single direction.'
pulse='''// WORKBOOK CAPTURE ONLY: extend short automation key taps to ordinary held movement.
if (!variable_instance_exists(id, "wb_move_time")) { wb_move_time=0; wb_move_dx=0; wb_move_dy=0; }
if (keyboard_check_pressed(vk_up) || keyboard_check_pressed(ord("W"))) { wb_move_dx=0; wb_move_dy=-1; wb_move_time=0.45; }
if (keyboard_check_pressed(vk_down) || keyboard_check_pressed(ord("S"))) { wb_move_dx=0; wb_move_dy=1; wb_move_time=0.45; }
if (keyboard_check_pressed(vk_left) || keyboard_check_pressed(ord("A"))) { wb_move_dx=-1; wb_move_dy=0; wb_move_time=0.45; }
if (keyboard_check_pressed(vk_right) || keyboard_check_pressed(ord("D"))) { wb_move_dx=1; wb_move_dy=0; wb_move_time=0.45; }
if (wb_move_time>0) { move_x=wb_move_dx; move_y=wb_move_dy; wb_move_time-=delta_time/1000000; }
'''
assert needle in s;s=s.replace(needle,pulse+'\n'+needle);p.write_text(s,encoding='utf-8')
p=dst/'objects/obj_title_menu/Create_0.gml';s=p.read_text(encoding='utf-8-sig');s+='\n// WORKBOOK CAPTURE ONLY: protect original saves; normal gameplay rules unchanged.\nwrite_progress=function(){return false;};\nwindow_set_caption("Table of Adventure - Workbook Capture");\n';p.write_text(s,encoding='utf-8')
opts=json.loads(Path('C:/Users/user/AppData/Local/GameMakerStudio2-LTS2026/GMS2TEMP/build.bff').read_text())
run=root/'output/workbook_capture_build';run.mkdir(exist_ok=True)
opts.update(projectDir=str(dst),projectPath=str(dst/'Table of adventure.yyp'),outputFolder=str(run),tempFolder=str(run/'temp'),tempFolderUnmapped=str(run/'temp'),compile_output_file_name=str(run/'Workbook Capture.win'))
(run/'temp').mkdir(exist_ok=True)
(root/'output/workbook_capture_build/build.bff').write_text(json.dumps(opts,indent=2),encoding='utf-8')
print('Isolated capture copy ready; original sources unchanged.')
