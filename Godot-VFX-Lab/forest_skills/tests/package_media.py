"""Encode unmodified Godot frames. Run after tests/render.gd in movie mode."""
import json, re, subprocess, sys, shutil, tempfile
from pathlib import Path
from fractions import Fraction
from math import ceil
root = Path(__file__).resolve().parents[2]
out = root/'previews'/'forest'
clips = out/'clips'
clips.mkdir(parents=True,exist_ok=True)
frames=Path(sys.argv[1]).resolve()
raw=(root/'forest_skills/book.gd').read_text()
labels=re.findall(r'^\["([^"]+)",.*?,"([^"]+)"\]',raw,re.M)
names=json.loads(re.search('const NAMES=(.*)',raw).group(1))
first=json.loads(re.search('const FIRST=(.*)',raw).group(1))
assert len(labels)==38 and first[-1]==39
def ff(*cmd):
    subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-xerror','-y',*cmd],check=True)
def check(file,n):
    data=json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_streams','-of','json',file]))
    s=data['streams'][0]
    assert (s['codec_name'],s['width'],s['height'],int(s['nb_frames']))==('h264',1280,720,n),s
    assert abs(float(Fraction(s['avg_frame_rate']))-30)<.05
    ff('-i',file,'-f','null','-')
    return float(s['duration'])
def prepare():
    records=[]
    for i,(name,hint) in enumerate(labels,1):
        seq='%02d'%i
        m=next(j for j in range(1,16) if first[j]<=i<first[j+1])
        images=sorted(frames.glob(seq+'_????.png'))
        assert len(images)>25
        assert all(f.name==f'{seq}_{j:04d}.png' for j,f in enumerate(images))
        file=clips/(seq+'.mp4')
        if not file.exists() or file.stat().st_mtime<images[-1].stat().st_mtime:
            ff('-framerate','30','-i',frames/(seq+'_%04d.png'),'-an','-c:v','libx264','-crf','16','-pix_fmt','yuv420p','-preset','fast','-movflags','+faststart',file)
        length=check(file,len(images))
        records.append({'n':seq,'title':name,'hint':hint,'kind':m,'name':names[m],'frames':len(images),'duration':length})
        print(seq,name,len(images),length,flush=True)
    return records
def publish(records):
    with tempfile.TemporaryDirectory() as tmp:
        meta=Path(tmp)/'chapters.txt'
        concat=Path(tmp)/'all.txt'
        sections=[';FFMETADATA1','title=幽暗森林 · 38 招技能实录']
        files=[]
        total=0
        for item in records:
            files.append("file '"+str(clips/(item['n']+'.mp4'))+"'")
            title=f"{item['n']}  {item['name']} · {item['title']}"
            sections.extend(['[CHAPTER]','TIMEBASE=1/30',f'START={total}',f"END={total+item['frames']}",'title='+title])
            total+=item['frames']
        meta.write_text('\n'.join(sections)+'\n')
        concat.write_text('\n'.join(files)+'\n')
        movie=out/'ForestSkills.mp4'
        ff('-f','concat','-safe','0','-i',concat,'-i',meta,'-map','0:v','-map_chapters','1','-map_metadata','1','-c:v','copy','-movflags','+faststart',movie)
        seconds=check(movie,total)
        chapters=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_chapters','-of','json',movie]))['chapters']
        assert len(chapters)==38
        print('REEL',total,'frames',seconds,'seconds',len(chapters),'chapters')
    html=Path(__file__).with_name('gallery.html.in').read_text().replace('/*SKILLS*/',json.dumps(records,ensure_ascii=False))
    (out/'index.html').write_text(html)
    (out/'catalog.json').write_text(json.dumps(records,indent=2,ensure_ascii=False))
if __name__=='__main__': publish(prepare())
