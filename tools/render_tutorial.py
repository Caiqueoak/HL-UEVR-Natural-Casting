"""Render the original PT-BR tutorial using Pillow and Windows Segoe UI fonts."""
from functools import lru_cache
from pathlib import Path
import os
from PIL import Image, ImageDraw, ImageFont
from math import atan2, cos, sin, pi, hypot

from build_profile import TUTORIAL_PAGE_NAMES
import individual_tutorial

ROOT = Path(__file__).resolve().parents[1] / "data/tutorial"
WIDTH, HEIGHT = 1440, 960
BG, PANEL, INSET = "#101926", "#1a2838", "#152231"
LINE, TEXT, MUTED = "#38516a", "#f2f5fa", "#b9cadd"
MOTION, START, END = "#ffd078", "#829bb5", "#83e2d8"
FONT = Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts"


@lru_cache
def font(size, bold=False):
    return ImageFont.truetype(str(FONT / ("segoeuib.ttf" if bold else "segoeui.ttf")), size)

def write(draw, xy, value, size=30, fill=TEXT, bold=False, anchor=None):
    draw.text(xy, value, fill=fill, font=font(size,bold), anchor=anchor)

def arrow(draw, points, color=MOTION, width=9, head=22):
    draw.line(points, fill=color, width=width, joint="curve")
    a,b = points[-2:]
    angle = atan2(b[1]-a[1],b[0]-a[0])
    draw.polygon([b,(b[0]-head*cos(angle-0.55),b[1]-head*sin(angle-0.55)),
                    (b[0]-head*cos(angle+0.55),b[1]-head*sin(angle+0.55))],fill=color)

def dashed(draw, start, end):
    dist = hypot(end[0]-start[0],end[1]-start[1])
    for i in range(0,int(dist),14):
        a,b=i/dist,min(i+7,dist)/dist
        draw.line([(start[0]+(end[0]-start[0])*t,start[1]+(end[1]-start[1])*t) for t in (a,b)],
                  fill=START,width=4)

def controller(draw, center, color, angle=0, ghost=False):
    x,y=center
    # A tracked controller with an aim tip and the grip beneath it.
    def at(u,v):
        return (x+u*cos(angle)-v*sin(angle),y+u*sin(angle)+v*cos(angle))
    shape = [at(-21,-10),at(16,-10),at(22,-4),at(22,7),at(6,10),at(-2,25),at(-13,25),at(-16,9),at(-22,5)]
    draw.polygon(shape,fill=INSET if ghost else color)
    draw.line(shape+shape[:1],fill=color,width=3,joint="curve")
    dot = at(10,-1)
    draw.ellipse((dot[0]-3,dot[1]-3,dot[0]+3,dot[1]+3),fill=color if ghost else INSET)

def player(draw, root, front=False):
    x,y=root
    draw.ellipse((x-24,y-24,x+24,y+24),fill="#344a61",outline="#607c95",width=3)
    if front:
        draw.rounded_rectangle((x-27,y-9,x+27,y+5),radius=4, fill=START)
        draw.line((x,y+24,x,y+53),fill="#5b748d",width=6)
        draw.line((x-50,y+57,x+50,y+57),fill="#5b748d",width=7)
    else:
        draw.rounded_rectangle((x+5,y-9,x+29,y+5),radius=4, fill=START)
        draw.line((x,y+24,x-4,y+78),fill="#5b748d",width=7)

def path(draw,start,end,heading=0,initial=None):
    if start != end:
        vx,vy=end[0]-start[0],end[1]-start[1]
        length=hypot(vx,vy)
        ux,uy=vx/length,vy/length
        if length >= 70:
            arrow(draw,[(start[0]+25*ux,start[1]+25*uy),(end[0]-23*ux,end[1]-23*uy)])
        else:
            offset = (27*uy,-27*ux)
            shifted = [(x+offset[0],y+offset[1]) for x,y in (start,end)]
            arrow(draw,shifted,width=6,head=16)
    controller(draw,start,START,heading if initial is None else initial,True)
    controller(draw,end,END,heading)

FEATURE_KINDS = {
    "menu", "status", "hands", "inject", "adjust", "report", "mute", "walk", "dodge",
    "wheel", "mountwheel", "toss", "pickup", "holster", "ladder", "flight", "boat",
    "map", "ear", "voice", "compass_voice", "wand_voice", "cinema",
}


def diagram(draw, area, kind):
    if kind in FEATURE_KINDS:
        feature(draw, area, kind)
        return
    lx,ty,rx,by=area
    mid=(lx+rx)//2
    def dx(x,y): return lx+x,ty+y
    w=rx-lx
    if kind in {"set","sky","floor"}:
        if kind=="set":
            cx,cy=mid,ty+78
            directions=[((cx,cy-31),(cx,cy-61),"1",cx+16,cy-74),
                        ((cx+28,cy),(cx+118,cy),"2",cx+143,cy),
                        ((cx,cy+27),(cx,cy+63),"3",cx+18,cy+69),
                        ((cx-29,cy),(cx-116,cy),"4",cx-144,cy)]
            for a,b,n,x,y in directions:
                arrow(draw,[a,b],width=7,head=18)
                write(draw,(x,y),n,25,MOTION,True,"mm")
            draw.ellipse((cx-24,cy-24,cx+24,cy+24),outline=END,width=5)
            draw.ellipse((cx-10,cy-10,cx+10,cy+10),fill=END)
            write(draw,(lx+15,by-29),"Analógico esquerdo",21,MUTED)
        else:
            cx,cy=mid-38,ty+85
            arrow(draw,[(cx-96,cy),(cx+96,cy)],width=7,head=22)
            controller(draw,(cx,cy-23),END,-pi/2 if kind=="sky" else pi/2)
            write(draw,(cx+165,cy-14),"PONTA",21,MUTED,True,"mm")
            write(draw,(cx+165,cy+13),"PARA CIMA" if kind=="sky" else "PARA BAIXO",20,END,True,"mm")
            write(draw,(lx+15,by-28),"Trajeto visto de cima",21,MUTED)
        return

    if kind in {"swipe","block","chest_heal","chest_gadget","shake","imperio","avada","hip"}:
        player(draw,dx(115,47),True)
        write(draw,(lx+15,by-30),"Vista de frente" if kind in {"block","heal","shake"} else "Eixos em relação a você",20,MUTED)
        if kind=="swipe":
            path(draw,dx(238,83),dx(w-73,83))
            write(draw,dx(w-112,25),"DIREITA",20,MOTION,True)
        elif kind=="block":
            path(draw,dx(63,108),dx(104,34),-0.15)
            write(draw,dx(180,51),"MÃO LIVRE",24,END,True)
            write(draw,dx(180,84),"Pare à frente da testa",22,MUTED)
        elif kind in {"chest_heal","chest_gadget"}:
            side = -1 if kind=="chest_heal" else 1
            target = dx(115+side*42,107)
            draw.ellipse((target[0]-13,target[1]-13,target[0]+13,target[1]+13),
                         outline=MOTION,width=3)
            path(draw,dx(195,125),target,-0.50)
            write(draw,dx(278,65),"PEITO ESQUERDO" if side < 0 else "PEITO DIREITO",23,END,True)
        elif kind=="hip":
            path(draw,dx(260,79),dx(159,125),0.4)
            write(draw,dx(278,63),"QUADRIL DA VARINHA",23,END,True)
        else:
            left, right = lx+w//2, lx+w*4//5
            write(draw,(left,ty+20),"MÃO LIVRE",21,TEXT,True,"mm")
            write(draw,(right,ty+20),"VARINHA",21,TEXT,True,"mm")
            if kind=="shake":
                for xx in (left,right):
                    controller(draw,(xx,ty+94),END,-pi/2)
                    arrow(draw,[(xx-40,ty+133),(xx-40,ty+57)],width=6,head=17)
                    arrow(draw,[(xx+38,ty+57),(xx+38,ty+133)],width=6,head=17)
            else:
                for xx,thrust in ((left,False),(right,kind=="avada")):
                    path(draw,(xx,ty+126 if thrust else ty+49),(xx,ty+49 if thrust else ty+126),-pi/2)
                write(draw,(lx+200,ty+34),"FRENTE ↑",20,MOTION,True)
            return
        return

    # The profile silhouette faces right. The vertical axis is height.
    player(draw, dx(83,51))
    write(draw,dx(w-120,14),"FRENTE →",20,MUTED,True)
    write(draw,(lx+15,by-29),"Vista lateral",20,MUTED)
    layouts={
        "push": ((211,46),(301,115),-0.60,-0.60),
        "thrust": ((165,90),(w-100,90),0.0,0.0),
        "slot3_up": ((245,124),(245,55),0.0,0.0),
        "pull": ((313,112),(223,49),-0.66,-0.55),
        "swing": ((w-285,45),(w-215,122),0.55,-0.15),
        "lumos": ((200,121),(w-244,34),-1.40,-0.10),
        "cancel": ((275,113),(287,74),-0.95,0.0),
        "throw": ((319,111),(227,51),-0.66,-0.55),
        "smash": ((w-236,37),(w-194,124),0.63,-0.65),
        "drink": ((w-132,136),(137,75),-0.62,-0.13),
    }
    if kind=="basic_flick":
        center=dx(255,96)
        controller(draw,center,START,-0.25,True)
        controller(draw,center,END,0.60)
        points=[(center[0]+61*cos(a),center[1]+61*sin(a)) for a in (-0.25,0,0.25,0.50,0.75)]
        arrow(draw,points,width=6,head=16)
        write(draw,dx(340,70),"PULSO PARA BAIXO",21,MOTION,True)
        write(draw,dx(340,104),"BRAÇO RELAXADO",19,END,True)
        return
    start,end,heading,initial=layouts[kind]
    path(draw,dx(*start),dx(*end),heading,initial)
    if kind == "cancel":
        write(draw,dx(334,75),"PULSO PARA CIMA",21,MOTION,True)
        write(draw,dx(334,103),"PALMA DE LADO",19,END,True)
    if kind in {"push","pull","throw"}:
        cx,cy=dx(w-120,95)
        # Palm orientation cue independent of the controller's aim direction.
        thumb_side = 1 if kind=="push" else -1
        def palm_point(u,v):
            return cx+u*thumb_side,cy+v
        shape = [(u,v) for u,v in [
            (-13,17),(-17,8),(-21,-3),(-21,-9),(-17,-10),(-12,-4),
            (-12,-21),(-8,-23),(-5,-21),(-5,-31),(-1,-33),(3,-30),
            (3,-25),(7,-28),(11,-25),(11,-17),(15,-20),(19,-17),(19,6),(13,17),
        ]]
        draw.polygon([palm_point(u,v) for u,v in shape],fill=END)
        write(draw,(cx,cy+40),"PALMA À FRENTE" if kind=="push" else "PALMA PARA VOCÊ",19,END,True,"mm")

def wrap(draw, xy, value, width, fs=26):
    x,y=xy
    lines=[]
    current=""
    for word in value.split():
        combined=f"{current} {word}".strip()
        if current and draw.textlength(combined,font=font(fs))>width:
            lines.append(current)
            current=word
        else:
            current=combined
    if current:
        lines.append(current)
    for n,line in enumerate(lines):
        write(draw,(x,y+n*35),line,fs,MUTED)
    return len(lines)

def card(draw, box, item):
    x,y,r,b=box
    title,modifier,kind,desc=item
    draw.rounded_rectangle(box,radius=20,fill=PANEL,outline=LINE,width=2)
    write(draw,(x+23,y+13),title,36,TEXT,True)
    write(draw,(x+24,y+59),modifier,22,END,True)
    area=(x+16,y+97,r-16,y+258)
    draw.rounded_rectangle(area,radius=12,fill=INSET)
    diagram(draw,area,kind)
    assert wrap(draw,(x+24,y+272),desc,r-x-47) <= 2, title


def feature(draw, area, kind):
    lx,ty,rx,by = area
    cx,cy = (lx+rx)//2, (ty+by)//2
    def absolute(x,y):
        return cx+x,cy+y
    def line(points, color=MOTION, width=7):
        draw.line([absolute(x,y) for x,y in points],fill=color,width=width,joint="curve")
    def box(x0,y0,x1,y1,rest=0):
        draw.rounded_rectangle((*absolute(x0,y0),*absolute(x1,y1)),radius=rest,outline=END,width=6)
    def circle(x,y,r,color=END,width=6):
        draw.ellipse((*absolute(x-r,y-r),*absolute(x+r,y+r)),outline=color,width=width)
    def move(*points):
        arrow(draw,[absolute(x,y) for x,y in points],width=7)
    def label(txt,x,y):
        write(draw,absolute(x,y),txt,22,MUTED,True,"mm")

    if kind=="cinema":
        box(-140,-50,-8,35,8)
        label("2D",-74,54)
        line([(34,-35),(149,-56),(149,34),(34,50),(34,-35)],END,6)
        line([(34,-35),(19,-47),(134,-66),(149,-56)],MUTED,4)
        label("3D",92,61)
    elif kind in {"menu","status","hands","inject","adjust","report","mute"}:
        box(-80,-50,80,47,10)
        line([(-80,-26),(80,-26)],END,5)
        if kind=="menu":
            for i,w in enumerate((66,86,48)):
                y=i*21-9
                line([(-55,y),(-55+w,y)], MUTED,5)
            move((106,43),(55,10))
        elif kind=="status":
            line([(-55,31),(-29,0),(-10,15),(10,-12),(33,7),(59,-12)])
            label("FPS",113,0)
        elif kind=="hands":
            controller(draw,absolute(-35,11),END,-0.15)
            controller(draw,absolute(35,11),END,-0.15)
            label("IK",123,0)
        elif kind=="inject":
            move((-44,12),(45,12))
            label("UEVR",146,8)
        elif kind=="adjust":
            for off,position in ((-9,-16),(15,30),(36,0)):
                line([(-57,off),(57,off)],MUTED,4)
                circle(position,off,6,MOTION,4)
        elif kind=="report":
            for i in range(3):
                y=i*20-10
                line([(-53,y),(-40,y)],MOTION,5)
                line([(-29,y),(52,y)],MUTED,5)
        else:
            line([(-38,20),(-12,20),(12,36),(12,-11),(-12,4),(-38,4),(-38,20)],END,5)
            line([(31,-6),(62,30)],MOTION,5)
            line([(31,30),(62,-6)],MOTION,5)
    elif kind in {"walk","dodge"}:
        circle(-50,0,30)
        circle(-50,0,7,MUTED,4)
        move((-6,0),(77,0))
        label("ANALÓGICO" if kind=="walk" else "PULO / ESQUIVA",106,39)
        if kind=="dodge":
            move((-50,40),(-50,67))
            move((-50,-40),(-50,-67))
    elif kind in {"wheel","mountwheel"}:
        circle(0,0,56,LINE,5)
        for angle in [i*pi/3 for i in range(6)]:
            circle(round(56*cos(angle)),round(56*sin(angle)),9,END,5)
        controller(draw,absolute(0,-2),END,-pi/3)
        label("1 TOQUE" if kind=="wheel" else "2 TOQUES",151,0)
    elif kind in {"toss","pickup","holster","ladder","flight"}:
        if kind=="toss":
            controller(draw,absolute(-105,31),START,-0.2,True)
            move((-72,15),(-36,-10),(11,-23),(92,-29))
            circle(114,-29,12,END)
        elif kind=="pickup":
            box(-122,-30,-71,21,7)
            move((-58,-6),(32,-6))
            controller(draw,absolute(70,-9),END)
            label("OBJETO", -96,46)
        elif kind=="holster":
            player(draw,absolute(-62,-38))
            box(-20,13,64,72,15)
            controller(draw,absolute(20,41),END,0.35)
            label("GRIP",129,22)
            label("CINTURA",129,48)
        elif kind=="ladder":
            line([(-62,-62),(-62,62)],END)
            line([(42,-62),(42,62)],END)
            for y in (-51,-20,11,42):
                line([(-62,y),(42,y)],END,6)
            controller(draw,absolute(-13,-28),MOTION)
            move((84,40),(84,-45))
        else:
            line([(-80,24),(71,-25)],END,11)
            controller(draw,absolute(-17,2),END,-0.3)
            move((95,30),(136,-34))
            move((-109,-37),(-148,26))
    elif kind=="boat":
        line([(-100,-8),(-65,33),(61,33),(104,-8),(-100,-8)],END,7)
        line([(5,-55),(5,8)],END,6)
        line([(5,-55),(54,-15),(5,-15)],MOTION,5)
        for x in (-106,-38,30,98):
            line([(x,50),(x+16,57),(x+35,50)],MUTED,4)
    elif kind in {"map","ear"}:
        player(draw,absolute(-31,-26),True)
        controller(draw,absolute(-84,-19),END,0)
        if kind=="map":
            line([(40,-39),(83,-49),(130,-31),(130,31),(83,15),(40,31),(40,-39)],END)
            line([(83,-47),(83,15)],END,4)
        else:
            box(45,-38,128,37,7)
            for y in (-13,8,26):
                line([(63,y),(110,y)],MUTED,4)
    elif kind in {"voice","compass_voice","wand_voice"}:
        if kind=="voice":
            box(-30,-60,30,15,20)
            line([(-51,-8),(-46,28),(-24,43),(24,43),(46,28),(51,-8)],MOTION,6)
            line([(0,43),(0,66)],END,5)
        elif kind=="compass_voice":
            circle(0,-1,55)
            move((-25,23),(28,-29))
        else:
            controller(draw,absolute(0,25),END,-pi/4)
            line([(-1,-58),(-1,-26)])
            line([(-16,-42),(15,-42)])
            line([(56,-38),(72,-19)],END,5)


GESTURE_PAGES={
 "2.png": ("Feitiços equipados","Mantenha a mão na altura do peito, abaixo dos olhos. Incline a ponta conforme o feitiço.",
           "Mais gestos nas páginas 5, 10 e 12–14.", [
    ("Slot 1 · esquerda","SEGURE O GATILHO DA VARINHA","swipe","Deslize a mão para a direita, mantendo a distância do corpo."),
    ("Slot 2 · topo","SEGURE O GATILHO DA VARINHA","push","Com a ponta inclinada para cima e a palma à frente, empurre em diagonal para baixo."),
    ("Slot 3 · direita","SEGURE O GATILHO DA VARINHA","thrust","Faça uma estocada rápida e reta para a frente, sem apontar a varinha para baixo."),
    ("Slot 4 · base","SEGURE O GATILHO DA VARINHA","pull","Incline a ponta para cima e puxe rápido, com a palma voltada para você."),
 ]),
 "3.png": ("Varinha e defesa","Ataque com a mão na altura do peito. Para bloquear, use a mão livre à altura da testa.",
           "Estes movimentos usam o modo All-in-One (Slots).", [
    ("Ataque básico","SEM GATILHO NEM GRIP","basic_flick","Sem RT, vire rapidamente a ponta para baixo com o pulso. Não precisa balançar o braço."),
    ("Sacar a varinha","GRIP PERTO DA CINTURA","holster","Aproxime a mão da varinha da cintura e aperte o grip. Não precisa apontar para baixo."),
    ("Lumos","SEGURE O GATILHO","lumos","Segure o gatilho e eleve a mão 20 cm acima dos olhos. A luz ativa ao chegar à altura."),
    ("Protego","SEM BOTÃO","block","Fique com a mão à frente da testa. Sustente a pose para Stupefy quando disponível."),
 ]),
 "10.png": ("Poções e controles","Use o grip para segurar ou apertar com o dedo médio.",
            "Inventário  •  grip esquerdo junto à orelha     Pulo  •  analógico direito para frente     Esquiva  •  direito para trás e esquerdo na direção", [
    ("Pegar Wiggenweld","GRIP ESQUERDO","chest_heal","Com a mão esquerda, aperte o grip perto do peito esquerdo para pegar a poção de cura."),
    ("Beber uma poção","MANTENHA O GRIP ESQUERDO","drink","Com o frasco na mão esquerda, leve-o à boca sem soltar o grip."),
 ]),
 "12.png": ("Exploração e conjuntos","Modo All-in-One: mova a varinha na altura do peito. Use LT e o analógico para trocar conjuntos.",
            "Para o flick de cancelamento original, selecione o modo HL_UEVR Glyph (página 12).", [
    ("Revelio","SEGURE O GATILHO DA VARINHA","sky","Faça um movimento horizontal com a ponta da varinha para cima."),
    ("Bússola mágica","SEGURE O GATILHO DA VARINHA","floor","Faça um movimento horizontal com a ponta da varinha para baixo."),
    ("Trocar o conjunto de feitiços","SEGURE LT + ANALÓGICO ESQUERDO","set","Mova o analógico para cima (1), direita (2), baixo (3) ou esquerda (4)."),
    ("Modo glifo","HL_UEVR GLYPH","adjust","Troque Casting Mode no overlay para usar o desenho de glifos e o flick original."),
 ]),
 "13.png": ("Magia antiga","Comece o arremesso com a mão no peito. Para Magia Antiga, levante a mão acima da cabeça.",
            "A ação exige um objeto disponível para arremessar ou carga de Magia Antiga, conforme o feitiço.", [
    ("Arremesso de Magia Antiga","SEGURE O GRIP DA VARINHA","throw","Com a palma voltada para você e a ponta inclinada para cima, puxe a mão rápido."),
    ("Magia Antiga","SEGURE O GRIP DA VARINHA","smash","Erga a varinha acima da cabeça. Em até dois segundos, segure o grip e bata para baixo."),
 ]),
 "14.png": ("Maldições imperdoáveis","Use as duas mãos na altura do peito. As maldições precisam estar desbloqueadas.",
            "Combine os dois movimentos de Imperio ou Avada Kedavra em até um segundo.", [
    ("Crucio","SEGURE OS DOIS GRIPS","shake","Sacuda as duas mãos juntas, indo e voltando. Evite puxar ou empurrar em linha reta."),
    ("Imperio","SEGURE OS DOIS GRIPS","imperio","Puxe as duas mãos para trás juntas."),
    ("Avada Kedavra","SEGURE OS DOIS GRIPS","avada","Puxe a mão livre para trás e empurre a mão da varinha para a frente."),
 ]),
}


def revised(page, footer=None):
    title, subtitle, old_footer, items = GESTURE_PAGES[page]
    return title, subtitle, footer or old_footer, items


potions = list(GESTURE_PAGES["10.png"][3])
potions += [
    ("Pegar o item selecionado","GRIP ESQUERDO","chest_gadget","Aperte o grip perto do peito direito com a mão esquerda para pegar o item selecionado."),
    ("Arremessar uma planta","MÃO ESQUERDA","toss","Pegue uma planta, jogue a mão para a frente e solte o grip durante o movimento."),
]
guide = {
    1: ("Começar e navegar","Use os controles do Quest. O cursor do mod ajuda a navegar pelas telas do jogo.",
        "Abra o overlay do UEVR com Insert ou clicando os dois analógicos.", [
        ("Entrar no jogo","UEVR DELUXE","inject","Abra o jogo, espere o carregamento e use Inject into running game no Deluxe."),
        ("Mover e mirar","ANALÓGICOS","walk","Ande com o esquerdo. Mire no inimigo e clique R3; mova o direito para trocar."),
        ("Pular e esquivar","ANALÓGICO DIREITO","dodge","Empurre para a frente para pular. Puxe para trás e indique a direção com o esquerdo para esquivar."),
        ("Menus do jogo","CURSOR COM O CONTROLE","menu","Equipe feitiços e roupas nos menus. Use o Guia de Campo para mapa, missões e talentos."),
    ]),
    2: revised("3.png"),
    3: revised("2.png","All-in-One (Slots): os quatro gestos acionam as teclas 1–4 do jogo."),
    4: revised("12.png"),
    5: ("Poções e roda 3D","Escolha a roda 3D em Potion Wheel. Ative Left Grip Creates Selected Gadget in Hand para sair com o item na mão.",
        "Toque o gatilho esquerdo com a mão estendida para abrir a roda 3D e escolher um item.", potions),
    6: ("Explorar e interagir","Com a opção Physical Item Grab ativa, a mão esquerda pode pegar objetos quando aparece a indicação.",
        "A coleta e a escalada dependem dos objetos, apoios e interações disponíveis.", [
        ("Pegar ou guardar","GRIP ESQUERDO","pickup","Aperte perto do item indicado. Solte para largar ou solte junto à orelha esquerda para coletar."),
        ("Escalar","GRIPS NOS DEGRAUS","ladder","Entre na escada, agarre um degrau e puxe com a mão. Alterne as mãos para subir."),
        ("Guardar a varinha","GRIP PERTO DA CINTURA","holster","Aperte e solte o grip com a mão perto da cintura para guardar. Aponte como preferir."),
        ("Abrir mapa ou menu","CONTROLE ESQUERDO NA ORELHA","map","Puxe o gatilho junto à orelha para o mapa. Aperte o grip com a mão vazia para abrir o menu."),
    ]),
    7: ("Montarias e barco","A roda usa o gatilho esquerdo. As montarias precisam estar disponíveis no seu save.",
        "Os controles físicos das montarias podem ser ativados em Hogwarts Legacy Config.", [
        ("Roda de montarias","DOIS TOQUES NO GATILHO ESQUERDO","mountwheel","Abra a roda com dois toques. Agarre com grip uma montaria disponível para montar."),
        ("Vassoura e hipogrifo","CONTROLE FÍSICO","flight","Agarre os pontos de apoio. Incline as mãos para subir, descer ou virar, conforme a montaria."),
        ("Graphorn","CONTROLE FÍSICO","flight","Agarre os apoios e use os controles de direção em terra."),
        ("Barco","VOZ E BOTÃO X","boat","Diga Navigato perto da água para chamar o barco. Use X para assumir ou soltar o controle."),
    ]),
    8: revised("13.png"),
    9: revised("14.png"),
    10: ("Feitiços por voz","Ative a detecção de voz em Hogwarts Legacy Config e fale o nome do feitiço.",
         "Aponte para o feitiço no menu do jogo para consultar a palavra usada pelo perfil.", [
        ("Reconhecimento de voz","VOSK ORIGINAL","voice","Pronuncie o nome, como Revelio. Use Spell Voice Detection e Check Level para testar o microfone."),
        ("Palavras especiais","ALGUNS EXEMPLOS","compass_voice","Viaspecto abre a bússola. Navigato chama o barco. Upbroom chama a vassoura."),
        ("Mais comandos","FEITIÇOS E MONTARIAS","wand_voice","Oppugno arremessa e Tormentum usa Magia Antiga. Uphippogriff e Upgraphorn chamam as montarias."),
        ("Fala do personagem","COMANDO DE VOZ OU GESTO","mute","O perfil silencia a fala do personagem ao usar a voz e permite a fala normal ao lançar por gesto."),
    ]),
    11: ("Ajustes e diagnóstico","No overlay do UEVR, abra a aba Hogwarts Legacy Config.",
         "Teste em pé, a pé e com a varinha sacada. Os gestos ainda precisam de validação no Quest.", [
        ("Escolher o modo","CASTING MODE","adjust","Natural Spellcasting: gestos (13-21). All-in-One: slots. Glyph: desenho."),
        ("Mãos, IK e HUD","VISUAL","hands","Escolha mãos ou braços com IK. Enable Hand Placement permite levar indicadores às mãos."),
        ("Feitiço em recarga","FEEDBACK VISUAL E TÁTIL","report","Os feitiços respeitam a recarga. Quando identificada, a recarga gera duas vibrações e ícone vermelho."),
        ("Modos de cutscene","CUTSCENE MODE","cinema","Escolha cinema 2D, cinema 3D, VR com profundidade reduzida ou VR nativo."),
    ]),
    12: ("Glifos do HL_UEVR","Selecione HL_UEVR Glyph em Casting Mode. A detecção original de glifos precisa estar ativa.",
         "Consulte o símbolo de cada feitiço no menu de feitiços do jogo.", [
        ("Desenhar o glifo","SEGURE LT E DESENHE COM A VARINHA","adjust","Segure o gatilho esquerdo, desenhe o símbolo com a mão da varinha e solte LT para reconhecer."),
        ("Ver o resultado","ÍCONE NA MÃO","status","O ícone aparece após o reconhecimento. O feitiço precisa estar aprendido; não precisa estar equipado."),
        ("Repetir o feitiço","FLICK ORIGINAL PARA BAIXO","swing","Dê uma chicotada de pulso para baixo para repetir o feitiço ativo."),
        ("Cancelar feitiço contínuo","FLICK ORIGINAL PARA CIMA","cancel","Vire o pulso rapidamente para cima para cancelar Lumos, Accio ou Wingardium ativos."),
    ]),
}


def save_page(number, page):
    title,subtitle,footer,items=page
    image=Image.new("RGB",(WIDTH,HEIGHT),BG)
    draw=ImageDraw.Draw(image)
    draw.rectangle((44,36,51,107),fill=MOTION)
    write(draw,(74,30),title,58,TEXT,True)
    assert wrap(draw,(74,105),subtitle,1300,25) == 1, title
    draw.line([(42,155),(1398,155)],fill=LINE,width=2)
    write(draw,(43,894),footer,22,MUTED)
    if any(item[2] not in FEATURE_KINDS for item in items):
        draw.ellipse((43,931,55,943),outline=START,width=2)
        write(draw,(64,922),"Início",22,START)
        arrow(draw,[(164,937),(209,937)],width=4,head=10)
        write(draw,(224,922),"Movimento",22,MOTION)
        draw.ellipse((392,931,404,943),fill=END)
        write(draw,(415,922),"Fim",22,END)
    for index,item in enumerate(items):
        y=173+(index//2)*359
        x=43+(index%2)*684
        if index==2 and len(items)==3:
            x,right=43,1397
        else:
            right=x+670
        if len(items)==2:
            y=287
        card(draw,(x,y,right,y+350),item)
    image.save(ROOT/TUTORIAL_PAGE_NAMES[number],optimize=True)


def save_intro():
    image=Image.new("RGB",(WIDTH,HEIGHT),BG)
    draw=ImageDraw.Draw(image)
    draw.rectangle((50,53,57,210),fill=MOTION)
    write(draw,(87,44),"Guia de Hogwarts em VR",73,TEXT,True)
    write(draw,(90,143),"Gestos, controles e atalhos do Natural Casting.",37,MUTED)
    write(draw,(90,217),"Pressione A para começar.",35,END,True)
    for i,(range_,heading,desc) in enumerate([
        ("1–2","Controles e defesa","Andar, abrir os menus, lançar e bloquear."),
        ("3–4","Feitiços e conjuntos","Equipar, trocar e lançar com a varinha."),
        ("5–6","Poções e exploração","Roda 3D, coleta, escalada e atalhos."),
        ("7","Montarias e barco","Vassoura, hipogrifo, Graphorn e barco."),
        ("8–12","Magia e voz","Magia Antiga, maldições, voz, ajustes e glifos."),
        ("13–21","Feitiços individuais","Pressione X para ir direto aos gestos."),
    ]):
        x=53+(i%2)*675
        y=306+(i//2)*162
        draw.rounded_rectangle((x,y,x+659,y+144),radius=19,fill=PANEL,outline=LINE,width=2)
        write(draw,(x+21,y+15),range_,27,MOTION,True)
        write(draw,(x+115,y+12),heading,35,TEXT,True)
        assert wrap(draw,(x+115,y+67),desc,519,25) <= 2
    write(draw,(56,826),"Grip direito avança  •  Grip esquerdo volta  •  X alterna guias  •  B fecha",28,TEXT,True)
    write(draw,(56,878),"F4 ou LT perto dos olhos: abre diretamente o guia de feitiços individuais.",26,MUTED)
    image.save(ROOT/TUTORIAL_PAGE_NAMES[0],optimize=True)


def save_buttons():
    buttons=ROOT/"buttons"
    buttons.mkdir(exist_ok=True)
    for name in ("A","B","LB","LT","RB","RT","X","Y","failure","success"):
        status=name in {"failure","success"}
        image=Image.new("RGBA",(128,128))
        draw=ImageDraw.Draw(image)
        color=("#ff9e9e" if name=="failure" else END) if status else MOTION
        draw.rounded_rectangle((8,8,120,120),radius=26,fill=PANEL,outline=color,width=6)
        if name=="success":
            draw.line([(33,67),(56,88),(96,42)],fill=color,width=11,joint="curve")
        elif name=="failure":
            draw.line([(37,37),(91,91)],fill=color,width=10)
            draw.line([(91,37),(37,91)],fill=color,width=10)
        else:
            write(draw,(64,61),name,54 if len(name)==1 else 45,TEXT,True,"mm")
        image.save(buttons/(f"status_{name}.png" if status else f"btn_{name}.png"),optimize=True)


if __name__ == "__main__":
    for page_number, content in guide.items():
        save_page(page_number,content)
    individual_tutorial.render(ROOT,TUTORIAL_PAGE_NAMES,write,wrap,font,(BG,PANEL,LINE,TEXT,MUTED))
    save_intro()
    save_buttons()

