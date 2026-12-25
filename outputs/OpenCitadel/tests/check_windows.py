from pathlib import Path
import struct,hashlib
import sys
b=Path(sys.argv[1]).read_bytes()
pe=struct.unpack_from('<I',b,60)[0]
assert b[pe:pe+4]==b'PE\x00\x00'
assert struct.unpack_from('<H',b,pe+4)[0]==0x8664
d=pe+24+struct.unpack_from('<H',b,pe+20)[0]
for i in range(struct.unpack_from('<H',b,pe+6)[0]):
 off=d+40*i
 name,virt,addr,size,start=struct.unpack_from('<8s4I',b,off)
 if b'pck' in name: break
assert b'pck' in name
p=b[start:start+size]
assert p[:4]==p[-4:]==b'GDPC'
assert struct.unpack_from('<Q',p,len(p)-12)[0]==len(p)-12
version,major,minor,patch,flags,data,d=struct.unpack_from('<5I2Q',p,4)
assert (major,minor,patch)==(4,8,0)
print('binary bytes=',len(b),'binary sha256=',hashlib.sha256(b).hexdigest(),'pack_size=',len(p),'index=',d,'start=',data)
count=struct.unpack_from('<I',p,d)[0]
d+=4
assets={}
for i in range(count):
 n=struct.unpack_from('<I',p,d)[0]; d+=4
 name=p[d:d+n].rstrip(b'\0').decode('utf8')
 d+=n
 address,sz,digest,flags=struct.unpack_from('<QQ16sI',p,d)
 d+=36
 payload=p[data+address:data+address+sz]
 assert name not in assets and len(payload)==sz
 assert hashlib.md5(payload).digest()==digest, (name,digest.hex(),hashlib.md5(payload).hexdigest(),address)
 assets[name]=payload
print('Embedded Godot',major,minor,patch,'index entries',count,'all file content hashes verified.')
print('\n'.join(assets))
import re
assert any(n.endswith('-main.scn') for n in assets)
for k in ['scripts/main.gdc','project.binary','scenes/main.tscn.remap','scripts/world/world.gdc','scripts/combat/combat.gdc','scripts/run/run.gdc']:
 assert k in assets and len(assets[k])>0
for name in assets:
 assert not name.startswith(("assets/audio/boss.wav", "scripts/combat/brain.", "scripts/combat/monster_model.", "scripts/combat/kaykit_rig.",
                             "scenes/studio.", "scripts/studio.", "tests/")), name
# The old forest-only build had no imported monsters. Now the fourth floor
# ships its own roster. Never accept unrelated models or missing LOD files.
root = Path(__file__).resolve().parents[1]
def check_imports(prefix, patterns):
 expected = {f.relative_to(root).as_posix()+'.import'
             for pattern in patterns for f in (root/prefix).glob(pattern)}
 present = {k for k in assets if k.startswith(prefix)}
 assert expected and expected == present, (prefix, 'missing', expected-present, 'unexpected', present-expected)
 print(prefix, len(present), 'imports matched')
check_imports('assets/monsters/', ['crimson/*.glb'])
check_imports('assets/amethyst/', ['*_L[012].glb', '*.png'])
for k in ['atelier.gdc','projection.gdc','mineral.gdshader']:
 assert assets.get('scripts/world/azure/'+k), k
remaps=0
for k,v in assets.items():
 if not k.endswith(('.remap','.import')):continue
 for dst in re.findall(r'^path(?:\.[^=]*)?="res://([^"]+)"',v.decode('utf-8'),re.M):
  assert dst in assets, (k,dst)
  remaps+=1
assert remaps
print('remap references',remaps,'all destinations present')
