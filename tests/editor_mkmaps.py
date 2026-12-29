import json,sys
class M:
    def __init__(s,name,theme,w,h,fr,sym=False):
        s.n=name;s.t=theme;s.w=w;s.h=h;s.f=fr;s.sym=sym;s.g=[['#' if x in(0,w-1) or y in(0,h-1) else '.' for x in range(w)] for y in range(h)];s.o=[];s.p=[]
    def r(s,c,x,y,w=1,h=1):
        for j in range(y,y+h):
            for i in range(x,x+w):
                s.g[j][i]=c
                if s.sym:s.g[s.h-1-j][s.w-1-i]=c
        return s
    def put(s,k,x,y,r=0):
        s.o.append([k,x,y,r])
        if s.sym:
            P={"mug":(2,2),"teapot":(3,3),"jar":(2,2),"can":(2,2),"lamp":(2,2),"duck":(2,2),"clock":(2,2),"radio":(3,2),"toaster":(3,2),"car":(4,2),"boot":(3,2),"dice":(1,1),"battery":(2,1),"tools":(4,2),"gift":(2,2),"bricks":(3,1)}
            d=P.get(k,(1,1)); d=(d[1],d[0]) if k in P and r%4 in(1,3) else d
            k2={'a':'b','b':'a'}.get(k,k); r2=(r+2)%4 if k in P else (r+4)%8
            q=[k2,s.w-x-d[0],s.h-y-d[1],r2]
            if q[:3]!=[k,x,y]: s.o.append(q)
        return s
    def save(s,f):
        rows=[''.join(r) for r in s.g]
        json.dump({"v":1,"name":s.n,"by":"Junk Jam","theme":s.t,"w":s.w,"h":s.h,"for":s.f,"rows":rows,"obj":s.o,"path":s.p},open("C:/vscprojects/wackelkontakt/maps/"+f+".json","w",encoding="utf8"),ensure_ascii=False,separators=(',',':'))
        if f in sys.argv[1:]: 
            g=[list(r) for r in rows]
            for k,x,y,r in s.o: g[y][x]=k[0].upper() if len(k)>1 else k
            print('\n'.join(''.join(r) for r in g))
# rot: 0=+z(down) 2=+x(right) 4=up 6=left  (yaw=rot*45deg, dir=(sin,cos))
m=M("Birthday Table","attic",44,24,["escort"],True)
for x,y in [(2,9),(2,11),(3,13),(2,15),(4,9)]: m.put('a',x,y,2)
m.r('#',1,7,4,1).r('#',1,17,4,1).r('#',7,8,1,3).r('#',7,14,1,4)
m.r('#',12,8,4,1).r('n',14,8).r('#',12,9,1,1).r('#',12,15,4,1).r('#',15,12,1,3).r('w',15,13)
m.r('c',8,3,2,1).r('C',14,2,1,2).r('=',12,4,1,1).r('#',20,1,1,3).r('n',20,3).r('c',24,3).r('o',9,14)
m.r('=',10,19,3,1).r('C',16,20,1,2).r('2',5,20,2,1).r('1',5,19,2,1).r('4',7,20,2,2).r('#',20,14,1,5).r('w',20,16)
m.put('gift',2,2).put('teapot',21,7).put('dice',7,5).put('duck',13,17)
m.put('h',14,10).put('h',8,21).put('h',18,2)
m.p=[[5,12],[10,12],[10,6],[18,6],[18,11],[21,11],[21,12],[25,12],[25,17],[33,17],[33,11],[38,11]]
m.save("geburtstag")
m=M("Shelf Express","shed",42,26,["escort"],True)
for x,y in [(2,3),(2,5),(4,3),(4,5),(2,7)]: m.put('a',x,y,1)
m.r('#',7,1,1,2).r('#',7,6,1,3).r('#',1,9,2,1).r('#',6,9,2,1).r('n',7,7)
m.r('#',12,7,5,1).r('n',14,7).r('#',12,8,1,3).r('#',16,8,1,4).r('w',16,9).r('#',7,13,1,5).r('w',7,15).r('#',8,17,5,1)
m.r('4',9,20,2,3).r('2',11,21,1,1).r('1',12,21,1,1).r('c',3,14,1,2).r('C',10,14).r('c',14,14,2,1).r('o',21,3)
m.r('#',24,1,1,3).r('c',28,5).r('C',18,1).r('=',12,2,1,1)
m.put('tools',2,20,0).put('can',13,19).put('battery',21,8,0).put('boot',26,8,0).put('h',14,10).put('h',5,24).put('h',26,2)
m.p=[[8,4],[19,4],[19,11],[20,11],[20,12],[21,12],[21,13],[21,14],[22,14],[22,21],[33,21]]
m.save("regal")
m=M("Sunday Breakfast","kitchen",32,26,["paintball","ladder"],True)
for x,y in [(2,2),(2,4),(4,2),(4,4),(6,2)]: m.put('a',x,y,1)
for x,y,r in [(28,3,6),(15,2,0),(2,14,2)]: m.put('f',x,y,r)
m.r('#',8,5,1,4).r('#',4,8,3,1).r('n',5,8).r('#',14,4,4,1).r('=',12,8,3,1).r('#',5,13,1,4).r('w',5,14).r('4',14,11,4,4).r('2',13,12,1,2).r('1',12,12,1,2)
m.r('^',9,12).r('c',20,3,2,1).r('C',11,2,1,1).r('c',9,16).r('O',20,8).r('o',3,18).r('2',24,6,2,2).r('1',23,6,1,2)
m.put('mug',9,19).put('toaster',24,10).put('jar',19,2+3).put('h',11,5).put('h',3,11)
m.save("fruehstueck")
