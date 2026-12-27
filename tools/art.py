"""Build standalone vector cutouts in bone space. Run from project root."""
from pathlib import Path
import json
out=Path('art')
out.mkdir(exist_ok=True)
ink='#241e34'
gold='url(#g)'
silk='url(#s)'
shell='url(#p)'
gem='url(#j)'
hair='url(#h)'
face='#ffebda'
def grad(k,colors,v=False):
    stops=''.join(f'<stop offset="{i/(len(colors)-1)}" stop-color="#{c}"/>' for i,c in enumerate(colors))
    return f'<linearGradient id="{k}" x2="{0 if v else 1}" y2="{1 if v else 0}">{stops}</linearGradient>'
def path(d,c='none',l=ink,w=2):
    return f'<path d="{d}" fill="{c}" stroke="{l}" stroke-width="{w}"/>'
def oval(x,y,r,c,l=ink,w=2,h=None):
    return f'<ellipse cx="{x}" cy="{y}" rx="{r}" ry="{h or r}" fill="{c}" stroke="{l}" stroke-width="{w}"/>'
def group(t,s):return f'<g transform="{t}">{s}</g>'
def both(s):return s+group('scale(-1 1)',s)
def star(x,y,r,c=gold):
    return group(f'translate({x} {y}) scale({r/10})',path('M0 -13 Q1 -2 9 0 Q1 2 0 13 Q-1 2 -9 0 Q-1 -2 0 -13',c,'none'))
def jewel(x,y,r):
    return oval(x,y,r,gold)+oval(x,y,r*.73,gem,ink,1.3)+star(x,y,r*.53,'#ffffff')
boxes={}
def save(name,box,s):
    x,y,w,h=box
    boxes[name]=box
    svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{w*2}" height="{h*2}" viewBox="{x} {y} {w} {h}"><defs>{defs}</defs><g stroke-linejoin="round" stroke-linecap="round">{s}</g></svg>'
    (out/f'{name}_{i}.svg').write_text(svg,encoding='utf8')
palettes=[
('fffdf2 f5e8d6 c9ccdf 858ba8','192039 394263 121b34','9b8c9c fffff4 f9f2e7 d8d6e1 978693','11315b 12849a 56f8e7','6de7d6'),
('fbcc97 c77754 973c38 381f36','32182a 773446 241629','5d3541 e2984b ffdd88 b9612e 552e2a','882336 f86939 ffe187','ffb34a'),
('958bcc 4e5089 292445 140f32','17172f 474084 14182e','272047 7461b0 b1a8ec 55478e 2d1d55','5b248e a361ff f1c5ff','c89dff')]
for i,colors in enumerate(palettes):
    h,s,p,j,a=colors
    defs=grad('g','794528 eac079 fff4b8 cd8d43 70412c'.split())+grad('h',h.split(),True)+grad('s',s.split())+grad('p',p.split())+grad('j',j.split(),True)
    # Face, fringe and ribbon are separate from the hair behind the shoulders.
    bow=path('M0 0 Q12 -25 37 -27 L31 -7 L39 10 Q20 16 0 5 L22 56 L7 49 L-1 61 L-9 1Z',silk)+path('M6 -1 L28 -17 M5 2 L27 5 M0 8 L13 43','none','#dfab66',2)+jewel(0,0,10)
    tail=[
        'M-16 0 Q13 -24 30 9 C54 54 -1 95 43 139 Q62 160 70 132 Q70 171 32 167 L47 177 C-24 168 -10 98 -21 73 C-27 54 -32 17 -16 0Z',
        'M-21 4 Q10 -22 32 10 Q56 32 24 61 L35 51 Q26 97 -15 90 Q-43 60 -21 4Z',
        'M-16 3 Q26 -24 36 38 C43 93 -4 169 48 214 Q27 213 8 191 L15 216 C-57 147 -3 83 -23 57Z'][i]
    strands=['M7 16 Q-12 133 31 155 M21 29 Q14 58 20 83','M12 11 Q29 37 7 68','M12 15 Q-9 146 7 175 M25 45 L19 99'][i]
    save('tail',(-44,-21,120,245),path(tail,hair)+path(strands,'none','#746583',1.4)+path('M-6 19 L-3 31 L4 17 L6 30 L15 16','#fff9e8','none'))
    cap=oval(0,-51,85,hair,ink,3,83)+both(path('M54 -88 Q90 -67 79 -19 Q72 13 88 22 Q74 25 64 11 L65 23 Q31 6 30 -18Z',hair))
    save('cap',(-95,-140,190,175),cap)
    save('bow',(-15,-32,60,100),bow)
    eye=path('M12 -37 Q27 -58 55 -44 Q54 -17 30 -18 Q13 -18 12 -37','#fffaf4','none')
    eye+=oval(34,-34,14,gem,ink,1.7,17)+oval(34,-37,6,ink,'none',0,10)+oval(27,-42,4.6,'#ffffff','none')+oval(40,-27,2,'white','none')+star(33,-23,3,'#fff7c8')
    eye+=path('M10 -35 Q23 -61 52 -49 L60 -52 L56 -46 L63 -47 L53 -38 Q29 -55 10 -35',ink,ink,1)+path('M16 -61 Q30 -70 46 -63 M26 -16 L39 -17','none','#744656',1.6)
    closed=path('M13 -31 Q36 -16 56 -37 L51 -30 L56 -31 Q34 -12 13 -31',ink)
    cheek=oval(47,-17,11,'#ffc2b8','none',0,4)+path('M42 -19 L40 -15 M48 -19 L46 -15 M54 -19 L52 -15','none','#e2918c',1.3)
    base=both(oval(67,-23,10,face,ink,2,13)+jewel(72,-9,6))+path('M-68 -56 Q-69 0 0 10 Q69 0 68 -56 L58 -96 L-57 -96Z',face,ink,2.5)+path('M-6 -6 Q0 -3 6 -6','none','#963f53',1.7)
    for blink,e in enumerate([eye,closed]):
        save('face'+str(blink),(-85,-110,170,130),base+both(cheek+e))
    bangs=path('M-75 -78 C-56 -149 51 -147 74 -83 Q89 -24 57 6 L59 -20 L47 -49 L46 -75 Q44 -60 35 -54 Q24 -59 18 -82 Q19 -52 -9 -40 L-4 -57 Q-26 -55 -39 -73 L-52 -53 Q-51 -7 -67 9 Q-63 -9 -72 -28 Q-83 -52 -75 -78Z',hair)
    bangs+=path('M-37 -99 Q-33 -72 -16 -63 M16 -110 Q10 -84 4 -73 M48 -100 L59 -73 M-61 -66 L-59 -46','none','#8f839e',1.4)
    bangs+=path('M-60 -87 Q-30 -109 12 -103 L-10 -99 L-5 -96 L-31 -94 L-29 -90 L-44 -90 L-49 -85Z','#fffcf1','none')
    tiara=path('M-65 -96 Q-35 -99 0 -114 Q35 -99 65 -96 Q29 -89 0 -104 Q-29 -89 -65 -96Z',gold,ink,1.2)+star(0,-112,16)+jewel(0,-110,7)
    save('fringe',(-90,-150,180,170),bangs+tiara+star(57,-64,13)+star(64,-77,6))
    # Torso pivots at waist. Metal collar and structured coat over a pleated skirt.
    save('neck',(-22,-45,44,58),path('M-14 -42 H14 L18 0 H-18Z',shell)+path('M-15 -26 H15 V-13 H-15Z',silk)+jewel(0,-18,6))
    corset=path('M-56 -85 L-21 -95 L0 -81 L21 -95 L56 -85 Q63 -57 36 -27 L32 2 L0 13 L-32 2 L-36 -27 Q-63 -57 -56 -85Z',silk,ink,3)
    corset+=both(path('M13 -92 L51 -87 L55 -62 L42 -42 L29 -39 L13 -54 L28 -68Z',shell)+path('M44 -79 L36 -63 L20 -54 L30 -27 L24 -9 M8 -40 L14 -19 L9 1','none','#e3b76d',2.6)+path('M17 -91 L39 -84 L19 -71 L6 -45 L0 -76Z',gold))
    corset+=path('M-32 -13 L0 -5 L32 -13 L35 1 L0 10 L-35 1Z',gold)+jewel(0,0,9)
    save('chest',(-70,-106,140,128),corset)
    skirt=path('M-36 -52 Q-39 -29 -77 9 Q-44 26 0 27 Q44 26 77 9 Q39 -29 36 -52Z',silk,ink,3)
    skirt+=both(path('M-34 -49 L-9 -41 L-24 17 L-63 7Z',shell)+path('M-33 -36 L-51 3 L-30 9 L-24 -15 M-64 11 L-27 20 L0 23','none','#daa358',2.3)+star(-39,-5,8))
    skirt+=path('M-21 -45 L21 -45 L14 14 L0 32 L-14 14Z',silk,'#f2c681',2)+star(0,7,11)
    save('hip',(-84,-60,168,102),skirt)
    save('core',(-29,-30,58,60),group('rotate(45)',path('M-15 -15 H15 V15 H-15Z',gold))+oval(0,0,18,silk,'#ffe294')+jewel(0,0,15)+both(star(21,0,6)))
    for name,length,r in [('upper',67,15),('lower',63,14),('thigh',90,21),('shin',86,17)]:
        wide=name in ['lower','shin']
        end=11 if wide else r-2
        body=path(f'M-{r-3} 0 H{r-3} Q{r+6} 16 {end} {length} H-{end} Q-{r+6} 16 -{r-3} 0Z',shell,ink,2.6)
        if wide:
            body+=path(f'M-{r} 11 L0 23 L{r} 11 L{end-1} {length-12} L0 {length-5} L-{end-1} {length-12}Z',silk if i!=0 else shell)
            body+=path(f'M-{r} 15 L0 26 L{r} 15 M0 26 V{length-16}','none','#d29955',2.3)
        if i==1:
            body+=both(path(f'M{r-3} 10 L{r+8} 3 L{r+4} 32 L{end} {length-10} L{end-3} 31Z',gold))
            body+=oval(0,31,8,silk)+jewel(0,31,6)
        elif i==2:
            body+=both(path(f'M{r-3} 12 L{r+7} 0 L{r} 31 L6 45Z',gem)+path(f'M7 27 L5 {length-12}','none',a,2))
            body+=star(0,31,10,a)
        else:
            body+=star(0,32,8)+star(0,32,4,silk)
        for y,b in [(6,r),(length-10,end+1)]:
            body+=path(f'M-{b} {y} q{b} 5 {2*b} 0 v6 q-{b} 5 -{2*b} 0Z',gold,ink,1.4)
        save(name,(-36,-10,72,length+22),body)
    save('hand',(-26,-8,52,56),path('M-9 1 L9 1 L15 14 L11 32 Q8 36 6 32 Q3 39 -1 34 Q-6 37 -9 30 L-14 17 L-16 23 Q-24 24 -19 11Z',shell)+path('M-5 32 L-7 21 M2 33 L0 22 M8 30 L7 22','none',ink,1.4)+star(0,13,7))
    save('foot',(-26,-12,63,50),path('M-14 -6 L12 -6 L19 6 Q35 11 30 26 Q8 33 -17 26 L-18 11Z',silk)+path('M-17 21 Q9 27 31 19 L31 26 Q11 35 -17 27Z',gold)+path('M-10 1 L11 -4 L26 12 L6 19 L-13 14Z',shell)+star(5,8,8,gold))
    for n,c in enumerate([shell,gold,gem]):
        disk=oval(0,0,14,c,ink,2.1)
        if n==0:disk+=oval(0,0,9,'none','#9f7256',1.4)+star(0,0,6,gold)
        if n==1:disk+=oval(0,0,10,silk)+jewel(0,0,6)+both(oval(12,0,1.2,ink,'none'))
        if n==2:disk+=oval(0,0,11,'none',a,2)+star(0,0,10,'white')
        save('joint'+str(n),(-17,-17,34,34),disk)
    sword=path('M-4 20 V-34 H4 V20Z',silk)+jewel(0,22,6)+path('M0 -185 L12 -146 L8 -36 H-8 L-12 -146Z',shell,ink,3)+path('M0 -177 L0 -40 L9 -145Z',a,'none')+path('M-35 -50 L0 -36 L35 -50 L24 -31 L0 -25 L-24 -31Z',gold)+jewel(0,-34,11)+star(0,-77,9)
    save('blade',(-38,-190,76,226),sword)
    save('staff',(-46,-184,92,268),path('M-5 -116 V70 L0 81 L5 70 V-116Z',gold)+oval(0,-135,32,silk,gold,5)+star(0,-135,34)+jewel(0,-135,19)+both(star(30,-166,11)))
    save('aura',(-90,-90,180,180),''.join(oval(0,0,r,a,'none').replace('<ellipse','<ellipse opacity=".048"') for r in range(88,10,-5)))
Path('rig.json').write_text(json.dumps(dict(head_scale=1.43,interface='humanoid_standard',boxes=boxes,
    slots=['head','torso','core','right_arm','left_arm','right_leg','left_leg'],
    materials=['porcelain','brass','arcane'],
    chains={'arm':dict(start=[55,-85],parts=['upper','lower','hand'],lengths=[67,63,35],bend=[0,145],radii=[17,14,10]),
            'leg':dict(start=[30,0],parts=['thigh','shin','foot'],lengths=[90,86,28],bend=[0,142],radii=[19,16,12])}),indent=2),encoding='utf8')

