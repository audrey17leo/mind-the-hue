import cv2, numpy as np
U="/mnt/user-data/uploads/"
src={"wash_green":U+"7aefdee6-image.jpg","stone_speckle_a":U+"6e5047e5-image.jpg","blocks_sand":U+"5fa8a898-image.jpg","stone_speckle_b":U+"75459976-image.jpg"}
crops={"wash_green":(40,560,820),"stone_speckle_a":(40,300,820),"blocks_sand":(30,520,840),"stone_speckle_b":(40,380,820)}
S=1024
def periodic(u):
    M,N=u.shape; v=np.zeros_like(u)
    d=u[-1,:]-u[0,:]; v[0,:]+=d; v[-1,:]-=d
    d=u[:,-1]-u[:,0]; v[:,0]+=d; v[:,-1]-=d
    q=np.arange(M).reshape(M,1); r=np.arange(N).reshape(1,N)
    den=2*np.cos(2*np.pi*q/M)+2*np.cos(2*np.pi*r/N)-4; den[0,0]=1
    sm=np.real(np.fft.ifft2(np.fft.fft2(v)/den)); sm-=sm.mean()
    return u-sm
for k,(x0,y0,s) in crops.items():
    im=cv2.imread(src[k]); h,w=im.shape[:2]; s=min(s,w-x0,h-y0)
    a=cv2.resize(im[y0:y0+s,x0:x0+s],(S,S),interpolation=cv2.INTER_AREA)
    lab=cv2.cvtColor(a,cv2.COLOR_BGR2LAB).astype(np.float32)
    L,A,B=lab[...,0],lab[...,1],lab[...,2]
    chroma=np.hypot(A-128,B-128)
    # 1. glare: spots brighter than their surroundings and paler than the paint around them
    P={"wash_green":(61,6,0.9,3),"blocks_sand":(31,9,0.85,2),"stone_speckle_a":(15,16,0.6,1),"stone_speckle_b":(15,16,0.6,1)}[k]
    ks,thr,cf,dil=P
    med=cv2.medianBlur(L.astype(np.uint8),ks).astype(np.float32)
    medc=cv2.medianBlur(chroma.clip(0,255).astype(np.uint8),ks).astype(np.float32)
    glare=((L-med)>thr)&(chroma<medc*cf+1)
    if k=="blocks_sand":
        glare&=(L<235)        # keep the white paper gaps between the blocks
    glare=cv2.morphologyEx(glare.astype(np.uint8)*255,cv2.MORPH_OPEN,np.ones((2,2),np.uint8))
    glare=cv2.dilate(glare,np.ones((3,3),np.uint8),iterations=dil)
    a=cv2.inpaint(a,glare,6,cv2.INPAINT_TELEA)
    lab=cv2.cvtColor(a,cv2.COLOR_BGR2LAB).astype(np.float32)
    L=lab[...,0]
    # 2. even out the light across the sheet (big soft shading from the photo)
    small=cv2.resize(L,(S//8,S//8),interpolation=cv2.INTER_AREA)
    sig={"wash_green":8,"blocks_sand":12,"stone_speckle_a":4,"stone_speckle_b":4}[k]   # smaller = flattens paper ripples too
    light=cv2.resize(cv2.GaussianBlur(small,(0,0),sig),(S,S),interpolation=cv2.INTER_CUBIC)
    L=L-light+light.mean()
    # 3. a bit flatter overall
    m=L.mean(); L=m+(L-m)*0.74
    if k.startswith("stone"):
        # metallic sparkle: pull the colour of bright specks back to the surrounding sand
        sp=(L-cv2.GaussianBlur(L,(0,0),6))>6
        sp=cv2.dilate(sp.astype(np.uint8),np.ones((3,3),np.uint8)).astype(bool)
        for c in (1,2):
            ch=lab[...,c]; ch[sp]=cv2.medianBlur(ch.astype(np.uint8),21).astype(np.float32)[sp]
    lab[...,0]=L.clip(0,255)
    lab[...,1]=128+(lab[...,1]-128)*0.95; lab[...,2]=128+(lab[...,2]-128)*0.95
    a=cv2.cvtColor(lab.clip(0,255).astype(np.uint8),cv2.COLOR_LAB2BGR).astype(np.float64)
    out=np.dstack([periodic(a[...,c]) for c in range(3)]).clip(0,255).astype(np.uint8)
    cv2.imwrite(f"textures/{k}.png",out)
    print(k,"glare px",int((glare>0).sum()))
before=[cv2.resize(cv2.imread(src[k])[y:y+s,x:x+s],(300,300)) for k,(x,y,s) in crops.items()]
after=[cv2.resize(cv2.imread(f"textures/{k}.png"),(300,300)) for k in crops]
cv2.imwrite("flat_check.jpg",np.vstack([np.hstack(before),np.hstack(after)]))
