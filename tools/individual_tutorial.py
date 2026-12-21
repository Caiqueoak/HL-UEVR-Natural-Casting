"""Original multi-angle articulated diagrams for the PT-BR casting tutorial."""
from math import cos, sin, pi
from PIL import Image, ImageDraw

# Each path is in diagram-local pixels, not a literal physical target.
# S = side, R = rear, T = overhead. Wand angles are display projections.
PAGES = {
    12: ("Força", [
        ("Accio", "S", [(245,115),(155,115)], -15, -15, "Puxe em direção ao peito. Braço e palma relaxados."),
        ("Depulso", "S", [(155,115),(245,115)], -15, -15, "Empurre para frente. Braço dobrado ou estendido."),
        ("Descendo", "S", [(220,90),(220,184)], 0, 20, "Golpeie para baixo com o antebraço."),
        ("Flipendo", "S", [(153,120),(197,174),(240,145),(240,80)], 15,-65, "Faça uma concha: para baixo e depois para cima."),
    ]),
    13: ("Dano — movimentos naturais", [
        ("Diffindo", "R", [(98,115),(215,115),(276,115)], 0,0, "Corte horizontal para qualquer lado; aceite uma leve inclinação."),
        ("Expelliarmus", "R", [(165,182),(263,75)], -60,-60, "Corte diagonal para fora e para cima."),
        ("Confringo", "S", [(215,115),(215,115)], -65,0, "Estalo para frente com o pulso, quase sem mover a mão."),
        ("Basic Cast", "S", [(215,115),(215,115)], 0,65, "SEM BOTÕES: chicoteie o pulso para baixo, dentro da visão."),
    ]),
    14: ("Dano e controle", [
        ("Bombarda", "R", [(165,85),(270,185)], 0,30, "Golpe diagonal para fora e para baixo."),
        ("Incendio", "S", [(155,175),(250,80)], 0,-20, "Varra para frente e para cima, palma para CIMA."),
        ("Glacius", "S", [(155,80),(250,175)], 0,20, "Varra para frente e para baixo, palma para BAIXO."),
        ("Levioso", "S", [(210,183),(210,85)], 0,0, "Erga o antebraço. Palma relaxada."),
    ]),
    15: ("Controle e utilidade", [
        ("Arresto Momentum", "S", [(205,115),(205,115)], 0,-85, "Erga só a ponta e mantenha a varinha vertical por um instante."),
        ("Transformation", "S", [(155,115),(245,115)], 0,0, "Empurre para frente girando sobre o eixo da varinha.", "twist"),
        ("Wingardium Leviosa", "R", [(165,185),(270,185),(270,85)], 0,-60, "Varra para o lado e depois para cima, palma para cima."),
        ("Reparo", "R", [(215,77),(247,90),(260,125),(247,160),(215,173),(183,160),(170,125),(183,90),(215,77)], 0,0, "Faça um círculo vertical com a ponta para frente."),
    ]),
    16: ("Luz, percepção e invisibilidade", [
        ("Lumos", "S", [(150,20),(150,20)], -30,-30, "Mantenha a mão acima da cabeça e APERTE RT. Sem movimento extra.", "press"),
        ("Revelio", "T", [(224,97),(255,111),(268,140),(255,169),(224,183),(193,169),(180,140),(193,111),(224,97)], -90,-90, "Círculo horizontal com ponta para CIMA."),
        ("Bússola", "T", [(224,97),(255,111),(268,140),(255,169),(224,183),(193,169),(180,140),(193,111),(224,97)], 90,90, "Mesmo círculo, mas com ponta para BAIXO."),
        ("Disillusionment", "R", [(245,115),(113,110)], 0,0, "Traga a varinha através do peito, ponta voltada para si."),
    ]),
    17: ("Feitiços contextuais", [
        ("Alohomora", "S", [(215,115),(215,115)], 0,0, "Mire na fechadura e gire o pulso como uma chave.", "twist"),
        ("Cancelar", "S", [(175,42),(175,42)], 0,-60, "Com magia ativa, chicoteie a ponta para cima na altura dos olhos, como ao apagar uma vela."),
        ("Petrificus Totalus", "S", [(215,115),(215,115)], 0,0, "Mire no alvo furtivo e gire o pulso como se travasse o corpo.", "twist"),
        ("Conjuring", "S", [(149,180),(170,99),(245,75)], 0,-10, "Na Sala Precisa, erga e estenda, com palma para cima."),
    ]),
    18: ("Sala Precisa e criaturas", [
        ("Altering", "S", [(215,115),(215,115)], 0,0, "Na Sala Precisa, mire no objeto e gire o pulso.", "twist"),
        ("Evanesco", "R", [(165,82),(228,97),(270,150)], 0,30, "Na Sala Precisa, varra para fora e para baixo, palma para fora."),
        ("Beast Feed", "S", [(153,176),(195,192),(245,145)], 0,0, "Com RT, ofereça com a mão livre, palma para cima.", "off"),
        ("Beast Brush", "R", [(165,85),(245,135),(165,85),(245,135)], 0,0, "Com RT, escove duas vezes com a mão livre.", "off"),
    ]),
    19: ("Captura e defesa", [
        ("Nab-Sack", "S", [(245,160),(185,192),(145,135)], 0,0, "Em contexto de captura, faça uma concha para si, palma para dentro."),
        ("Protego", "S", [(155,170),(125,45)], 0,0, "SEM BOTÕES: eleve a mão livre à frente da testa.", "off"),
        ("Stupefy", "S", [(125,45),(125,45)], 0,0, "SEM BOTÕES: mantenha Protego para o contra-ataque.", "off"),
        ("Magia Antiga", "S", [(150,23),(230,175)], -90,45, "GRIP: erga a varinha, aperte o grip e golpeie para baixo."),
    ]),
    20: ("Magia Antiga e maldições", [
        ("Arremesso", "S", [(245,115),(145,115)], -35,-35, "GRIP: puxe para si com a ponta inclinada para cima."),
        ("Crucio", "R", [(240,110),(270,78),(240,110),(270,78)], 0,0, "DOIS GRIPS: sacuda as duas mãos, com reversão.", "shake"),
        ("Imperio", "T", [(240,70),(240,175)], -90,-90, "DOIS GRIPS: puxe as duas mãos para si.", "pull-both"),
        ("Avada Kedavra", "T", [(240,175),(240,70)], -90,-90, "DOIS GRIPS: puxe a mão livre e empurre a varinha.", "opposite"),
    ]),
}

BODY="#a5adb9"
GOLD="#eab308"
BLUE="#568bed"
GREEN="#22b991"
WAND="#d2ac73"

def figure(draw, origin, item):
    name,view,points,start_angle,end_angle,desc,*flags=item
    flag=flags[0] if flags else ""
    ox,oy=origin
    scale=0.91
    def at(p): return (ox+p[0]*scale,oy+p[1]*scale)
    def line(points,fill,width):
        draw.line([at(p) for p in points],fill=fill,width=max(1,int(width*scale)),joint="curve")
    def ellipse(box,fill,outline=None,width=1):
        draw.ellipse((*at(box[:2]),*at(box[2:])),fill=fill,outline=outline,width=width)
    def torso():
        if view=="T":
            ellipse((89,168,190,235), "#46596d")
            line([(91,181),(190,181)],BODY,24)
            ellipse((121,158,160,197),BODY)
            draw.polygon([at((134,159)),at((141,144)),at((148,159))],fill=BODY)
        elif view=="R":
            ellipse((114,19,158,63),BODY)
            line([(113,75),(160,75)],BODY,27)
            line([(136,75),(136,167)],"#748396",49)
            line([(122,164),(110,222)],BODY,16)
            line([(150,164),(162,222)],BODY,16)
        else:
            ellipse((70,19,114,63),BODY)
            draw.polygon([at((105,29)),at((125,40)),at((105,46))],fill=BODY)
            line([(92,62),(94,167)],"#748396",49)
            line([(79,164),(72,222)],BODY,16)
            line([(104,164),(119,222)],BODY,16)
    def arm(hand,color,free=False,wand=True,angle=0):
        if view=="T":
            shoulder=(91 if free else 190,181)
            elbow=((shoulder[0]+hand[0])/2+( -13 if free else 13),(shoulder[1]+hand[1])/2+10)
        elif view=="R":
            shoulder=(113 if free else 160,75)
            elbow=((shoulder[0]+hand[0])/2+(-15 if free else 15),(shoulder[1]+hand[1])/2+30)
        else:
            shoulder=(99,76)
            elbow=((shoulder[0]+hand[0])/2,(shoulder[1]+hand[1])/2+34)
        line([shoulder,elbow,hand],color,13)
        ellipse((hand[0]-8,hand[1]-8,hand[0]+8,hand[1]+8),color)
        if wand:
            a=angle*pi/180
            tip=(hand[0]+34*cos(a),hand[1]+34*sin(a))
            line([hand,tip],WAND if color==BLUE else color,5)
    def motion(path):
        if len(path)<2 or path[-2]==path[-1]: return
        line(path,GREEN,4)
        a,b=path[-2:]
        from math import atan2
        angle=atan2(b[1]-a[1],b[0]-a[0])
        draw.polygon([at(b),at((b[0]-12*cos(angle-.55),b[1]-12*sin(angle-.55))),
                      at((b[0]-12*cos(angle+.55),b[1]-12*sin(angle+.55)))],fill=GREEN)
    torso()
    off=flag=="off"
    if view=="R" and off:
        points=[(272-x,y) for x,y in points]
    start,end=points[0],points[-1]
    arm(start,"#82744d",off,not off,start_angle)
    arm(end,BLUE,off,not off,end_angle)
    if len(set(points))>1: motion(points)
    elif start_angle!=end_angle:
        angles=[(start_angle+(end_angle-start_angle)*i/10)*pi/180 for i in range(11)]
        motion([(start[0]+47*cos(a),start[1]+47*sin(a)) for a in angles])
    elif flag not in {"off","twist","press"}: ellipse((end[0]-18,end[1]-18,end[0]+18,end[1]+18),None,GREEN,3)
    if flag=="press":
        draw.rounded_rectangle((*at((176,9)),*at((223,39))),radius=6,fill="#956f12")
        draw.text(at((185,15)),"RT",fill="#ffffff")
    if flag.startswith("twist"):
        center=start if flag=="twist-start" else end
        motion([(center[0]+20*cos(i*pi/6),center[1]+17*sin(i*pi/6)) for i in range(13)])
    if flag in {"shake","pull-both","opposite"}:
        second=[(272-x,y) for x,y in points]
        if flag=="opposite": second=list(reversed(second))
        arm(second[0],"#82744d",True,False)
        arm(second[-1],BLUE,True,False)
        motion(second)

def render(folder, page_names, write, wrap, font, colors):
    bg,panel,line,text,muted=colors
    for number,(title,items) in PAGES.items():
        image=Image.new("RGB",(1440,960),bg)
        draw=ImageDraw.Draw(image)
        write(draw,(47,25),title,55,text,True)
        write(draw,(48,100),"Mire primeiro. Segure RT, faça o gesto e pause brevemente. Não solte RT entre feitiços.",27,muted)
        for i,item in enumerate(items):
            x,y=43+(i%2)*684,155+(i//2)*368
            draw.rounded_rectangle((x,y,x+670,y+352),radius=19,fill=panel,outline=line,width=2)
            write(draw,(x+20,y+12),item[0],34,text,True)
            figure(draw,(x+8,y+63),item)
            view={"S":"Vista lateral","R":"Vista traseira","T":"Vista superior"}[item[1]]
            write(draw,(x+20,y+291),view,22,muted)
            assert wrap(draw,(x+304,y+87),item[5],344,25)<=6,item[0]
            if item[1]=="T" and item[0] in {"Revelio","Bússola"}:
                write(draw,(x+304,y+280),"Ponta "+("↑ para cima" if item[0]=="Revelio" else "↓ para baixo"),22,GREEN,True)
        write(draw,(47,906),"Ocre: início   •   Azul: fim   •   Verde: movimento   |   Gestos compactos; não force o braço.",24,muted)
        image.save(folder/page_names[number],optimize=True)
