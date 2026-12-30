from arms_kit import *

OUTFITS={
    'plain': ('964432','562d35',gold,iron,blue),
    'wraps': (bone,honey,white,oak,cedar),
    'driver': (honey,oak,bone,teal,'419390'),
    'moto': (iron,red,white,rubber,wine),
    'specialist': ('627753',ink,lime,teal,'509489'),
    'bloodhound': (wine,plum,red,plum,grape),
    'sport': (pink,aqua,white,navy,sky),
    'hydra': (red,wine,bone,teal,aqua),
    'midas': (gold,copper,sun,grape,plum)
}

def gloves(name):
    for s in sides:
        for pose in ('grip','support','open','fist','point'):
            with part(pose+('_l' if s<0 else '_r')),frame(scale=(s,1,1)):
                sew(name,pose)

def sew(name,pose):
    leather,cuff,trim,cloth,fold=OUTFITS[name]
    support=pose=='support'
    free=pose in ['open','point','fist']
    palm=V((0,-46,0) if support else ((0,0,0) if free else (35,-4,-9)))
    wrist=palm+V((21,-17,-42))
    elbow=wrist+V((249,-182,-305) if support else (170,-132,-318))
    def sleeve(c,a,b,r,t):
        rod(c,wrist.lerp(elbow,a),wrist.lerp(elbow,b),r,t,12,4)
    sleeve(cloth,.05,1,49,75)
    sleeve(cuff,-.04,.17,40,55)
    sleeve(trim,.09,.125,53,56)
    sleeve(cuff,.18,.28,60,62)
    sleeve(trim,.24,.265,63,64)
    sleeve(fold,.31,.37,59,61)
    sleeve(cloth,.39,.52,65,69)
    sleeve(fold,.52,.57,70,63)
    sleeve(cloth,.59,.72,62,72)
    sleeve(fold,.74,.78,73,70)
    if name=='wraps':
        for i in range(5):sleeve(bone if i%2 else white,i*.067,.08+i*.067,50+i*4,55+i*4)
    elif name=='sport':
        for i,c in enumerate((pink,white,aqua)):sleeve(c,.295+i*.037,.32+i*.037,64,65)
    elif name=='midas':
        sleeve(gold,.10,.26,54,74)
        sleeve(sun,.24,.28,75,75)
    elif name in ['bloodhound','moto']:
        for d in (.14,.31):sleeve(steel,d,d+.04,61,65)
    ball(leather,*wrist,39,37,36)
    if support:
        box(leather,3,-46,0,74,39,98,17)
        for i in range(4):
            d=33-22*i
            finger(leather,[(0,-49,d),(-36,-37,d),(-49,-6,d),(-44,11-i*3,d)])
        finger(leather,[(24,-42,-27),(45,-17,-24),(47,6,12)],16)
    elif free:
        box(leather,0,0,0,93,48,88,19)
        for i in range(4):
            x=i*22-33
            p=[(x,0,33),(x*1.18,1,74),(x*1.42,-3,103),(x*1.55,-12,123-abs(i-1)*8)]
            if pose=='fist' or (pose=='point' and i):
                p=[(x,0,29),(x,-17,52),(x,-46,40),(x,-42,12)]
            finger(leather,p)
        finger(leather,[(-32,-6,-14),(-65,-21,9),(-72,-29,39)] if pose=='open' else [(-32,-6,-14),(-53,-36,1),(-21,-55,21)],16)
    else:
        box(leather,35,-4,-9,39,88,78,16,-.18)
        for i in range(4):
            y=25-i*22
            p=[(35,y,10),(24,y,38),(-6,y,44),(-28,y,27)]
            if not i:p=[(35,26,10),(32,30,52),(16,29,69),(-3,28,64)]
            finger(leather,p)
        finger(leather,[(25,8,-32),(-14,20,-43),(-34,29,-8),(-32,32,16)],15)
    # Back of hand faces +Y in this frame, even for a vertical grip.
    site=(0,23,0) if free else ((0,-66,0) if support else (54,-4,-9))
    with frame(site,0 if free else (pi if support else -pi/2),'Z'):
        appliques(name,leather,trim)
    with frame(wrist):
        box(cuff,10,32,-35,57,16,48,6,-.34)
        for j in [-1,1]:
            box(honey,10+j*19,40,-36,3,4,31,a=-.34)
        pole(trim,10,36,46,-34,9,bev=2)
        pole(ink,10,45,47,-34,5)
        pole(aqua,10,46,48,-34,3)
        with frame((9,34,-31),-.38):
            if name in ['bloodhound','hydra','midas','specialist']:
                if support:
                    appliques(name,leather,trim)
                else:
                    box(trim,0,6,0,49,10,21,5)
                    for j in range(-1,2):pole(cuff,j*13,10,14,0,4,n=6)
            if name=='driver':
                box(oak,0,9,0,65,9,31,4)
                for j in range(3):pole(ink,-13+j*13,11,16,0,5)
            if name=='moto':
                for j in range(4):box(white,-19+j*13,12,0,8,9,26,3,a=-.25,axis='Y')


def finger(c,pts,r=12):
    for i,(p,q) in enumerate(zip(pts,pts[1:])):
        if c in (honey,bone) and i>0:c='db865b'
        rod(c,p,q,r,r-.5,n=8)
        ball(c,*q,r,r,r,n=8)
        if not i:rod(ink if c!=bone else honey,V(p).lerp(V(q),.74),V(p).lerp(V(q),.87),r+.5,n=8)

def appliques(name,c,trim):
    if name=='plain':
        box(oak,0,-2,-2,65,10,45,5)
        for j in range(5):box(honey,-24+j*12,3,14,7,2,2)
    elif name=='wraps':
        for i in range(4):box(white if i%2 else bone,0,0,-24+i*16,81,12,19,5,.18*(-1)**i,'Y')
    elif name=='driver':
        for j in range(4):
            pole(oak,j*18-27,-4,4,16,8,n=8)
            pole(ink,j*18-27,3,5,16,5,n=8)
        box(oak,0,0,-12,67,9,17,4)
        for j in range(7):box(bone,-27+j*9,5,-12,6,2,2)
    elif name=='moto':
        for j in range(4):box(red,j*19-28,1,12,17,20,32,7)
        box(steel,0,0,-14,63,12,16,5)
    elif name=='specialist':
        # Hard knuckle plates and a small target, for people who aim at heads.
        for j in range(4):
            box(ink,j*19-28.5,2,14,18,13,25,6)
            box(teal,j*19-28.5,8,14,12,6,18,4)
        box(ink,0,1,-13,64,11,25,6)
        pole(bone,0,5,9,-13,10.5,n=14)
        pole(red,0,8,10.4,-13,7.4,n=14)
        pole(bone,0,9,11.6,-13,4.2,n=12)
        for j in sides:box(lime,j*24,7,-13,9,4,4,1)
    elif name=='bloodhound':
        # Leech with tiny teeth.
        ball(plum,0,3,0,30,13,29)
        ring(red,0,13,0,19,5,n=12,axis='Y')
        pole(ink,0,10,15,0,15)
        for a,b in circle(8):rod(bone,(14*a,17,14*b),(8*a,17,8*b),4,.5,n=4)
    elif name=='sport':
        for j in range(3):
            for s in sides:box([aqua,bone,navy][j],s*15,2,19-j*16,35,7,9,3,a=-s*.43,axis='Y')
    elif name=='hydra':
        # Quilted potholder with a very short fuse.
        box(wine,0,2,0,70,16,56,7)
        for i in sides:
            ball(white,i*14,10,6,13,8,14)
            ball(ink,i*12,16,5,6)
            box(ink,i*16,18,15,32,6,7,2,a=i*.37,axis='Y')
        box(ink,0,11,-13,38,6,12,2)
        for j in range(4):box(bone,-12+j*8,15,-13,6,5,8,2)
    elif name=='midas':
        box(copper,0,2,0,54,10,51,5,a=.76,axis='Y')
        box(sun,0,9,0,41,9,41,4,a=.76,axis='Y')
        pole(wine,0,12,22,0,21,13,n=6)
        pole(red,0,20,24,0,15,12,n=6)
        box(white,4,24,6,13,2,3,1,a=.6,axis='Y')
