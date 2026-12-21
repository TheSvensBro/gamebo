import numpy as np, json, os, sys
from PIL import Image
from scipy import ndimage as ndi
import sys; SRC=sys.argv[1] if len(sys.argv)>1 else 'tools/boy_puppet_parts.jpg'
im=Image.open(SRC).convert('RGB'); a=np.array(im).astype(int)
fg=ndi.binary_opening(~(a.min(2)>=236),iterations=1)
lab,n=ndi.label(fg); objs=ndi.find_objects(lab)
def comp(x0,x1,y0,y1):  # компонент по примерному bbox
    for i,s in enumerate(objs,1):
        if abs(s[1].start-x0)<6 and abs(s[1].stop-x1)<6 and abs(s[0].start-y0)<6 and abs(s[0].stop-y1)<6: return lab==i
    raise SystemExit('нет компонента %s'%[x0,x1,y0,y1])
M={'torso':comp(61,208,183,433),'head':comp(360,525,49,232),'arm_a':comp(263,379,235,480),'arm_b':comp(504,632,242,459),
   'leg_a':comp(304,432,390,726),'leg_b':comp(462,605,392,721)}
E=0.285; EXT=10
OUT=sys.argv[2] if len(sys.argv)>2 else 'assets/sprites/puppet/boy'; os.makedirs(OUT,exist_ok=True)
rgba=np.dstack([np.array(im),np.where(True,255,0)*np.ones(a.shape[:2],int)]).astype('uint8')
def piece(mask,y0,y1,name):
    """вырезает часть (строки y0..y1 внутри маски), масштабирует, сохраняет; возвращает (x0,y0) верхнего-левого в исходных px"""
    m=mask.copy(); m[:y0]=False; m[y1+1:]=False
    ys,xs=np.where(m); bx0,bx1,by0,by1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
    r=rgba[by0:by1,bx0:bx1].copy(); r[:,:,3]=np.where(m[by0:by1,bx0:bx1],255,0)
    img=Image.fromarray(r,'RGBA'); w,h=img.size; nw,nh=max(1,round(w*E)),max(1,round(h*E))
    sm=img.convert('RGBa').resize((nw,nh),Image.LANCZOS).convert('RGBA'); arr=np.array(sm); arr[:,:,3]=np.where(arr[:,:,3]>=128,255,0)
    Image.fromarray(arr).save(f'{OUT}/{name}.png'); return bx0,by0,bx1,by1
def cx_at(mask,y): 
    xs=np.where(mask[y])[0]; return (xs.min()+xs.max())/2.0
G=np.array([448,724.]); P=np.array([442,440.])
info={}
info['torso']=piece(M['torso'],0,10**4,'torso')
info['head']=piece(M['head'],0,10**4,'head')
# сдвиг торса в собранную фигуру: нижний центр торса -> (442,448)
tb=info['torso']; tdx,tdy=442-(tb[0]+tb[2])/2, 448-tb[3]
parts={}  # имя -> (bbox исходный, сдвиг в собранной фигуре)
parts['torso']=(info['torso'],(tdx,tdy)); parts['head']=(info['head'],(0,0))
cuts={'arm_a':352,'arm_b':338,'leg_a':545,'leg_b':538}
joints={}
for k,cut in cuts.items():
    m=M[k]; ys=np.where(m.any(1))[0]; top,bot=ys.min(),ys.max()
    up=piece(m,top,cut+EXT,k+'_u'); lo=piece(m,cut,bot,k+'_l')
    parts[k+'_u']=(up,(0,0)); parts[k+'_l']=(lo,(0,0))
    off=30 if k.startswith('arm') else 28
    joints[k]={'top':(cx_at(m,top+off),top+off),'knee':(cx_at(m,cut),cut)}
# рука: центр кулака у near-руки (arm_b)
yb=np.where(M['arm_b'].any(1))[0].max(); hand_src=(cx_at(M['arm_b'],yb-22),yb-22)
json.dump({'parts':{k:[list(map(float,v[0])),list(map(float,v[1]))] for k,v in parts.items()},'joints':{k:{kk:list(map(float,vv)) for kk,vv in v.items()} for k,v in joints.items()},'hand':list(map(float,hand_src)),'E':E,'G':G.tolist(),'P':P.tolist()},open('rig_data.json','w'),indent=1)
# предпросмотр сборки в позе покоя (исходные px) для проверки
canvas=Image.new('RGBA',(900,800),(70,70,100,255))
def put(name,order):
    (x0,y0,x1,y1),(dx,dy)=parts[name]; p=Image.open(f'{OUT}/{name}.png'); p=p.resize((round(p.width/E),round(p.height/E)),Image.NEAREST)
    canvas.alpha_composite(p,(int(x0+dx)+200,int(y0+dy)+20))
for nm in ['arm_a_l','arm_a_u','leg_a_l','leg_a_u','leg_b_l','leg_b_u','torso','head','arm_b_l','arm_b_u']: put(nm,0)
canvas.crop((200,20,800,760)).save('rest.png'); print(joints, hand_src, 'torso shift',tdx,tdy)
