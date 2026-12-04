---
name: desenho
description: Cria uma pixel art no gráfico de contribuições do GitHub — desenha a grade do ano em texto, mostra a prévia, ajusta até o usuário aprovar e cria os commits com datas retroativas. Use quando o usuário pedir um desenho no gráfico de contribuições, informando ano e descrição (ex. "desenho 2021 uma baleia à esquerda"). Use também para gerar os commits a partir de grades `.txt` já existentes (ex. as de `exemplos/`) ou para substituir o desenho de um ano. Cada desenho fica num repositório próprio.
---

<!-- Não use cifrão seguido de número neste arquivo: alguns agentes trocam por argumentos do comando. -->

# Desenho no gráfico de contribuições do GitHub

O pedido do usuário traz o ano e a descrição do desenho. Se faltar algum dos
dois, pergunte antes de começar. Responda no idioma do usuário.

Se o usuário pedir para criar os commits a partir de grades que já existem
(por exemplo, as de `exemplos/`), não desenhe nada: siga a seção
"Gerar a partir de grades existentes", no fim deste arquivo.

O script `gerar-commits.sh` fica na mesma pasta deste `SKILL.md`; nos comandos
abaixo, `<skill>` é o caminho dessa pasta.

## Onde ficam as coisas

Cada desenho vai num **repositório próprio**, chamado
`repo-drawing-<nome>-<ano>` (a pasta local e o repositório no GitHub). Assim,
trocar um desenho é apagar o repositório dele e gerar outro, sem refazer os
desenhos dos outros anos.

Confira se a pasta atual é a **base do projeto**: um repositório git que tem
`.agents/skills/desenho/gerar-commits.sh`.

- **Na base**, nada de desenho entra no histórico dela:
  - grades novas vão para `desenhos-gerados/` (ignorada pelo git);
  - `exemplos/` guarda as grades de exemplo, que são commitadas;
  - os commits vão para uma pasta ao lado, `../repo-drawing-<nome>-<ano>`,
    com `--destino`. O script recusa gerar desenhos na base.
- **Fora da base** (skill instalada globalmente, pasta vazia ou pasta de
  desenhos do usuário), as grades ficam na pasta atual e cada desenho numa
  subpasta `repo-drawing-<nome>-<ano>`. Se a pasta não parecer o lugar certo,
  pergunte onde trabalhar.

Nos comandos abaixo, `<grades>` é `desenhos-gerados` na base e `.` fora dela;
`<pai>` é `..` na base e `.` fora dela; `<destino>` é
`<pai>/repo-drawing-<nome>-<ano>`.

O script só aceita como destino uma pasta nova ou um repositório sem commits,
e põe no primeiro commit um `README.md` e uma cópia da grade. Não é preciso
criar README à parte.

Requisitos: `git`, `bash` e `gawk` (no Windows, o Git Bash traz os três).

## 1. Conferir o ano

O GitHub soma os commits de cada dia de **todos** os repositórios, então só
pode haver um desenho por ano no perfil. Procure desenhos desse ano nas pastas
de desenho e nas grades:

```bash
for d in <pai>/repo-drawing-*/; do [ -d "$d.git" ] && n=$(git -C "$d" log --format=%ad --date=format:%Y | grep -c "^<ano>$") && echo "$d: $n commits em <ano>"; done
ls <grades>/*-<ano>.txt exemplos/*-<ano>.txt 2>/dev/null
```

Se alguma pasta tiver commits nesse ano, avise. O desenho novo só pode ir para
o perfil se o repositório antigo daquele ano sair do GitHub (veja "Substituir
um desenho"). Pergunte se o usuário quer substituir o desenho desse ano ou
escolher outro ano. Uma pasta que tenha só a soma de vários anos (como um
`repo-drawing-result` antigo) não se apaga para trocar um ano só: proponha
separar os anos dela (veja "Gerar a partir de grades existentes").

Se houver uma grade desse ano mas nenhum commit, ela é um desenho ainda não
gerado: mostre a prévia dela e pergunte se o usuário quer usá-la (vá para o
passo 3), substituí-la por um desenho novo ou escolher outro ano. Não
sobrescreva a grade sem o ok.

## 2. Desenhar a grade

Crie a grade vazia do ano com o nome do desenho (minúsculas, sem espaços):

```bash
mkdir -p <grades>
bash <skill>/gerar-commits.sh --modelo <ano> > <grades>/<nome>-<ano>.txt
```

A grade tem 7 linhas (Domingo a Sábado, de cima para baixo) e uma coluna por
semana (53 ou 54). Cada célula é um nível de 0 a 4; as células com `.` são dias
fora do ano e devem continuar `.`. Edite só os dígitos, mantendo as linhas de
comentário e o comprimento de cada linha. Acrescente um comentário com uma
frase descrevendo o desenho.

| Nível | Cor | Commits |
|---|---|---|
| 0 | `#ebedf0` | 0 |
| 1 | `#9be9a8` | 1 |
| 2 | `#40c463` | 3 |
| 3 | `#30a14e` | 6 |
| 4 | `#216e39` | 10 |

Regras de desenho:

- Formas simples e blocos de uma cor só. Com 7 linhas de altura, poucos
  detalhes funcionam melhor.
- Separe as partes com contraste (claro ao lado de escuro), não com pixels
  soltos.
- Respeite a posição que o usuário descreveu (esquerda, meio, direita, linha de
  sábado etc.). A coluna 1 é o começo de janeiro e a última é o fim de dezembro;
  cada mês ocupa cerca de 4 a 5 colunas.
- Só desenhos originais: nada de personagens, logos ou símbolos de marcas ou
  obras conhecidas. Se o pedido for um deles, explique e proponha algo original.

## 3. Prévia e ajustes

Gere a prévia com o script, sem escrever código de desenho:

```bash
bash <skill>/gerar-commits.sh --previa <grades>/<nome>-<ano>.txt <grades>/<nome>-<ano>.html
```

O comando valida a grade, imprime o desenho em texto (`·░▒▓█`, com os meses em
cima) e o total de commits, e grava um HTML com um `<svg>` nas cores reais do
GitHub. Se a grade tiver erro, ele para com a mensagem: corrija e rode de novo.
Se o agente tiver uma ferramenta de visualização (SVG/HTML inline ou artifact),
mostre o `<svg>` do HTML; sem ela, mostre o texto. Se houver personagens ou
objetos pequenos, mostre também uma versão ampliada deles.

Para editar, prefira trocar trechos das linhas da grade (por posição de coluna)
a reescrever o arquivo inteiro.

Espere o usuário aprovar ou pedir ajustes. A cada pedido, mude de verdade a
grade e mostre a nova prévia. Se algo não estiver funcionando, sugira
simplificar, aumentar ou trocar as cores das partes.

## 4. Criar os commits

Depois da aprovação, rode `bash <skill>/gerar-commits.sh --simular <grades>/<nome>-<ano>.txt`,
informe quantos commits serão criados e onde (a pasta `<destino>`), e pergunte
se pode seguir. Com o ok:

```bash
bash <skill>/gerar-commits.sh --destino <destino> <grades>/<nome>-<ano>.txt
```

O script valida a grade, cria o repositório do desenho, faz o primeiro commit
com o `README.md` e a grade, cria os commits e confere sozinho a contagem por
dia (termina com "OK"). Ele recusa um destino que já tenha commits: nesse caso,
use outro nome de pasta. Os commits saem de uma vez com `git fast-import`, em
poucos segundos. Não faça `git push` sem o usuário pedir.

Uma grade em `desenhos-gerados/` que o usuário queira guardar como exemplo vai
para `exemplos/` e é commitada na base, só com o ok dele.

## 5. Lembretes finais

- Para aparecer no perfil, o repositório do desenho precisa ir para o GitHub.
  Na pasta do desenho, quando o usuário pedir:
  `gh repo create repo-drawing-<nome>-<ano> --public --source=. --remote=origin --push`.
  O GitHub só conta commits da branch padrão.
- O GitHub calcula as cores em relação aos dias do próprio usuário. Se os tons
  ficarem parecidos no perfil, afaste os valores com uma linha
  `# niveis: 0 1 5 10 20` na grade e substitua o desenho (veja "Substituir um
  desenho").
- Os commits usam o `user.email` do git, que precisa estar cadastrado na conta
  do GitHub.

## Substituir um desenho

Use quando o usuário quer trocar o desenho de um ano que já tem repositório.
Nunca apague o `.git` de nenhuma pasta nem reescreva o histórico.

1. Desenhe e aprove a grade nova como nos passos 2 e 3 (ou use a grade com
   `# niveis:` ajustado).
2. Gere os commits numa pasta nova (passo 4). Se o nome
   `repo-drawing-<nome>-<ano>` já existir, use outro nome, como
   `repo-drawing-<nome>-<ano>-2`.
3. Depois do "OK", o usuário apaga o repositório antigo daquele ano no GitHub
   (pelo site ou com `gh repo delete <usuario>/<repo-antigo> --yes`). Não
   apague você: peça que ele faça e lembre de conferir o nome. O repositório da
   base nunca é apagado.
4. Envie o repositório novo (passo 5), só quando o usuário pedir. A pasta local
   antiga fica como está; apagá-la é decisão dele.

## Gerar a partir de grades existentes

Use quando o usuário já tem as grades `<nome>-<ano>.txt` e quer só gerar os
commits: por exemplo as de `exemplos/`, ou para separar em um repositório por
desenho uma pasta antiga que juntava vários anos.

1. Liste as grades (`exemplos/` e `desenhos-gerados/` na base, ou a pasta atual
   fora dela) e confira se há no máximo uma por ano. Com duas do mesmo ano,
   pergunte qual usar. Pergunte quais grades entram, se não estiver claro.
2. Confira os anos como no passo 1. Avise quais anos já têm desenho em outra
   pasta e o que acontece com cada um.
3. A prévia (`--previa`) é opcional: mostre se o usuário pedir ou se a grade
   parecer estranha. Rode `--simular` em cada grade, informe o total e a pasta
   de cada desenho, e peça o ok.
4. Rode o script para cada grade, cada uma no seu destino, uma de cada vez:

   ```bash
   bash <skill>/gerar-commits.sh --destino <pai>/repo-drawing-<nome>-<ano> <grade>
   ```

   Cada execução leva poucos segundos e precisa terminar com "OK". Se uma falhar, pare e mostre o
   erro antes de seguir para a próxima.
5. Para publicar, envie cada pasta (passo 5), só quando o usuário pedir. Se os
   anos estavam num repositório antigo que juntava vários desenhos, o usuário
   apaga esse repositório no GitHub depois de todos os desenhos novos darem
   "OK" e antes de enviar os novos, para não somar duas vezes. Não apague você.

Nunca faça rebase de um repositório com desenhos: os commits seriam recriados
com a data de hoje.
