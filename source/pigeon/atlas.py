import cv2, numpy as np, json
S=[cv2.imread("/mnt/user-data/uploads/74a2a1c3-image.png"), cv2.imread("/mnt/user-data/uploads/7b15f988-image.png")]
L=[np.load("lab0.npy"), np.load("lab1.npy")]

def cut(sheet, comp, opaque=False, flip=False, rect=None, scale=1.0, grow=0):
    im=S[sheet]
    if rect:
        x,y,w,h=rect; rgb=im[y:y+h,x:x+w].copy(); a=np.full((h,w),255,np.uint8)
    else:
        m=(L[sheet]==comp).astype(np.uint8)
        m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((7,7),np.uint8))
        ys,xs=np.nonzero(m); x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
        pad=6; x0=max(x0-pad,0); y0=max(y0-pad,0); x1=min(x1+pad,im.shape[1]); y1=min(y1+pad,im.shape[0])
        rgb=im[y0:y1,x0:x1].copy(); m=m[y0:y1,x0:x1]
        core=cv2.erode(m,np.ones((3,3),np.uint8))                     # drop the paper-coloured fringe
        # push paint colour outwards into the paper, so soft edges and filtering never show white
        fill=cv2.inpaint(rgb,(1-core).astype(np.uint8)*255,5,cv2.INPAINT_TELEA)
        rgb=fill
        a=(cv2.GaussianBlur(core.astype(np.float32),(0,0),0.8)*255).clip(0,255).astype(np.uint8)
        if opaque: a[:]=255
    if flip: rgb=rgb[:,::-1]; a=a[:,::-1]
    if scale!=1.0:
        sz=(max(1,int(rgb.shape[1]*scale)),max(1,int(rgb.shape[0]*scale)))
        rgb=cv2.resize(rgb,sz,interpolation=cv2.INTER_AREA); a=cv2.resize(a,sz,interpolation=cv2.INTER_AREA)
    return np.dstack([rgb,a])

P={}
P["body_L"]=cut(0,1,opaque=True,scale=0.85)
P["body_R"]=cut(0,1,opaque=True,flip=True,scale=0.85)
P["body_top"]=cut(0,0,rect=(250,120,420,300),scale=0.9)
P["breast"]=cut(0,4,opaque=True,scale=1.0)
P["belly"]=cut(0,5,opaque=True,scale=0.9)
P["neck"]=cut(0,0,rect=(640,675,240,95),scale=1.4)
P["head_L"]=cut(0,2,opaque=True,flip=True,scale=1.25)          # beak faces the front on both sides
P["head_R"]=cut(0,2,opaque=True,scale=1.25)
P["head_top"]=cut(0,0,rect=(760,380,150,90))
P["wing_L"]=cut(1,1,scale=1.0)
P["wing_R"]=cut(1,2,scale=1.0)
P["tail"]=cut(1,3,scale=1.0)
for i,c in enumerate((4,7,9)): P[f"feather_{i}"]=cut(1,c)
P["foot_L"]=cut(1,10,scale=1.3); P["foot_R"]=cut(1,11,scale=1.3)
P["leg"]=cut(1,0,rect=(598,850,14,30),scale=2.0)
P["beak"]=cut(1,13,opaque=True,scale=2.0)
P["eye_L"]=cut(1,12,scale=1.5); P["eye_R"]=cut(1,12,scale=1.5)

# shelf packing, tallest first, 4px gutters
N=2048; G=6
order=sorted(P,key=lambda k:-P[k].shape[0])
atlas=np.zeros((N,N,4),np.uint8); x=y=G; shelf=0; rects={}
for k in order:
    h,w=P[k].shape[:2]
    if x+w+G>N: x=G; y+=shelf+G; shelf=0
    assert y+h+G<=N, ("atlas full", k)
    atlas[y:y+h,x:x+w]=P[k]
    rects[k]=[x/N, 1-(y+h)/N, (x+w)/N, 1-y/N]      # u0, v0, u1, v1 with v pointing up (Blender/glTF)
    x+=w+G; shelf=max(shelf,h)
# background: dilate colours so mip levels never pull in black
rgb=atlas[...,:3].copy(); a=atlas[...,3]
rgb=cv2.inpaint(rgb,(a==0).astype(np.uint8)*255,3,cv2.INPAINT_TELEA) if False else rgb
cv2.imwrite("pigeon_atlas.png",atlas)
json.dump(rects,open("rects.json","w"),indent=1)
print("used height",y+shelf,"of",N)
prev=atlas.copy(); bg=np.full_like(prev[...,:3],(200,240,200))
al=prev[...,3:4]/255.0; comp=(prev[...,:3]*al+bg*(1-al)).astype(np.uint8)
cv2.imwrite("atlas_preview.jpg",cv2.resize(comp,(1024,1024)))
