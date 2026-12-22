"""Small deterministic source for the two original rigged island-crew GLBs. Metres, Y up, face -Z."""
import json, math, struct
from pathlib import Path
import numpy as np
import io, argparse
from PIL import Image
from math import sin, cos, pi
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--out',type=Path,default=Path(__file__).resolve().parents[1]/'gameplay/crew')
OUT=parser.parse_args().out
OUT.mkdir(exist_ok=True, parents=True)
def rgb(h): return h
def pw(x,p): return math.copysign(abs(x)**p,x)
def unit(x): a=np.asarray(x,float);return a/(np.linalg.norm(a)+1e-14)
class Rig:
    def __init__(self):
        self.b={};self.groups={};self.parent={}
    def bone(self,k,p=(0,0,0),parent=None):
        self.b[k]=np.array(p,float);self.parent[k]=parent;self.groups[k]=[[],[],[],[]]
    def shell(self,k,rings,color):
        # rings bottom to top in consistent direction; end caps with own normals.
        rs=np.asarray(rings,float);R,N=rs.shape[:2];verts=list(rs.reshape(-1,3))
        ix=[]
        for i in range(R-1):
            for j in range(N):
                a=i*N+j;b=i*N+(j+1)%N
                ix.extend([[a,a+N,b+N],[a,b+N,b]])
        for i in (0,R-1):
            base=len(verts); verts.extend(rs[i]);center=len(verts);verts.append(np.mean(rs[i],axis=0))
            for j in range(N):
                a=base+j;b=base+(j+1)%N
                ix.append([center,a,b] if not i else [center,b,a])
        vs=np.asarray(verts);f=np.array(ix);fn=np.cross(vs[f[:,1]]-vs[f[:,0]],vs[f[:,2]]-vs[f[:,0]])
        n=np.zeros_like(vs)
        for t in range(3):np.add.at(n,f[:,t],fn)
        n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-12)
        v,norm,c,idx=self.groups[k];off=len(v);v.extend(vs-self.b[k]);norm.extend(n);c.extend([rgb(color)]*len(vs));idx.extend((f+off).ravel())
    def loft(self,k,x,z,stations,c,p=1,n=20):
        self.shell(k, [[(x+rx*pw(cos(2*pi*j/n),p),y,z+rz*pw(sin(2*pi*j/n),p)) for j in range(n)] for y,rx,rz in stations],c)
    def ball(self,k,pos,size,c,tilt=0,roll=0,n=14,q=8):
        x,y,z=pos;rx,ry,rz=size;rs=[]
        for i in range(q+1):
            lat=-pi/2+.003+(pi-.006)*i/q;ring=[]
            for j in range(n):
                t=2*pi*j/n;vx=rx*cos(lat)*cos(t);vy=ry*sin(lat);vz=rz*cos(lat)*sin(t)
                vx,vy=vx*cos(roll)-vy*sin(roll),vx*sin(roll)+vy*cos(roll)
                vy,vz=vy*cos(tilt)-vz*sin(tilt),vy*sin(tilt)+vz*cos(tilt)
                ring.append((x+vx,y+vy,z+vz))
            rs.append(ring)
        self.shell(k,rs,c)
    def ovalbox(self,k,pos,sz,c,p=.46):
        x,y,z=pos;rx,ry,rz=sz
        self.loft(k,x,z,[(y-ry,rx*.83,rz*.83),(y-ry*.68,rx,rz),(y+ry*.68,rx,rz),(y+ry,rx*.83,rz*.83)],c,p=p,n=16)
    def tube(self,k,points,r,c,n=8):
        pts=np.asarray(points,float);rs=[]
        for i,pt in enumerate(pts):
            up=unit(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)])
            guide=(0,0,1) if abs(up[2])<.9 else (0,1,0)
            a=unit(np.cross(up,guide));b=np.cross(a,up)
            rs.append([pt+r*(a*cos(2*pi*j/n)+b*sin(2*pi*j/n)) for j in range(n)])
        self.shell(k,rs,c)
    def ribbon(self,k,centres,halfwidth,c):
        # rounded, surface-following external strip on fronts and backs.
        rs=[]
        for x,y,z in centres:
            rs.append([(x+halfwidth*pw(cos(2*pi*j/12),.4),y,z+.005*pw(sin(2*pi*j/12),.7)) for j in range(12)])
        self.shell(k,rs,c)
    def save(self,name):
        g={"asset":{"version":"2.0","generator":"Island Crew workshop"},"scene":0,"scenes":[{"nodes":[0]}],
           "nodes":[],"meshes":[],"materials":[{"name":"Sunwashed matte paint","pbrMetallicRoughness":{"metallicFactor":0,"roughnessFactor":.79}}],
           "bufferViews":[],"accessors":[]}
        binary=bytearray();ks=list(self.b)
        # One tiny sRGB palette maps paint consistently on both GL Compatibility and Forward+.
        # Constant UV per patch sits inside a padded 8px cell; nearest avoids palette bleed.
        palette=list(dict.fromkeys(color for k in ks for color in self.groups[k][2]))
        w,h=len(palette)*8,8
        pixels=np.zeros((h,w,3),dtype=np.uint8)
        for i,col in enumerate(palette):pixels[:,8*i:8*i+8]=[int(col[t:t+2],16) for t in (0,2,4)]
        png=io.BytesIO();Image.fromarray(pixels).save(png,format="PNG")
        binary.extend(png.getvalue())
        g['bufferViews']=[{"buffer":0,"byteOffset":0,"byteLength":len(binary)}]
        g['images']=[{"mimeType":"image/png","bufferView":0,"name":name+" paint"}]
        g['samplers']=[{"magFilter":9728,"minFilter":9728,"wrapS":33071,"wrapT":33071}]
        g['textures']=[{"sampler":0,"source":0}]
        g['materials'][0]['pbrMetallicRoughness']['baseColorTexture']={"index":0}
        uvmap={c:((i+.5)/len(palette),.5) for i,c in enumerate(palette)}
        def arr(values,kind,typ,component,target):
            a=np.asarray(values,dtype=kind);binary.extend(b'\0'*(-len(binary)%4));o=len(binary);bs=a.tobytes();binary.extend(bs)
            bi=len(g['bufferViews']);g['bufferViews'].append({"buffer":0,"byteOffset":o,"byteLength":len(bs),"target":target})
            res={"bufferView":bi,"componentType":component,"count":len(a),"type":typ}
            if typ=='VEC3' and component==5126:
                res['min']=a.min(axis=0).tolist();res['max']=a.max(axis=0).tolist()
            i=len(g['accessors']);g['accessors'].append(res);return i
        for k in ks:
            p=self.parent[k];node={"name":k,"translation":(self.b[k]-(self.b[p] if p else 0)).tolist()}
            kids=[i for i,nm in enumerate(ks) if self.parent[nm]==k]
            if kids:node['children']=kids
            vs,ns,cs,ind=self.groups[k]
            if vs:
                pos=arr(vs,'<f4','VEC3',5126,34962);nor=arr(ns,'<f4','VEC3',5126,34962)
                uv=arr([uvmap[c] for c in cs],'<f4','VEC2',5126,34962);ix=arr(ind,'<u2','SCALAR',5123,34963)
                node['mesh']=len(g['meshes']);g['meshes'].append({"name":k+"_sculpt","primitives":[{"attributes":{"POSITION":pos,"NORMAL":nor,"TEXCOORD_0":uv},"indices":ix,"material":0}]})
            g['nodes'].append(node)
        binary.extend(b'\0'*(-len(binary)%4));g['buffers']=[{"byteLength":len(binary)}]
        js=json.dumps(g,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
        blob=struct.pack('<4sII',b'glTF',2,28+len(js)+len(binary))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(binary),b'BIN\0')+binary
        (OUT/(name+'.glb')).write_bytes(blob)
        print(name,len(blob),sum(len(self.groups[k][3])//3 for k in ks),'triangles')
def hero(ef):
    m=Rig();m.bone('Rig');m.bone('Hips',(0,.8,0),'Rig');m.bone('Torso',(0,.84,0),'Hips');m.bone('Head',(0,1.34,0),'Torso')
    cream='F7E5BC';navy='233F53';ink='28323C';tan='B47549';brass='E5BC6A';red='DA6047';sea='277D81'
    skin='DD9C75' if ef else 'CA8E64';shadow='B87355' if ef else 'A56649';hair='4D342D' if ef else '684938';hair2='684736' if ef else '78583D'
    shirt=red if ef else sea;bottom='366875' if ef else '997C58';trim='F0B47D' if ef else '8DC4AD'
    sw=1 if ef else 1.06
    m.loft('Hips',0,0,[(.72,.17,.1),(.76,.205,.135),(.87,.206,.142),(.91,.18,.12)],bottom,p=.75)
    m.loft('Torso',0,0,[(.84,.186,.126),(.88,.216,.147),(1.05,.216*sw,.148),(1.19,.25*sw,.158),(1.275,.221*sw,.143),(1.303,.154,.118)],cream if ef else sea,p=.72)
    m.loft('Torso',0,0,[(1.275,.107,.095),(1.355,.122,.103),(1.405,.111,.094)],skin)
    # Face ends at an angled soft jaw; a projecting forehead doesn't hide the eyes.
    m.loft('Head',0,-.01,[(1.318,.086,.084),(1.341,.158,.138),(1.391,.201,.172),(1.49,.222,.192),(1.595,.222,.19),(1.678,.197,.167),(1.723,.148,.131)],skin,p=.81,n=28)
    for s in (-1,1):
        m.ball('Head',(s*.215,1.475,-.003),(.046,.068,.046),skin)
        m.ball('Head',(s*.245,1.48,-.018),(.019,.032,.022),shadow)
        ex=.085*s
        m.ball('Head',(ex,1.505,-.187),(.025,.034,.014),ink,roll=.03*s)
        m.ball('Head',(ex-.005,1.517,-.201),(.006,.007,.004),cream,n=8,q=4)
        m.ball('Head',(ex,1.562,-.188),(.051,.013,.014),hair,roll=(-.07 if ef else .11)*s)
        if ef:
            for j in range(3):m.ball('Head',(.13*s+.012*j*s,1.448+.008*(j%2),-.176+j*.004),(.0038,.0038,.0035),shadow,n=6,q=4)
    m.ball('Head',(0,1.455,-.204),(.042,.038,.034),skin)
    m.tube('Head',[(-.045,1.404,-.172),(-.019,1.397,-.183),(.013,1.398,-.184),(.039,1.409 if ef else 1.401,-.177)],.0065,'875044')
    # Hair at crown / cropped sides.
    m.loft('Head',0,.012,[(1.604,.227,.19),(1.644,.233,.202),(1.707,.2,.17),(1.748,.115,.10)],hair,p=.8)
    for s in (-1,1):
        m.ball('Head',(s*.20,1.565,.026),(.035,.082,.086),hair,tilt=.20)
    if ef:
        # swept curls and knotted bandanna, open work-shirt with hand piping, cross-body parcel.
        for j in range(12):
            a=2*pi*j/12
            m.ball('Head',(.175*cos(a),1.694+.022*sin(2*a),.151*sin(a)),(.09,.084,.085),hair2 if j in (1,4,10) else hair,roll=.35*sin(a))
        m.ball('Head',(-.055,1.742,-.048),(.162,.091,.119),hair,roll=-.20)
        m.ball('Head',(.073,1.736,-.037),(.12,.077,.106),hair2,roll=.15)
        m.loft('Head',0,.008,[(1.605,.227,.193),(1.618,.233,.195),(1.641,.233,.197)],'368A88',p=.83)
        m.ball('Head',(.228,1.617,.095),(.041,.032,.035),'368A88')
        m.ball('Head',(.222,1.572,.116),(.020,.064,.023),'368A88',roll=-.27)
        for s in (-1,1):
            m.ribbon('Torso',[(s*.126,.852,-.124),(s*.133,.90,-.148),(s*.142,1.08,-.153),(s*.157,1.21,-.155),(s*.143,1.277,-.127)],.069,shirt)
            m.ribbon('Torso',[(s*.078,.862,-.142),(s*.083,1.05,-.161),(s*.102,1.20,-.163),(s*.091,1.268,-.135)],.010,'ED956B')
            m.ribbon('Torso',[(s*.121,1.192,-.168),(s*.131,1.225,-.16),(s*.102,1.283,-.135)],.028,'E98762')
            m.ball('Torso',(s*.18,1.16,.038),(.089,.145,.12),shirt)
        m.ribbon('Torso',[(-.152,.874,-.15),(-.105,.971,-.164),(0,1.075,-.166),(.115,1.209,-.172),(.168,1.27,-.128)],.021,'896044')
        m.ovalbox('Torso',(-.155,.87,-.136),(.072,.059,.028),tan)
        m.ovalbox('Torso',(-.156,.889,-.163),(.074,.029,.012),'CCA06C')
        m.ball('Torso',(-.155,.877,-.177),(.01,.007,.005),brass,n=8,q=4)
        # collar neck & wave icon small, not projected text
        m.tube('Torso',[(-.061,1.285,-.13),(-.028,1.259,-.151),(.015,1.255,-.153),(.063,1.28,-.132)],.010,'D1BE9C')
        m.tube('Torso',[(-.046,1.115,-.155),(-.025,1.128,-.159),(0,1.115,-.162),(.026,1.128,-.16)],.006,'288A91')
    else:
        # Breton deck cap: soft crown, curved peak and enamel wave pin.
        m.loft('Head',0,.012,[(1.6,.229,.193),(1.64,.234,.198),(1.69,.258,.204),(1.741,.217,.177),(1.772,.121,.107)],navy,p=.77,n=24)
        m.loft('Head',0,.007,[(1.595,.231,.196),(1.61,.236,.201),(1.622,.237,.202)],sea,p=.83)
        m.ball('Head',(0,1.617,-.168),(.210,.028,.128),navy,tilt=.14,n=22)
        m.ball('Head',(0,1.67,-.192),(.032,.026,.008),brass)
        m.tube('Head',[(-.02,1.668,-.202),(-.006,1.676,-.204),(.007,1.662,-.205),(.02,1.671,-.202)],.004,cream)
        for y in [1.01,1.09,1.17,1.231]:
            rx=(.222 if y<1.14 else .255)*sw
            m.loft('Torso',0,0,[(y,rx,.153),(y+.024,rx,.155)],'A1CBB7',p=.72,n=20)
        m.ovalbox('Torso',(0,1.015,-.141),(.157,.114,.021),bottom,p=.58)
        m.ovalbox('Torso',(0,1.027,-.17),(.093,.052,.009),'B49565')
        for s in (-1,1):
            m.ribbon('Torso',[(s*.117,1.085,-.157),(s*.129,1.18,-.165),(s*.159,1.275,-.126)],.025,bottom)
            m.ovalbox('Torso',(s*.128,1.139,-.166),(.023,.017,.007),brass)
        m.ovalbox('Torso',(-.145,.925,-.136),(.037,.048,.024),navy)
        m.tube('Torso',[(-.166,.958,-.138),(-.171,1.021,-.141)],.006,ink)
        for y in [.915,.932]:m.tube('Torso',[(-.167,y,-.162),(-.124,y,-.163)],.0025,cream)
    # Legs articulated about hip, knee and ankle. The sole plane is y=0.
    for sign,short in [(-1,'L'),(1,'R')]:
        x=.117*sign
        leg='Thigh'+short; knee='Shin'+short;foot='Foot'+short; arm='UpperArm'+short;fore='Forearm'+short
        m.bone(leg,(x,.80,0),'Hips');m.bone(knee,(x,.45,0),leg);m.bone(foot,(x,.10,0),knee)
        m.loft(leg,x,0,[(.453,.079,.084),(.52,.095,.102),(.69,.108,.11),(.79,.101,.102)],bottom,p=.72)
        m.loft(leg,x,0,[(.463,.086,.092),(.473,.092,.096),(.497,.093,.099)],'609191' if ef else 'C5A677',p=.71)
        m.loft(knee,x,.004,[(.107,.049,.048),(.22,.064,.071),(.345,.075,.078),(.463,.07,.07)],skin,n=16)
        m.loft(knee,x,.005,[(.117,.06,.061),(.156,.063,.064),(.188,.062,.064)],cream if ef else navy,n=16)
        m.ovalbox(foot,(x,.032,-.039),(.086,.032,.126),cream)
        m.ovalbox(foot,(x,.072,-.033),(.086,.050,.121),navy if ef else '926545')
        m.ovalbox(foot,(x,.108,-.001),(.069,.031,.064),navy if ef else tan)
        for j in range(2):
            m.tube(foot,[(x-.044,.115,-.069+j*.014),(x,.124,-.072+j*.014),(x+.043,.117,-.068+j*.014)],.0035,cream)
        ax=sign*(.253 if ef else .269);m.bone(arm,(ax,1.218,0),'Torso');m.bone(fore,(ax+sign*.029,.979,.002),arm)
        m.ball(arm,(ax,1.167,.004),(.099,.124,.104),shirt,roll=sign*.08)
        m.loft(arm,ax+sign*.015,.005,[(1.065,.077,.085),(1.078,.087,.089),(1.106,.084,.091)],trim,p=.94,n=16)
        m.ball(arm,(ax+sign*.022,1.036,.003),(.064,.090,.071),skin)
        m.ball(fore,(ax+sign*.028,.929,-.003),(.059,.102,.069),skin)
        m.ball(fore,(ax+sign*.028,.826,-.008),(.057,.071,.061),skin)
        m.ball(fore,(ax-sign*.015,.837,-.045),(.025,.045,.033),skin,roll=sign*.3)
        if (ef and sign==1) or (not ef and sign==-1):
            m.loft(fore,ax+sign*.028,-.004,[(.852,.055,.062),(.862,.061,.067),(.874,.060,.068)],sea if ef else navy)
            if not ef:m.ovalbox(fore,(ax+sign*.08,.868,-.012),(.011,.019,.023),brass)
    m.save('Efim' if ef else 'Vlad')
for ef in (True,False):hero(ef)
