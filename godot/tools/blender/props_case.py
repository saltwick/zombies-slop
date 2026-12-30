# The luggage nobody claimed: a low, wide steel case with a ribbed lid that swings back. Parts by name: world/view/case_view.gd turns `lid`.
DRAB='5f7350'; DARK='3f4e3a'; EDGE='8b9a6d'
W,D,H,L=1.44,.66,.35,.17                                          # width, depth, height of the tub, height of the lid
SEG={'4':'bcfg','0':'abcdef','7':'abc','1':'bc','3':'abcdg'}
def digit(ch,x,y,z,s=.055,t=.017):                                # stencil: seven strokes with gaps between them
    for k in SEG[ch]:
        u,v,w,h={'a':(0,2*s,1,0),'d':(0,0,1,0),'g':(0,s,1,0),'b':(s/2,1.5*s,0,1),'c':(s/2,.5*s,0,1),'e':(-s/2,.5*s,0,1),'f':(-s/2,1.5*s,0,1)}[k]
        B(ivory,x+u,y+v,z,(s-t*1.5) if w else t,(s-t*1.5) if h else t,.006)
def corner(sx,sz,y,h,top):                                        # an iron shoe over each corner, a bolt on it
    B(iron,sx*(W/2-.045),y,sz*(D/2+.006),.13,h,.03)
    B(iron,sx*(W/2+.006),y,sz*(D/2-.045),.03,h,.13)
    B(iron,sx*(W/2-.04),top,sz*(D/2-.04),.13,.03,.13)
    Z(silver,sx*(W/2-.045),y,sz*(D/2+.024),.018,.014,n=4)
start(amber)
B(DARK,0,.05,0,W-.06,.05,D-.06)                                   # tub: a floor and four walls, so it is empty when it stands open
for s in S:
    B(DRAB,0,H/2+.02,s*(D/2-.025),W,H-.04,.05,.012)
    B(DRAB,s*(W/2-.025),H/2+.02,0,.05,H-.04,D-.1,.012)
    B(tar,s*.5,.022,0,.16,.044,D-.1)                         # skids
B(EDGE,0,H-.012,D/2-.004,W+.012,.03,.022);B(EDGE,0,H-.012,-D/2+.004,W+.012,.03,.022)
for s in S:B(EDGE,s*(W/2-.004),H-.012,0,.022,.03,D)
B(tar,0,.2,0,W-.12,.05,D-.12)                                     # foam with a long bed in it
for i in range(6):B(plum,-.5+i*.2,.232,0,.11,.02,D-.17)
B(ink,0,.238,0,1.04,.016,.16)
for x in (-.25,.25):B(DARK,x,.19,D/2+.006,.045,.2,.016)
for sx in S:
    for sz in S:corner(sx,sz,H/2+.02,.15,.034)
    path(iron,[(sx*(W/2+.012),.25,-.11),(sx*(W/2+.07),.225,-.1),(sx*(W/2+.07),.225,.1),(sx*(W/2+.012),.25,.11)],.017,n=4)
    B(iron,sx*(W/2+.008),.25,-.11,.02,.07,.06);B(iron,sx*(W/2+.008),.25,.11,.02,.07,.06)
    B(iron,sx*.4,.255,D/2+.012,.12,.1,.024,.014)                  # keepers of the latches
B(DARK,0,.17,D/2+.004,.36,.17,.012,.01)
digit('4',-.105,.115,D/2+.012);digit('0',-.02,.115,D/2+.012);digit('7',.105,.115,D/2+.012)
B(ivory,.045,.17,D/2+.012,.035,.017,.006)
B(amber,-.6,.17,D/2+.012,.05,.05,.006,0,pi/4)
part('lid',(0,H,-D/2))
B(DRAB,0,H+L*.45,0,W,L*.9,D,.035)
B(DARK,0,H+.004,0,W-.1,.012,D-.1)
B(EDGE,0,H+.016,0,W+.012,.026,D+.012)
for i in range(6):B(EDGE,-.45+i*.18,H+L*.93,0,.07,.034,D-.1,.012)  # ribs
for sx in S:
    for sz in S:corner(sx,sz,H+.075,.1,H+L*.91)
    B(iron,sx*.4,H+.06,D/2+.016,.1,.1,.022,.012)                  # latches
    B(silver,sx*.4,H-.015,D/2+.03,.06,.13,.016,.008)
    Y(iron,sx*.4,H+.005,-D/2-.01,.02,.14,n=6)
B(amber,0,H+.075,D/2+.006,.22,.03,.008)
B(ivory,.51,H+L*.915,.1,.1,.012,.16,0,yaw(.2))                    # an airline tag
path(ivory,[(.47,H+L*.92,.03),(.4,H+L*.95,-.04)],.006)
part()
save('case_stash')
