"""Build a portable source-only project, without the unrelated lab examples."""
import sys, zipfile
from pathlib import Path
root=Path(__file__).resolve().parents[2]
out=Path(sys.argv[1]).resolve()
files=['scenes/ForestSkills.tscn','幽暗森林技能预览.command','docs/FOREST_SKILLS.md','docs/THIRD_PARTY_NOTICES.md','docs/STAGE.md','scripts/stage.gd','scripts/stage.gd.uid','shaders/stage_*','shaders/actor_contact.*','assets/stage/**/*','assets/actors/Warrior_Axe_Idle*','assets/actors/*License*','forest_skills/**/*']
project=(root/'project.godot').read_text()
project=project[:project.index('[autoload]')]+project[project.index('[display]'):]
project=project[:project.index('[editor_plugins]')]+project[project.index('[rendering]'):]
project=project.replace('DuskKeep · VFX Lab','幽暗森林 · 技能预览').replace('scenes/VFXPreview.tscn','scenes/ForestSkills.tscn')
with zipfile.ZipFile(out,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=6) as z:
    z.writestr('ForestSkills/project.godot',project)
    z.writestr('ForestSkills/README.md','# 幽暗森林 · 技能预览\n\n用 Godot 4.8 导入本目录，完成导入后按 F5。Mac 可双击「幽暗森林技能预览.command」。\n\n[操作与接口说明](docs/FOREST_SKILLS.md)\n\n这是精简的独立源码包。录像、图册、历史实验和 Maneki 插件仅保留在原工坊。\n')
    for pattern in files:
        for f in sorted(root.glob(pattern)):
            if f.is_file() and '__pycache__' not in f.parts and f.name!='.DS_Store':
                z.write(f,'ForestSkills/'+str(f.relative_to(root)))
    assert len([n for n in z.namelist() if n.startswith('ForestSkills/forest_skills/actors/') and n.endswith('.glb')])==15
    print(len(z.namelist()),'entries')
