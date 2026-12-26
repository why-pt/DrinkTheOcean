"""Anatomical viewmodel grips, Drink the Ocean. Original cage/sculpt by project.
Build with Python 3 + NumPy: python tools/make_first_person_grips.py
The single welded skin is a palm loft branching into five separate phalange
chains. Two Catmull-Clark passes round the authored bone, web and nail shapes.
No remeshing, opaque scans, downloaded meshes, rig changes or texture sheets.
All measurements below are millimetres, exported in metres. Mirrored winding
is corrected. The single skin surface carries an optional subtle COLOR_0.
"""
import argparse,json,math,struct
from collections import defaultdict
from pathlib import Path
import numpy as np
def V(*q): return np.array(q,dtype=float)
def unit(q):
    return q/max(1e-12,float(np.linalg.norm(q)))
def mix(a,b,t):return a*(1-t)+b*t
def ringframe(t,w):
    t=unit(t); w=unit(w-t*np.dot(w,t))
    return w,unit(np.cross(w,t))
def spline(points,t):
    n=len(points); f=max(0,min(t,n-1-1.e-9)); k=int(f); u=f-k
    a,b,c,d=[points[max(0,min(n-1,k+i))] for i in [-1,0,1,2]]
    return ((2*b)+(-a+c)*u+(2*a-5*b+4*c-d)*u*u+(-a+3*b-3*c+d)*u*u*u)*.5
def transverse(row,j):
    # Four columns share the three interdigital boundaries, with a lightly
    # scalloped knuckle row rather than separate sausage roots.
    i=min(3,j//2);return (row[i-1]+row[i])*.5 if j%2==0 and 0<j<8 else (
        row[0]*1.5-row[1]*.5 if j==0 else (row[3]*1.5-row[2]*.5 if j==8 else row[i]))
# Right-hand anatomical coordinate frames. W is index -> little finger.
def config(shape):
    paths=[]; thumb=[]
    if shape=='Cup':
        # A coconut is held against the front quarter of each palm. The
        # phalanges wrap around the outer wall, with the opposed thumb ON
        # the near face of the shell. They must read from the player's
        # elevated camera, not only in a turntable of the bare sculpt.
        c=V(137,-106,133); web=V(52,-42,86)
        roots=[9,-8,-24,-39]; tips=[28,14,-3,-18]
        a0=[1.10,1.10,1.13,1.16]; a1=[.63,.60,.59,.65]
        for j in range(4):
            def shell(ang,y,off):
                rad=np.interp(y,[-72,-57,-55,-44,-19,10,40,59],[29,36,45,74,93,101,98,86])
                rad*=1+.025*np.sin(3*ang)+.011*np.cos(9*ang)
                return V(np.cos(ang)*(rad+off),y,.91*np.sin(ang)*(rad+off))
            vals=[]
            for t,off in [(0,13),(.23,12),(.54,10),(.82,9),(1,7)]:
                ang=mix(a0[j],a1[j],t)
                y=mix(roots[j],tips[j],t)+math.sin(t*math.pi)*2
                vals.append(shell(ang,y,off))
            paths.append(np.array(vals))
        w=unit(paths[3][0]-paths[0][0])
        thumb=[V(69,-9,96),V(62,8,90),V(53,21,91),V(49,29,91),V(41,36,90)]
        tw=V(-.92,-.25,.04)
        d=V(.84,-.36,.40); wrist=V(102,-81,109);half=[23,23.5,23,26,32,37]
    elif shape in ('Brace','Edge'):
        w=V(-1,0,0); c=V(86,-73,115); web=V(9,-20,33); wrist=V(40,-40,73);d=V(0,-1,0)
        xs=[28,10,-8,-25]; lengths=[38,46,41,28]
        for j,(x,l) in enumerate(zip(xs,lengths)):
            paths.append(np.array([V(x,-15,11+j*.7),V(x-.6,-10,0),V(x-1.6,-8,-l*.47),V(x-2.7,-8,-l*.79),V(x-4,-7.2,-l)]))
        thumb=[V(44,-19,27),V(47,-14,18),V(45,-10,8),V(39,-8,-1),V(34,-8,-5)]
        if shape=='Edge':
            # Underside plane y=0, near vertical lip at z=-20 mm; fingertip
            # pads pass under this edge before rising against the outside wall.
            for j,(x,reach) in enumerate(zip(xs,[15.,20.,16.,7.])):
                paths[j]=np.array([V(x,-15,14+j),V(x-.4,-11,2),
                                V(x-1.6,-10,-14),V(x-2.8,-4.5,-25.5),V(x-4,reach,-28)])
            thumb=[V(40,-18,31),V(46,-12,16),V(45,-8,2),V(41,-6,-5),V(36,-4,-11)]
        tw=V(.33,.86,.20);half=[23,23.5,23,26,32,37]
    else:
        ry,rz={'Bail':(6,6),'Tube':(11,11),'Bar':(12,26),'CarryBar':(12,26)}[shape]
        w=V(1,0,0);c=V(73,-25,98+rz); wrist=V(41,-6,65+rz);web=V(8,9,38+rz);d=V(.03,.93,.35)
        # Rectangular can: keep the original finger web and contact pads,
        # but bring the proximal carpus above and behind the carry rail.
        # This is a new closed palm, not rotation through the hard corners.
        if shape=='CarryBar':c=V(66,39,116);wrist=V(41,16,90)
        for j,(x,h) in enumerate(zip([-25,-7.5,10,26],[1,1.05,.96,.80])):
            # Curl progressively, from laid-over MCP to foreface PIP to pad.
            # The last phalanx ends beneath rather than inside the metal.
            k=(j-1)*1.3
            paths.append(np.array([V(x,ry+8+k,rz+10+j*1.1),V(x-.5,ry+10+k,rz*.08+4),
                        V(x-1.2,ry+5+(1-h)*10,-rz-4),V(x-1.8,-1+(1-h)*14,-rz-9),
                        V(x-2.7,-ry-7+(1-h)*12,-rz*.22-2+j*.45)]))
        # Thumb crosses the index/metacarpal rather than lying parallel to it.
        thumb=[V(-31,5,rz+30),V(-39,12,rz+19),V(-35,20,rz+9),V(-24,ry+11,rz+5),V(-14,ry+9,rz+5)]
        tw=V(-.1,-.28,-.92);half=[23,23.5,23,26,32,37]
    b=np.mean([pp[0] for pp in paths],axis=0)
    # First cross-section hides inside the matching linen cuff.
    cs=[c+unit(c-wrist)*4,c, mix(c,wrist,.48),wrist,mix(wrist,web,.70),web,b]
    return np.array(paths),w,np.array(cs),np.array(thumb),tw,d,half

class Hand:
    def __init__(self):self.verts=[];self.faces=[];self.nails=[];self.crease=[];self.axes=[];self.ridges=[]
    def v(self,p):self.verts.append(p);return len(self.verts)-1
    def face(self,ids):self.faces.append(tuple(ids))
    def band(self,a,b):
        for j in range(len(a)):self.face([a[j],a[(j+1)%len(a)],b[(j+1)%len(a)],b[j]])
    def finger(self,base,path,w,width,depth,thumb=False):
        # Coarse non-circular dorsal/volar octagons. Crease at each
        # interphalangeal hinge, broader flattened tactile pad and a soft tip.
        family=[(.25,.99,.97),(.70,.96,.91),(1.00,1.015,1.00),(1.34,.94,.86),
                (1.72,.90,.86),(2.0,.95,.97),(2.30,.86,.83),(2.67,.82,.80),
                (2.99,.86,.86),(3.22,.81,.76),(3.54,.79,.70),(3.76,.75,.66),(3.90,.64,.59),(3.98,.42,.40),(4.00,.23,.22)]
        prev=base
        self.axes.append((path,w,width,depth))
        for tt,a,b in family:
            center=spline(path,tt);T=unit(spline(path,tt+.007)-spline(path,tt-.007))
            W,D=ringframe(T,w)
            # UV cross section ordered like the root boundary.
            samp=[(-.78,.74),(0,1.06),(.78,.74),(1.03,-.05),(.70,-.74),(0,-.96),(-.70,-.74),(-1.03,-.05)]
            # Subdivision shrinks phalanges; the finger controls account for it.
            loop=[self.v(center+W*(xx*width*a)+D*(yy*depth*b)) for xx,yy in samp]
            self.band(prev,loop);prev=loop
            if tt in (1.00,2.0): self.crease.append((center,W,D,T,width*a,depth*b))
        center=path[-1];T=unit(path[-1]-spline(path,3.8))
        tip=self.v(center+T*2.35)
        for j in range(8):self.face((prev[j],prev[(j+1)%8],tip))
        mid=spline(path,3.54);T=unit(spline(path,3.8)-spline(path,3.25));W,D=ringframe(T,w)
        self.nails.append((mid,W,D,T,width*.63,depth*.58,max(3.6,np.linalg.norm(path[-1]-path[-2])*.35)))
    def build(self,shape):
        ps,w,cs,th,tw,d,half=config(shape); base=ps[:,0]; origins=[];top=[];bot=[];sides=[]
        n=len(cs)
        for i,c in enumerate(cs):
            along=cs[min(i+1,n-1)]-cs[max(0,i-1)]
            if i==n-1:along=ps[:,1].mean(axis=0)-cs[i-1]
            W,D=ringframe(along,w)
            # A tilted closed palm transitions from the wrist to a dorsal top.
            # The near-black silhouette alone should describe carpus and knuckles.
            alpha=[0,0,.03,.13,.35,.65,1.0][i]
            h=[18,18.3,17.1,15.0,13.3,12.1,8.5][i]
            trow=[];brow=[]
            for j in range(9):
                f=(j-4)*.25
                target=transverse(base,j)
                cross=mix(c+W*f*half[min(i,5)],target+(c-cs[-1]),alpha)
                s=math.sqrt(max(.15,1-.70*f*f))
                # Webbing lies proximal; MCP landmarks are offset by digit.
                if i==n-1 and j%2==0 and j not in (0,8):cross-=unit(along)*3.1
                dt=h*(s+(.18 if i>=4 and j%2 else 0))
                vb=h*(s+.29*np.exp(-((f+.61)/.34)**2)*(1 if i in (3,4,5) else .08))
                trow.append(self.v(cross+D*dt));brow.append(self.v(cross-D*vb))
            top.append(trow);bot.append(brow)
            # Mid-side of rounded palm will form the radial thumb socket.
            sides.append([self.v(mix(self.verts[trow[j]],self.verts[brow[j]],.5) + W*(1.9 if j else -1.9)) for j in (0,8)])
        for i in range(n-1):
            for j in range(8):
                self.face([top[i][j],top[i][j+1],top[i+1][j+1],top[i+1][j]])
                self.face([bot[i][j+1],bot[i][j],bot[i+1][j],bot[i+1][j+1]])
            for side,j in ((0,0),(1,8)):
                if side==0 and i in (3,4):continue
                a,b=sides[i][side],sides[i+1][side]
                self.face([top[i][j],top[i+1][j],b,a]);self.face([a,b,bot[i+1][j],bot[i][j]])
        wristloop=[*top[0],sides[0][1],*reversed(bot[0]),sides[0][0]]
        self.face(wristloop)
        # One shared side vertex at each interdigital border joins the skin.
        mids=[sides[-1][0],*[self.v(mix(self.verts[top[-1][j]],self.verts[bot[-1][j]],.5)) for j in (2,4,6)],sides[-1][1]]
        # 4 connected fingers. Index width, length and curvature differ from pinky.
        for j in range(4):
            k=j*2
            start=[top[-1][k],top[-1][k+1],top[-1][k+2],mids[j+1],bot[-1][k+2],bot[-1][k+1],bot[-1][k],mids[j]]
            # Soft tendons run toward the wrist from the MCP. Stored in the
            # very same cage, not parallel raised cables or separate pieces.
            p1=np.mean([self.verts[top[-1][kk]] for kk in (k,k+1,k+2)],axis=0)
            p0=self.verts[top[3][k+1]]
            self.ridges.append((p0,p1,j))
            self.finger(start,ps[j],w,[9.55,9.85,9.25,8.0][j],[8.65,8.8,8.4,7.6][j])
        hole=[top[3][0],top[4][0],top[5][0],sides[5][0],bot[5][0],bot[4][0],bot[3][0],sides[3][0]]
        # A thumb grows out of the side wall, not as a detached collider.
        # Choose an untwisted correspondence by minimum bridge length; topology
        # is oriented by adjacency on the complete manifold before smoothing.
        ctr=np.mean([self.verts[k] for k in hole],axis=0)
        th=np.vstack((ctr,th[[0,1,2,4]]))
        t=unit(th[1]-ctr);W,D=ringframe(t,tw)
        offsets=[(-.78,.74),(0,1.06),(.78,.74),(1.03,-.05),(.70,-.74),(0,-.96),(-.70,-.74),(-1.03,-.05)]
        ideals=np.array([ctr+W*x*10+D*y*9 for x,y in offsets])
        variants=[seq[i:]+seq[:i] for seq in [hole,list(reversed(hole))] for i in range(8)]
        hole=min(variants,key=lambda seq:np.linalg.norm(np.array([self.verts[k] for k in seq])-ideals,axis=1).sum())
        self.finger(hole,th,tw,12.1,10.6,True)
        return self
def orient(faces):
    ed=defaultdict(list)
    for i,f in enumerate(faces):
        for a,b in zip(f,f[1:]+f[:1]):ed[tuple(sorted((a,b)))].append((i,a<b))
    assert all(len(val)==2 for val in ed.values()),'The palm must be a closed manifold.'
    adj=defaultdict(list)
    for (i,p),(j,q) in ed.values():adj[i].append((j,p==q));adj[j].append((i,p==q))
    seen={0:False};todo=[0]
    while todo:
        i=todo.pop()
        for j,flip in adj[i]:
            n=seen[i]^flip
            if j in seen:assert seen[j]==n,'Unexpected twisted face'
            else:seen[j]=n;todo.append(j)
    assert len(seen)==len(faces),'Unexpected detached island'
    return [f[::-1] if seen[i] else f for i,f in enumerate(faces)]
def subdiv(v,fs):
    fp=np.array([v[list(f)].mean(axis=0) for f in fs]);edges=defaultdict(list);vfaces=defaultdict(list)
    for fi,f in enumerate(fs):
        for a,b in zip(f,f[1:]+f[:1]):edges[tuple(sorted((a,b)))].append(fi);vfaces[a].append(fi)
    vedges=defaultdict(list); ep=[];eid={}
    for (a,b),nb in edges.items():
        eid[(a,b)]=len(ep)+len(v); ep.append((v[a]+v[b]+fp[nb].sum(axis=0))*.25)
        mid=(v[a]+v[b])*.5;vedges[a].append(mid);vedges[b].append(mid)
    nv=v.copy()
    for i,inds in vfaces.items():
        k=len(inds);nv[i]=(fp[inds].mean(axis=0)+2*np.mean(vedges[i],axis=0)+(k-3)*v[i])/k
    nfs=[];off=len(v)+len(ep)
    for fi,f in enumerate(fs):
        for i,p in enumerate(f):nfs.append((p,eid[tuple(sorted((p,f[(i+1)%len(f)])))],off+fi,eid[tuple(sorted((p,f[i-1])))]))
    return np.vstack([nv,ep,fp]),nfs
def output(mesh,shape):
    v=np.array(mesh.verts);f=orient(mesh.faces)
    for _ in range(2):v,f=subdiv(v,f)
    tri=np.array([tr for a,b,c,d in f for tr in [(a,b,c),(a,c,d)]],dtype=int)
    tn=np.cross(v[tri[:,1]]-v[tri[:,0]],v[tri[:,2]]-v[tri[:,0]])
    if np.einsum('ij,ij->',tn,v[tri[:,0]])<0:tri=tri[:,[0,2,1]];tn=-tn
    nor=np.zeros_like(v)
    for j in range(3):np.add.at(nor,tri[:,j],tn)
    nor/=np.maximum(1e-12,np.linalg.norm(nor,axis=1,keepdims=True))
    rgb=np.tile([.963,.888,.845],(len(v),1))
    # Shallow, individually spaced metacarpal ridges taper into the wrist.
    # This avoids a perfectly smooth rubber slab between knuckles and cuff.
    for p0,p1,j in mesh.ridges:
        axis=p1-p0; lng=np.dot(axis,axis); u=np.clip((v-p0)@axis/lng,0,1)
        dis=np.linalg.norm(v-p0-u[:,None]*axis,axis=1)
        ridge=np.exp(-(dis/(3.1 if j in (1,2) else 2.7))**2)*np.sin(np.pi*u)**1.4
        v+=nor*(ridge*.68)[:,None]
        rgb=mix(rgb,np.array([.994,.926,.878]),ridge[:,None]*.72)
    # Pad/knuckle coloration is a small multiplication of the avatar's own
    # skin tone. The skin sheet between the digits is never drawn as lines.
    for path,w,width,depth in mesh.axes:
        for knot in (1,2):
            c=path[knot];T=unit(path[knot+1]-path[knot-1]);W,D=ringframe(T,w)
            q=v-c
            a=np.exp(-((q@T)/4.2)**2-((q@W)/(width*.89))**2)*np.clip(nor@D,0,1)
            rgb=mix(rgb,np.array([.965,.790,.754]),a[:,None]*.60)
    # Actually model a low nail plate, never a floating separate polygon.
    # Near-neutral keratin and small knuckle warmth multiplied by both skins.
    for p,w,d,t,rw,rd,rl in mesh.nails:
        q=v-p; x=q@w;z=q@t;side=q@d; facing=nor@d
        s=(x/rw)**2+(z/rl)**2
        a=np.clip((1.2-s)*4,0,1)*np.clip((side-rd*.35)/max(.3,rd*.38),0,1)*np.clip((facing-.32)*3.6,0,1)
        rim=np.clip(1.0-np.abs(s-1.05)*3.2,0,1)*np.clip((side-rd*.35)/max(.3,rd*.38),0,1)*np.clip((facing-.32)*3.6,0,1)
        rgb=mix(rgb,np.array([.90,.73,.68]),(.69*rim)[:,None])
        rgb=mix(rgb,np.array([1.,.995,.985]),a[:,None])
        v+=d*(.55*a*np.maximum(0,1-s))[:,None]
    for p,w,d,t,rw,rd in mesh.crease:
        q=v-p;a=np.exp(-((q@t-.9)/1.7)**2)*np.exp(-((q@w)/(rw*.82))**4)*np.clip(nor@d,0,1)
        rgb=mix(rgb,np.array([.959,.823,.769]),(a*.54)[:,None])
    # Contact pressure: the skin deforms around, never through, solid metal.
    # These are monotone maps (soft, not vertex clipping): the palm remains
    # watertight and the phalanges retain volume even at rail corners.
    if shape in ('Bar','CarryBar'):
        u=np.maximum(np.abs(v[:,1])/12,np.abs(v[:,2])/26)
        q=1.006+np.logaddexp(0,(u-1.006)*18)/18
        v[:,1:]*=(q/np.maximum(u,1.e-9))[:,None]
    elif shape=='Edge':
        clearance=np.maximum(-v[:,1],-20.-v[:,2])
        push=np.logaddexp(0,(.25-clearance)*1.8)/1.8
        v[:,1]-=push;v[:,2]-=push
    elif shape=='Cup':
        y=v[:,1];radius=np.hypot(v[:,0],v[:,2]/.91)
        angle=np.arctan2(v[:,2]/.91,v[:,0])
        hull=(1+.025*np.sin(3*angle)+.011*np.cos(9*angle))*np.interp(y,[-57,-55,-44,-19,10,40,59,64,67],[1,45,74,93,101,98,86,84,80])
        clearance=np.maximum.reduce([radius-hull,-57-y,y-67])
        press=1.25*np.exp(-(np.maximum(clearance,0)/9)**2)
        v[:,[0,2]]*=(1-press/np.maximum(radius,1.e-9))[:,None]
    # Rebuild normals after sculpting the physical nail and tendon relief.
    tn=np.cross(v[tri[:,1]]-v[tri[:,0]],v[tri[:,2]]-v[tri[:,0]])
    nor=np.zeros_like(v)
    for j in range(3):np.add.at(nor,tri[:,j],tn)
    nor/=np.maximum(1e-12,np.linalg.norm(nor,axis=1,keepdims=True))
    # A control vertex in the thumb socket is removed with its old faces.
    # Do not export it as a loose vertex or leave an unused zero normal.
    used,packed=np.unique(tri.ravel(),return_inverse=True)
    return v[used]*.001,nor[used],packed.reshape(tri.shape),rgb[used]
def save(path,g,mirror):
    v,n,i,col=[a.copy() for a in g]
    if mirror:v[:,0]*=-1;n[:,0]*=-1;i=i[:,[0,2,1]]
    data=bytearray();views=[];acc=[]
    for a,typ,comp,dtype,target in [(v,'VEC3',5126,'<f4',34962),(n,'VEC3',5126,'<f4',34962),(col,'VEC3',5126,'<f4',34962),(i.ravel(),'SCALAR',5123,'<u2',34963)]:
        data.extend(b'\0'*(-len(data)%4));raw=a.astype(dtype).tobytes()
        views.append(dict(buffer=0,byteOffset=len(data),byteLength=len(raw),target=target));data.extend(raw)
        acc.append(dict(bufferView=len(views)-1,componentType=comp,type=typ,count=len(a),min=a.min(axis=0).tolist(),max=a.max(axis=0).tolist()))
    data.extend(b'\0'*(-len(data)%4))
    m=dict(asset=dict(version='2.0',generator='Drink the Ocean: anatomical welded hand cages'),scenes=[dict(nodes=[0])],scene=0,
           nodes=[dict(name='GripShape',mesh=0)],meshes=[dict(primitives=[dict(attributes={'POSITION':0,'NORMAL':1,'COLOR_0':2},indices=3,material=0)])],
           materials=[dict(name='SkinMultiply',pbrMetallicRoughness=dict(baseColorFactor=[1,1,1,1],metallicFactor=0,roughnessFactor=.77))],
           buffers=[dict(byteLength=len(data))],bufferViews=views,accessors=acc)
    js=json.dumps(m,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
    path.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(data))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(data),b'BIN\0')+data)
if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument('--out',type=Path,default=Path(__file__).resolve().parents[1]/'gameplay/crew/grips');args=ap.parse_args();args.out.mkdir(parents=True,exist_ok=True)
    for kind in ('Cup','Bail','Tube','Bar','Brace','Edge','CarryBar'):
        g=output(Hand().build(kind),kind)
        for s in (('L',) if kind=='Edge' else (('R',) if kind=='CarryBar' else ('R','L'))):save(args.out/(kind+s+'.glb'),g,s=='L')
        print(kind,len(g[0]),'vertices;',len(g[2]),'triangles, 1 skin surface, 1 welded component.')
