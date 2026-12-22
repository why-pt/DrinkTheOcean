"""Generate the Blender-independent authored wrist and cradle meshes (NumPy only)."""
from pathlib import Path
import math
import argparse
import struct
import json
import numpy as np

def smooth(a,b,k):
    return np.minimum(a,b)-.25*k*np.square(np.maximum(k-np.abs(a-b),0)/k)

def capsule(p,a,b,ra,rb):
    a,b=np.array(a),np.array(b)
    v=b-a
    t=np.clip(np.sum((p-a)*v,axis=-1)/np.dot(v,v),0,1)
    return np.linalg.norm(p-a-t[...,None]*v,axis=-1)-(ra+(rb-ra)*t)

def ellipsoid(p,center,radii,rotation=(0,0,0)):
    q=p-np.array(center)
    rx,ry,rz=rotation
    for i,j,t in [(1,2,rx),(2,0,ry),(0,1,rz)]:
        a=q[...,i].copy()
        b=q[...,j].copy()
        q[...,i]=math.cos(t)*a+math.sin(t)*b
        q[...,j]=-math.sin(t)*a+math.cos(t)*b
    return (np.linalg.norm(q/np.array(radii),axis=-1)-1)*min(radii)

# Local anchors are in trade_vessel coordinates: camera is towards +Z.
# Closed variants physically wrap a handle along the X axis. Coconut is
# shaped in vessel space, not snapped to the sides with a generic wrist pose.
RIGHT=1


def branch(p, nodes, radius=.004):
    value=np.full_like(p[...,0], np.inf)
    for (a,ra),(b,rb) in zip(nodes,nodes[1:]):
        value=smooth(value,capsule(p,a,b,ra,rb),radius)
    return value


def coconut_hull(p):
    x,y,z=p[...,0],p[...,1],p[...,2]/.91
    angle=np.arctan2(z,x)
    extent=np.interp(y,[-.057,-.055,-.044,-.019,.010,.040,.059,.064,.067],
        [.001,.045,.074,.093,.101,.098,.086,.084,.080])
    w=np.hypot(x,z)-(1+.025*np.sin(3*angle)+.011*np.cos(9*angle))*extent
    return np.maximum(w,np.maximum(-.057-y,y-.067))


def coconut(p, side):
    original=p
    p=p*np.array([side,1,1])
    palm=ellipsoid(p,(.083,-.070,.053),(.030,.022,.035),(.34,-.16,-.20))
    lower=ellipsoid(p,(.055,-.067,.040),(.026,.015,.029),(.12,-.09,-.22))
    wrist=capsule(p,(.088,-.076,.071),(.137,-.106,.133),.026,.028)
    hand=smooth(smooth(palm,lower,.020),wrist,.017)
    for i,angle in enumerate([-.29,-.09,.12,.33]):
        length=(.0,.008,.006,-.007)[i]
        rr=(.0085,.0094,.0091,.0076)[i]
        def at(a,r,y): return (math.cos(a)*r,y,.91*math.sin(a)*r)
        chain=[(at(angle+.31,.085,-.073),rr*1.25),(at(angle+.15,.085,-.052),rr*1.13),
              (at(angle+.06,.099,-.033),rr),(at(angle-.01,.103,-.022+length),rr*.89),
              (at(angle-.02,.101,-.016+length),rr*.75)]
        hand=smooth(hand,branch(p,chain),.0072)
    thumb=[((.108,-.055,.065),.016),((.099,-.034,.073),.014),((.081,-.019,.076),.0118),
           ((.065,-.013,.079),.0105),((.059,-.012,.079),.0086)]
    hand=smooth(hand,branch(p,thumb),.011)
    # Negative space enforces genuine shell clearance even on the mirrored side.
    return np.maximum(hand,.0012-coconut_hull(original))


def close(p, case, side):
    p=p*np.array([side,1,1])
    ry,rz=(.006,.006) if case=='Bail' else ((.011,.011) if case=='Tube' else (.012,.026))
    palm=ellipsoid(p,(.007,.010,rz+.023),(.037,.025,.023),(.20,-.12,-.13))
    wrist=capsule(p,(.021,.001,rz+.044),(.073,-.025,rz+.098),.025,.028)
    thenar=ellipsoid(p,(.034,.014,rz+.024),(.019,.024,.021),(.28,.04,-.32))
    hand=smooth(smooth(palm,wrist,.014),thenar,.013)
    for i,x in enumerate([-.025,-.009,.008,.024]):
        r=(.0084,.0089,.0085,.0074)[i]
        chain=[]
        # Flex around the handle, through the front, then under it. Distal pads
        # arc toward the palm; all four aren't flat parallel prongs.
        for k,phi in enumerate([37,76,122,166,210,247,265]):
            a=math.radians(phi + (i-1.0)*3.2)
            if case=='Bar':
                # Rounded rectangular rail, not a hollowed circle too small for it.
                y=(ry-0.004)*np.sign(math.sin(a))+(r+.0055)*math.sin(a)
                z=(rz-0.004)*np.sign(math.cos(a))+(r+.0055)*math.cos(a)
                if abs(math.sin(a))<.25:y=(ry+r)*math.sin(a)
                if abs(math.cos(a))<.25:z=(rz+r)*math.cos(a)
            else:
                y=(ry+r+.0014)*math.sin(a)
                z=(rz+r+.0014)*math.cos(a)
            chain.append(((x+.0018*math.sin(.9*k+i),y+(0.003 if k==0 else .0),z+(.011 if k==0 else .0)),r*(1.15-.071*k)))
        hand=smooth(hand,branch(p,chain,.0030),.0058)
    thumb=[((.044,.009,rz+.025),.015),((.041,.026,rz+.018),.013),((.031,.030,rz+.009),.011),
           ((.018,.025,rz+.006),.010),((.013,.023,rz+.005),.0085)]
    hand=smooth(hand,branch(p,thumb),.010)
    if case=='Bar':
        q=np.abs(p[...,1:])-np.array([ry,rz]); blank=np.linalg.norm(np.maximum(q,0),axis=-1)+np.minimum(np.max(q,axis=-1),0)
    else:
        blank=np.hypot(p[...,1],p[...,2])-ry
    # Clip only in/near the solid bar, never clip the sleeve or forearm.
    return np.maximum(hand,.0009-blank)


def brace(p,side):
    p=p*np.array([side,1,1])
    palm=ellipsoid(p,(.009,-.024,.033),(.033,.019,.032),(.12,-.12,-.13))
    wrist=capsule(p,(.023,-.030,.053),(.086,-.073,.115),.025,.028)
    hand=smooth(palm,wrist,.016)
    for i,x in enumerate([-.025,-.010,.007,.023]):
        r=(.0083,.009,.0083,.0075)[i]
        lengths=(.031,.043,.039,.028)
        chain=[((x,-.021,.024),r*1.14),((x,-.012,.002),r),
               ((x+.001,-.010,-lengths[i]*.55),r*.92),((x+.002,-.009,-lengths[i]),r*.81)]
        hand=smooth(hand,branch(p,chain),.0059)
    thumb=[((.040,-.021,.038),.015),((.041,-.015,.017),.012),((.038,-.012,.002),.010),((.030,-.010,-.004),.0085)]
    hand=smooth(hand,branch(p,thumb),.010)
    return np.maximum(hand,p[...,1]+.0007)


def triangulate(hand,low,high):
    lattice = .0038
    low=np.array(low);high=np.array(high)
    axes=[np.arange(lo,hi+lattice,lattice) for lo,hi in zip(low,high)]
    grid=np.stack(np.meshgrid(*axes,indexing="ij"),axis=-1)
    ds=hand(grid)
    masks=ds<0
    corners=[np.array(c) for c in [(0,0,0),(1,0,0),(1,1,0),(0,1,0),(0,0,1),(1,0,1),(1,1,1),(0,1,1)]]
    codes=np.zeros(tuple(s-1 for s in ds.shape),dtype=np.uint8)
    for i,(x,y,z) in enumerate(corners):
        codes |= masks[x:x+codes.shape[0],y:y+codes.shape[1],z:z+codes.shape[2]].astype('u1')<<i
    v=[]; indices=[]; shared={}
    # Same six tetrahedra for every cube; all shared outward faces share edges.
    tetra=[(0,5,1,6),(0,1,2,6),(0,2,3,6),(0,3,7,6),(0,7,4,6),(0,4,5,6)]
    for ix in np.argwhere((codes>0)&(codes<255)):
        keys=[tuple(ix+c) for c in corners]
        dist=[ds[c] for c in keys]
        def vertex(a,b):
            ka,kb=keys[a],keys[b]
            key=tuple(sorted((ka,kb)))
            if key not in shared:
                pa,pb=grid[ka],grid[kb]
                shared[key]=len(v)
                v.append(pa+(pb-pa)*(dist[a]/(dist[a]-dist[b])))
            return shared[key]
        for t in tetra:
            neg=[a for a in t if dist[a]<0];pos=[a for a in t if dist[a]>=0]
            if not neg or not pos:
                continue
            if len(neg)==1 or len(pos)==1:
                own,others=(neg[0],pos) if len(neg)==1 else (pos[0],neg)
                indices.append(tuple(vertex(own,b) for b in others))
            else:
                a,b=(vertex(neg[0],p) for p in pos)
                c,d=(vertex(neg[1],p) for p in pos)
                indices.extend([(a,b,d),(a,d,c)])
    verts=np.array(v)
    e=np.eye(3)*.0004
    normal=np.stack([hand(verts+axis)-hand(verts-axis) for axis in e],axis=-1)
    normal/=np.maximum(np.linalg.norm(normal,axis=-1,keepdims=True),1e-14)
    ix=np.array(indices)
    p=verts[ix]
    reversed=(np.sum(np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0])*normal[ix[:,0]],axis=-1)<0)
    ix[reversed]=ix[reversed][:,[0,2,1]]
    # Require watertight topology before writing.
    e=np.sort(np.vstack((ix[:,[0,1]],ix[:,[1,2]],ix[:,[2,0]])),axis=-1)
    assert np.all(np.unique(e,axis=0,return_counts=True)[1]==2)
    print(f"Grip: {len(verts)} vertices / {len(ix)} faces, sealed")
    return verts,normal,ix

def glb(geometry,target,mirrored):
    v,n,i=map(np.copy,geometry)
    if mirrored:
        v[:,0]*=-1;n[:,0]*=-1;i=i[:,[0,2,1]]
    blob=bytearray();views=[];access=[]
    for a,typ,component,kind,use in [(v,'VEC3',5126,'<f4',34962),(n,'VEC3',5126,'<f4',34962),(i.ravel(),'SCALAR',5123,'<u2',34963)]:
        blob.extend(b'\0'*(-len(blob)%4))
        payload=a.astype(kind).tobytes()
        views.append({"buffer":0,"byteOffset":len(blob),"byteLength":len(payload),"target":use})
        access.append({"bufferView":len(views)-1,"componentType":component,"type":typ,"count":len(a),"min":a.min(axis=0).tolist(),"max":a.max(axis=0).tolist()})
        blob.extend(payload)
    blob.extend(b'\0'*(-len(blob)%4))
    model={"asset":{"version":"2.0","generator":"Island Workshop physical grips"},
          "scenes":[{"nodes":[0]}],"scene":0,"nodes":[{"mesh":0,"name":"GripShape"}],
          "meshes":[{"primitives":[{"attributes":{"POSITION":0,"NORMAL":1},"indices":2}]}],
          "buffers":[{"byteLength":len(blob)}],"bufferViews":views,"accessors":access}
    js=json.dumps(model,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
    target.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(blob))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(blob),b'BIN\0')+blob)

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out",type=Path,default=Path(__file__).resolve().parents[1]/"gameplay/crew")
    args=parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    for name in ['Cup','Bail','Tube','Bar','Brace']:
        shape=coconut if name=='Cup' else (brace if name=='Brace' else lambda p, side: close(p,name,side))
        for suffix,side in [('R',1),('L',-1)]:
            if name=='Cup':
                low,high=([-0.005,-.140,-.068],[.177,.039,.174]) if side==1 else ([-.177,-.140,-.068],[.005,.039,.174])
            else:
                low,high=([-.057,-.108,-.065],[.119,.061,.163]) if side==1 else ([-.119,-.108,-.065],[.057,.061,.163])
            mesh=triangulate(lambda p: shape(p,side),low,high)
            glb(mesh,args.out/(name+suffix+".glb"),False)
