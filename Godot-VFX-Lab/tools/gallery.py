"""Check that every clip decodes, then assemble the offline viewing page."""
import subprocess, json, sys
from pathlib import Path
from compose import DATA, ABC, LAB, PEAK
dest=LAB/'previews'
log=LAB/'docs/evidence/videos.tsv'
cn=['','战斧挥砍','战士重击','攻击命中','暴击命中','狂暴气焰','腐化消散','毒菇孢子','荆棘破土','幽林微光','稀有掉落']
clips=sorted(dest.glob('*.mp4'))
assert len(clips)==14
with log.open('w') as out:
 print('file','resolution','codec','fps','frames','seconds','decode',sep='\t',file=out)
 for p in clips:
  s=json.loads(subprocess.check_output(['ffprobe','-loglevel','error','-select_streams','v:0','-show_entries','stream=width,height,codec_name,pix_fmt,nb_frames,avg_frame_rate,duration','-of','json',p]))['streams'][0]
  assert [s['width'],s['height'],s['codec_name'],s['avg_frame_rate']]==[1920,1080,'h264','30/1'],s
  subprocess.run(['ffmpeg','-xerror','-v','error','-i',p,'-f','null','-'],check=True)
  print(p.name,'1920x1080',s['codec_name'],s['avg_frame_rate'],s['nb_frames'],s['duration'],'OK',sep='\t',file=out)
cards=[]
def button(filename,title,option=''):
 return f'<button data-clip="{filename}.mp4" data-poster="{filename}.png">{title}{option}</button>'
for i,(en,kind) in DATA.items():
 num=f'{i:02}'
 stem=num+'_'+en.replace(' ','_')
 for suf in ('.mp4','.png','_strip.png'):
  assert (dest/(stem+suf)).exists()
 more=''
 if i in ABC:
  assert (dest/(num+'_ABC.mp4')).exists() and (dest/(num+'_ABC.png')).exists()
  more=button(num+'_ABC','对比 A / B / C')+f'<a href="{num}_ABC.png">对比图</a>'
 cards.append(f'''<article><img src="{stem}.png" alt="{cn[i]}" loading="lazy">
 <h2><b>{num}</b> {cn[i]} <small>{en}</small></h2>
 <nav>{button(stem,'播放')}<a href="{stem}.png">高清图</a><a href="{stem}_strip.png">关键帧</a>{more}</nav></article>''')
(dest/'index.html').write_text('''<!doctype html><html lang="zh"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1"><title>幽林试炼 · DuskKeep</title>
<style>
*{box-sizing:border-box}body{background:#0a1918;color:#f8f4da;font:16px system-ui;margin:0 auto;padding:32px 4vw;max-width:1500px}header,nav{display:flex;align-items:center;gap:12px;flex-wrap:wrap}header{justify-content:space-between;margin-bottom:24px}
h1{font:clamp(22px,3.1vw,44px) Georgia,serif;margin:.4em 0}small{color:#9cbeb5;font-size:14px;font-weight:400}b{font:17px Georgia;color:#f5c279;letter-spacing:3px}img,video{display:block;width:100%;height:auto}video{max-height:65vh;background:#050908}section{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,410px),1fr));gap:22px;margin:24px 0}article{border:1px solid #365750;border-radius:10px;overflow:hidden;padding:0 0 15px;background:#102621}article img{cursor:pointer}article h2{padding:0 16px;font-size:18px}article nav{padding:0 16px;gap:6px}a,button{color:#9ee2cc;font:14px system-ui;background:#1d3932;border:1px solid #37524b;border-radius:6px;padding:7px 10px;text-decoration:none;cursor:pointer}a:hover,button:hover{border-color:#daba74;color:#fff8cf}button{color:#f3cc8b}
</style><header><div><b>DUSKKEEP  /  VFX LAB</b><h1>The Dark Forest</h1><small>幽暗森林 · 独立预览　/　Godot 4.8　/　1080p · 30 FPS</small></div>
<nav><button data-clip="VFX_Reel.mp4" data-poster="VFX_Overview.png">全部播放</button><a href="VFX_Overview.png">特效总览</a><a href="Lab.png">交互界面</a><a href="../build/VFX-Lab-arm64-debug.apk">Android 测试包</a></nav></header>
<video controls preload="metadata" playsinline src="VFX_Reel.mp4" poster="09_Dark_Forest_Atmosphere.png"></video><section>'''+''.join(cards)+'''</section><footer><small>本地实录　·　选中单项可循环查看　·　A 简约　/　B 平衡　/　C 华丽</small></footer>
<script>
const screenPlayer=document.querySelector("video");
document.querySelectorAll("button").forEach(b=>b.onclick=()=>{
 screenPlayer.src=b.dataset.clip;screenPlayer.poster=b.dataset.poster;screenPlayer.loop=!b.dataset.clip.startsWith("VFX");
 screenPlayer.scrollIntoView({block:"center"});screenPlayer.play().catch(()=>{});
});
document.querySelectorAll("article img").forEach(im=>im.onclick=()=>im.parentElement.querySelector("button").click());
</script></html>''')
print(len(clips),'HD clips decoded, offline gallery ready.')
