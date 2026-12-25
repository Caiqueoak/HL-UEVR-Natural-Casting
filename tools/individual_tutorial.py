"""Pages of the PT-BR guide for Natural Spellcasting; the Studio draws the movements."""
from PIL import Image, ImageDraw

from tutorial_motion import LEGEND

# Name, Studio gesture, what to hold, explanation.
PAGES = {
    13: ("Força", [
        ("Accio", "natural/Spell_Accio", "SEGURE RT", "Puxe em direção ao peito. Braço e palma relaxados."),
        ("Depulso", "natural/Spell_Depulso", "SEGURE RT", "Empurre para frente. Braço dobrado ou estendido."),
        ("Descendo", "natural/Spell_Descendo", "SEGURE RT", "Golpeie para baixo com o antebraço."),
        ("Flipendo", "natural/Spell_Flipendo", "SEGURE RT", "Faça uma concha: para baixo e depois para cima."),
    ]),
    14: ("Dano — movimentos naturais", [
        ("Diffindo", "natural/Spell_Diffindo", "SEGURE RT", "Corte horizontal para qualquer lado; aceite uma leve inclinação."),
        ("Expelliarmus", "natural/Spell_Expelliarmus", "SEGURE RT", "Corte diagonal para fora e para cima."),
        ("Confringo", "natural/Spell_Confringo", "SEGURE RT", "Estalo para frente com o pulso, quase sem mover a mão."),
        ("Basic Cast", "natural/basic", "SEM BOTÕES", "Chicoteie o pulso para baixo, dentro da visão."),
    ]),
    15: ("Dano e controle", [
        ("Bombarda", "natural/Spell_Expulso", "SEGURE RT", "Golpe diagonal para fora e para baixo."),
        ("Incendio", "natural/Spell_Incendio", "SEGURE RT", "Varra para frente e para cima, palma para CIMA."),
        ("Glacius", "natural/Spell_Glacius", "SEGURE RT", "Varra para frente e para baixo, palma para BAIXO."),
        ("Levioso", "natural/Spell_Levioso", "SEGURE RT", "Erga o antebraço. Palma relaxada."),
    ]),
    16: ("Controle e utilidade", [
        ("Arresto Momentum", "natural/Spell_ArrestoMomentum", "SEGURE RT", "Erga só a ponta e mantenha a varinha vertical por um instante."),
        ("Transformation", "natural/Spell_TransformationOverland", "SEGURE RT", "Empurre para frente girando sobre o eixo da varinha."),
        ("Wingardium Leviosa", "natural/Spell_Wingardium", "SEGURE RT", "Varra para o lado e depois para cima, palma para cima."),
        ("Reparo", "natural/Spell_Reparo", "SEGURE RT", "Faça um círculo vertical com a ponta para frente."),
    ]),
    17: ("Luz, percepção e invisibilidade", [
        ("Lumos", "natural/lumos", "SEGURE RT", "Mantenha a mão acima da cabeça e APERTE RT. Sem movimento extra."),
        ("Revelio", "natural/revelio", "SEGURE RT", "Círculo horizontal com ponta para CIMA."),
        ("Bússola", "natural/compass", "SEGURE RT", "Mesmo círculo, mas com ponta para BAIXO."),
        ("Disillusionment", "natural/Spell_Disillusionment", "SEGURE RT", "Traga a varinha através do peito, ponta voltada para si."),
    ]),
    18: ("Feitiços contextuais", [
        ("Alohomora", "natural/Spell_Alohomora", "SEGURE RT", "Mire na fechadura e gire o pulso como uma chave."),
        ("Cancelar", "natural/cancel", "SEGURE RT", "Com magia ativa, chicoteie a ponta para cima na altura dos olhos, como ao apagar uma vela."),
        ("Petrificus Totalus", "natural/Spell_Petrificus", "SEGURE RT", "Mire no alvo furtivo e gire o pulso como se travasse o corpo."),
        ("Conjuring", "natural/Spell_Conjuration", "SEGURE RT", "Na Sala Precisa, erga e estenda, com palma para cima."),
    ]),
    19: ("Sala Precisa e criaturas", [
        ("Altering", "natural/Spell_Transformation", "SEGURE RT", "Na Sala Precisa, mire no objeto e gire o pulso."),
        ("Evanesco", "natural/Spell_Vanishment", "SEGURE RT", "Na Sala Precisa, varra para fora e para baixo, palma para fora."),
        ("Beast Feed", "natural/Spell_Nutritio", "SEGURE RT", "Ofereça com a mão livre, palma para cima."),
        ("Beast Brush", "natural/Spell_Placato", "SEGURE RT", "Escove duas vezes com a mão livre."),
    ]),
    20: ("Captura e defesa", [
        ("Nab-Sack", "natural/Spell_Sanctuarium", "SEGURE RT", "Em contexto de captura, faça uma concha para si, palma para dentro."),
        ("Protego", "natural/protego", "SEM BOTÕES", "Eleve a mão livre à frente da testa."),
        ("Stupefy", "natural/protego", "SEM BOTÕES", "Mantenha Protego para o contra-ataque."),
        ("Magia Antiga", "natural/ancient", "SEGURE O GRIP", "Erga a varinha, aperte o grip e golpeie para baixo."),
    ]),
    21: ("Magia Antiga e maldições", [
        ("Arremesso", "natural/throw", "SEGURE O GRIP", "Puxe para si com a ponta inclinada para cima."),
        ("Crucio", "natural/crucio", "SEGURE OS DOIS GRIPS", "Sacuda as duas mãos, com reversão."),
        ("Imperio", "natural/imperio", "SEGURE OS DOIS GRIPS", "Puxe as duas mãos para si."),
        ("Avada Kedavra", "natural/avada", "SEGURE OS DOIS GRIPS", "Puxe a mão livre e empurre a varinha."),
    ]),
}


def gestures():
    return {item[1] for _, items in PAGES.values() for item in items}


def render(folder, page_names, write, motion_card, pictures, colors):
    bg,text,muted=colors
    for number,(title,items) in PAGES.items():
        image=Image.new("RGB",(1440,960),bg)
        draw=ImageDraw.Draw(image)
        write(draw,(47,25),title,55,text,True)
        write(draw,(48,100),"Mire primeiro. Segure RT, faça o gesto e pause brevemente. Não solte RT entre feitiços.",27,muted)
        for i,(name,gesture,modifier,explanation) in enumerate(items):
            x,y=43+(i%2)*684,155+(i//2)*368
            motion_card(image,(x,y,x+670,y+352),(name,modifier,(gesture,),explanation),number,pictures)
        write(draw,(47,900),LEGEND+"   |   Gestos compactos; não force o braço.",24,muted)
        image.save(folder/page_names[number],optimize=True)
