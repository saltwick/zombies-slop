"""School tray hardware, paper and two summoning cues."""
from bank import *

def build():
    add('trayOpen','mechanism',lambda:mix(latch(810),(.066,knock(270)),(.08,modal(.38,540,(1,1.42,2.67,3.2))),(.093,latch(1030))),gain=3)
    add('trayPage','mechanism',lambda:mix(noise(.15,1500,6500),(.103,latch(1130)),(.11,modal(.23,1410))),gain=1)
    add('trayBreak','mechanism',lambda:mix(knock(153),debris(.41,950,12),(.12,modal(.54,310,(1,1.61,2.34))),(.29,knock(200))),gain=4)
    add('cardMonitor','magic',lambda:mix(knock(226),(.056,latch(920)),(.09,.4*fm(.25,1370,1460,.21,1.7,1.8)),(.16,.3*noise(.23,900,2300))))
    add('cardFusion','magic',lambda:mix(.72*noise(.23,450,1350),fm(.38,165,710,1.3,1.61,1),(.17,pop(840)),(.19,modal(.69,760,(1,2.67,3.85)))))
