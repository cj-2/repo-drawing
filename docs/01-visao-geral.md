# 1. Visão geral

## A ideia em uma frase

O gráfico de contribuições do GitHub pinta cada dia conforme a quantidade de
commits daquele dia. Se você controla **quantos** commits existem em **cada
dia**, controla a cor de cada quadradinho e consegue desenhar.

O git permite escolher a data de um commit, e é isso que torna o desenho
possível: o projeto cria commits hoje, mas datados no passado.

## As três peças

| Peça | Onde | Papel |
|---|---|---|
| Grade de texto | `exemplos/` ou `desenhos-gerados/` | Descreve o desenho: um dígito de 0 a 4 por dia |
| Script | `.agents/skills/desenho/gerar-commits.sh` | Lê a grade, valida e cria os commits datados |
| Skill | `.agents/skills/desenho/SKILL.md` | Ensina um agente de IA a desenhar a grade, mostrar a prévia e chamar o script |

A separação é proposital:

- **A grade é o dado.** Texto puro, fácil de ler, versionar e reaproveitar. Uma
  grade pronta pode ser regerada em outro repositório a qualquer momento.
- **O script é determinístico.** Mesma grade, mesmos commits nas mesmas datas.
  Ele não precisa de agente: funciona direto no terminal.
- **A skill é a parte criativa e a conversa.** O agente cuida do que um script
  não sabe fazer bem (transformar "uma baleia nadando" em pixels, mostrar a
  prévia, ajustar até a pessoa aprovar) e delega o trabalho mecânico ao script.

Essa divisão vale para qualquer projeto com agentes: o modelo decide e conversa,
o código executa e confere.

## O caminho de um desenho

```mermaid
flowchart LR
    A["Pedido<br>/desenho 2021 uma baleia"] --> B["Agente lê<br>SKILL.md"]
    B --> C["--modelo 2021<br>grade vazia"]
    C --> D["Agente preenche<br>os níveis"]
    D --> E["Prévia<br>com as cores reais"]
    E -->|ajustes| D
    E -->|aprovado| F["gerar-commits.sh<br>--destino ../repo-drawing-baleia-2021"]
    F --> G["Repositório novo<br>com os commits datados"]
    G -->|gh repo create --push| H["Perfil do GitHub"]
```

1. **Conferir o ano.** Só cabe um desenho por ano no perfil, porque o GitHub
   soma os commits de cada dia de todos os repositórios (detalhes no
   [capítulo 2](02-grafico-de-contribuicoes.md)).
2. **Gerar a grade vazia.** `gerar-commits.sh --modelo <ano>` imprime 7 linhas
   com `0` nos dias do ano e `.` nos dias que não existem. É o "papel
   quadriculado" do ano certo.
3. **Desenhar.** Trocar os `0` pelos níveis do desenho. A grade nova fica em
   `desenhos-gerados/`, fora do git da base.
4. **Prévia.** Ver o desenho com as cores reais antes de criar qualquer commit,
   com `gerar-commits.sh --previa`. Desfazer commits dá trabalho; editar texto,
   não.
5. **Gerar os commits.** O script cria um repositório só para o desenho, com
   N commits por dia conforme o nível, e no fim confere a contagem no próprio
   git.
6. **Enviar.** Criar o repositório no GitHub e enviar. O desenho aparece quando
   o GitHub processa os commits.

## Base e desenhos: onde fica cada coisa

O projeto separa a base dos desenhos, e cada desenho tem o seu repositório,
numa pasta ao lado:

| | Base (`repo-drawing`) | Desenho (`repo-drawing-<nome>-<ano>`) |
|---|---|---|
| Conteúdo | Código, skill, grades de exemplo e documentação | Os commits de um desenho, um README e a grade |
| Commits | Normais, na data em que foram feitos | Retroativos, um conjunto por dia desenhado |
| Muda quando | O projeto evolui | Nunca: trocar o desenho é trocar o repositório |

```mermaid
flowchart LR
    B["Base<br>código + exemplos + docs"] -->|git push| R["GitHub<br>repo-drawing"]
    B -->|"gerar-commits.sh<br>--destino ../repo-drawing-computador-2018"| D1["repo-drawing-computador-2018"]
    B -->|"gerar-commits.sh<br>--destino ../repo-drawing-jardim-2019"| D2["repo-drawing-jardim-2019"]
    D1 -->|push| G["Perfil do GitHub"]
    D2 -->|push| G
```

Tudo é feito a partir da base. O script recebe a grade pelo caminho e, com
`--destino`, muda para a pasta do desenho antes de criar os commits (criando o
repositório). Assim:

- o histórico da base fica só com o projeto, e o de cada desenho só com ele;
- nenhum ano fica de fora por causa dos commits do projeto, que estão em outro
  repositório;
- as grades que você cria ficam em `desenhos-gerados/`, ignorada pelo git:
  experimentar não suja a base. Uma grade que valha a pena guardar vai para
  `exemplos/` e é commitada.

O `README.md` de cada desenho vai no primeiro commit, junto com uma cópia da
grade. Não há commit com a data de hoje, então o ano atual também pode receber
desenho.

### Por que um repositório por desenho

O GitHub soma os commits de todos os repositórios, então tanto faz para o
gráfico se os desenhos estão juntos ou separados. A diferença aparece na hora
de trocar um desenho. Com todos num repositório só, tirar um ano exigia
reescrever o histórico ou gerar todos os desenhos de novo. Com um repositório
por desenho:

- trocar o desenho de um ano é gerar o novo numa pasta nova e apagar no GitHub
  só o repositório antigo daquele ano;
- os outros desenhos não são tocados nem regerados;
- nada local precisa ser apagado (nem `.git`, nem grades), então não há como
  perder trabalho por engano;
- não há `push --force` nem rebase de centenas de commits.

O passo a passo está no [README](../README.md#substituir-um-desenho).

## Próximo passo

Entenda o que o GitHub realmente conta: [2. O gráfico de contribuições](02-grafico-de-contribuicoes.md).
