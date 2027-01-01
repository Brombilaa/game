import subprocess, os, sys
T='/tmp/tr'; G='/home/user/game/assets'
FONT=G+'/fonts/SpecialElite-Regular.ttf'; FONT2=G+'/fonts/CinzelDecorative-Bold.ttf'
def run(a):
    r=subprocess.run(a,capture_output=True,text=True)
    if r.returncode: print(r.stderr[-1500:]); sys.exit(1)
VF="scale=1920:1080,fps=24,format=yuv420p"
def esc(t): return t.replace("'", "\u2019").replace(":", "\\:")
def clip(name, src, ss, d, fi=0.15, fo=0.15, txt=None):
    out=f'{T}/seg/{name}.mp4'
    vf=f"{VF},fade=t=in:st=0:d={fi},fade=t=out:st={d-fo}:d={fo}"
    run(['ffmpeg','-v','error','-y','-ss',str(ss),'-t',str(d),'-i',f'{T}/{src}.avi','-an','-vf',vf,'-c:v','libx264','-crf','16','-preset','medium',out])
    return (name,d)
def card(name, lines, d, size=58):
    out=f'{T}/seg/{name}.mp4'
    n=len(lines); parts=[]
    for i,l in enumerate(lines):
        y=f"(h-{n*size*1.5:.0f})/2+{i*size*1.5:.0f}"
        parts.append(f"drawtext=fontfile={FONT}:text='{esc(l)}':fontcolor=0xE6DCC8:fontsize={size}:x=(w-text_w)/2:y={y}:alpha='if(lt(t,0.35),t/0.35,if(gt(t,{d-0.35}),({d}-t)/0.35,1))'")
    vf=",".join(parts)+",format=yuv420p"
    run(['ffmpeg','-v','error','-y','-f','lavfi','-i',f'color=c=black:s=1920x1080:r=24:d={d}','-vf',vf,'-c:v','libx264','-crf','16',out])
    return (name,d)
def still(name, png, d):
    out=f'{T}/seg/{name}.mp4'
    vf=f"scale=1920:1080,zoompan=z='1+0.04*on/{int(d*24)}':d={int(d*24)}:s=1920x1080:fps=24,fade=t=in:st=0:d=0.6,format=yuv420p"
    run(['ffmpeg','-v','error','-y','-loop','1','-i',png,'-t',str(d),'-vf',vf,'-c:v','libx264','-crf','16',out])
    return (name,d)
segs=[]
segs.append(card('c1',['AURORA, RIO GRANDE DO SUL','','Um símbolo sangra numa árvore.'],3.2))
segs.append(clip('s1','parque_andar',1.3,3.0,0.4))
segs.append(clip('s2','parque_combate',3.6,3.0))
segs.append(card('c2',['Nem todos voltam.'],1.6))
segs.append(clip('s3','parque_combate',9.2,9.0))
segs.append(card('c3',['Investigue.  Interrogue.  Desconfie.'],2.0))
segs.append(clip('s4','delegacia_noite',1.2,3.0))
segs.append(clip('s5','biblioteca',1.1,2.6))
segs.append(clip('s6','fazenda',1.2,3.4))
segs.append(card('c4',['Cada pista custa um pouco','da sua sanidade.'],2.4))
segs.append(clip('s7','cripta_roberto',0.4,3.0))
segs.append(card('c5',['O pacto já foi selado.'],1.8))
segs.append(clip('s8','dama_transformacao',4.6,6.0,0.1,0.1))
segs.append(clip('s9','dama_morte',7.8,3.2,0.1,0.1))
segs.append(clip('s10','dama_fim',6.0,1.7,0.1,0.25))
segs.append(card('c6',['Exploração em tempo real.','Combate tático por turnos.','Sanidade como recurso.'],3.2,54))
segs.append(card('c0',[''],0.9))
segs.append(still('titulo',f'{T}/cartela_titulo.png',5.5))
open(f'{T}/seg/lista.txt','w').write("".join(f"file '{T}/seg/{n}.mp4'\n" for n,_ in segs))
run(['ffmpeg','-v','error','-y','-f','concat','-safe','0','-i',f'{T}/seg/lista.txt','-c','copy',f'{T}/video_mudo.mp4'])
t=0; tl={}
for n,d in segs: tl[n]=t; t+=d
print(tl, 'total',t)
import json; json.dump({'tl':tl,'total':t},open(f'{T}/tl.json','w'))
