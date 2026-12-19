# Treasure Hunt — contexto para IA no editor
Jogo HD-2D em Godot 4.8. Dante (espada, cabelo escuro, contido) e Kael (arco, LOIRO, impulsivo/sorridente), irmãos gêmeos mestiços sem saber, em Umbralis. Visuais distintos de propósito.
## Regras que não mudam
- Exploração/cidades: câmera baixa frontal, mais 2D que top-down. Combate/dungeon: câmera mais alta. Plataforma pontual: lateral.
- Combate em tempo real na maior parte do jogo.
- Tom sério e realista, nada fofo/chibi. Pálidos humanos e vítimas, nunca zumbi; nem vilões puros nem mocinhos puros.
- HUD mínimo, sem barra de vida, sem porcentagem, sem texto "ferido": retrato do irmão ativo sem fundo, nome e nível ao lado, rosto machuca conforme a vida cai; bordas vermelhas em vida baixa. Missão ativa só aparece ao trocar de personagem, entrar/sair de ambiente ou quando muda, e some depois (não reaparecer a cada Tab seguido). Horário do dia visível: tempo de luz solar diminui conforme Pálidos têm sucesso em ataques a pontos de magia; noite = mais monstros, perigosa fora dos muros, sem punir conversa dentro da cidade. Mana (depois) como símbolo do eclipse ao lado do retrato.
- Irmãos sempre visíveis juntos; Tab troca o líder; o outro segue ao lado, não atrás.
- Capítulo 1 sem luta contra humanos ou Pálidos: só animais/monstros (lobo, morcego, aranha como base; slime/cogumelo reservados).
- SISTEMA DE SANGUE — regra interna, NÃO revelar no capítulo 1 inteiro: humanos fazem magia usando sangue dos Pálidos, reage diferente em cada pessoa. Soldados bebem: amplificam o corpo, pagam com o tempo (maiores, pálidos, olheiras, tosse de sangue). Anciãos não bebem: pequenos frascos para magias. Cristais de sangue = armas/equipamentos mais fortes, poucos, criar um exige muitas vidas de Pálidos. No capítulo 1 o jogador só vê efeitos, sem explicação.
- Cronologia capítulo 1: fuga de 3 Pálidos do calabouço (desacordam guardas, só 1 sai com vida) poucos dias antes do esconde-esconder das crianças; pelotão de soldados de sangue caçando o fugitivo cruza com os irmãos na volta da praça.
- Nomes: fantásticos, menos portugueses (jogo pode ser traduzido). Não inventar nome comum brasileiro para NPC novo; seguir lista aprovada em docs/.
- Diálogos: Dialogue Manager (Nathan Hoad) já instalado e ativado como autoload. Falas novas em arquivos .dialogue em dados/dialogos/, não embutidas em .tscn nem em script.
- Nada é "pronto" até aparecer na tela do Gustavo e ele testar com F6.
- Não apagar arquivo sem aprovação. Arquivar em _arquivo/ primeiro.
- Antes de mexer, leia docs/. Confira o repositório antes de propor etapa; Valbrasa já é grande, polir/expandir pouco, não reconstruir.
