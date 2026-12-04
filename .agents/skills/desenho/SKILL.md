---
name: desenho
description: Cria uma pixel art no gráfico de contribuições do GitHub — desenha a grade do ano em texto, mostra a prévia, ajusta até o usuário aprovar e cria os commits com datas retroativas. Use quando o usuário pedir um desenho no gráfico de contribuições, informando ano e descrição (ex. "desenho 2021 uma baleia à esquerda"). Use também para gerar os commits a partir de grades `.txt` já existentes (ex. as de `exemplos/`) ou para substituir o desenho de um ano. Os desenhos ficam todos num repositório de resultado, um por ano.
---

<!-- Não use cifrão seguido de número neste arquivo: alguns agentes trocam por argumentos do comando. -->

# Desenho no gráfico de contribuições do GitHub

O pedido do usuário traz o ano e a descrição do desenho. Se faltar algum dos
dois, pergunte antes de começar. Responda no idioma do usuário.

Se o usuário pedir para criar os commits a partir de grades que já existem
(por exemplo, as de `exemplos/`), não desenhe nada: siga a seção
"Substituir um desenho e gerar a partir de grades existentes", no fim deste
arquivo.

O script `gerar-commits.sh` fica na mesma pasta deste `SKILL.md`; nos comandos
abaixo, `<skill>` é o caminho dessa pasta.

## Onde ficam as coisas

Os desenhos ficam todos num **repositório de resultado**, um desenho por ano.
O nome padrão é `repo-drawing-result` (a pasta local e o repositório no
GitHub). Os commits saem em segundos, então trocar um desenho é gerar todas as
grades de novo numa pasta nova e trocar o repositório no GitHub.

Confira se a pasta atual é a **base do projeto**: um repositório git que tem
`.agents/skills/desenho/gerar-commits.sh`.

- **Na base**, nada de desenho entra no histórico dela:
  - grades novas vão para `desenhos-gerados/` (ignorada pelo git);
  - `exemplos/` guarda as grades de exemplo, que são commitadas;
  - os commits vão para uma pasta ao lado, `../repo-drawing-result`, com
    `--destino`. O script recusa gerar desenhos na base.
- **Fora da base** (skill instalada globalmente, pasta vazia ou repositório de
  desenhos do usuário), grades e commits ficam na pasta atual, sem `--destino`.
  Se a pasta não parecer o lugar certo, pergunte onde trabalhar.

Nos comandos abaixo, `<grades>` é `desenhos-gerados` na base e `.` fora dela, e
`<destino>` é a pasta do resultado (na base) ou `.` (fora dela).

O script escreve no resultado um `README.md` com cada desenho em texto e põe o
README e uma cópia da grade no primeiro commit de cada desenho. Não é preciso
criar README à parte.

Requisitos: `git`, `bash` e `gawk` (no Windows, o Git Bash traz os três).

## 1. Conferir o ano

O GitHub soma os commits de cada dia de todos os repositórios, então só pode
haver um desenho por ano no perfil:

```bash
git -C <destino> log --format=%ad --date=format:%Y 2>/dev/null | grep -c "^<ano>$"
ls <grades>/*-<ano>.txt exemplos/*-<ano>.txt 2>/dev/null
```

Se já houver commits nesse ano no resultado, avise. As saídas são escolher
outro ano ou substituir o desenho desse ano (veja "Substituir um desenho"). O
script também recusa um ano com commits.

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
informe quantos commits serão criados e onde (a pasta do resultado), e
pergunte se pode seguir. Na primeira vez, confirme também o nome da pasta. Com
o ok:

```bash
bash <skill>/gerar-commits.sh --destino <destino> <grades>/<nome>-<ano>.txt
```

O script valida a grade, cria o repositório do resultado se ainda não existir,
recusa um ano que já tenha commits, cria os commits de uma vez com
`git fast-import` (poucos segundos) e confere sozinho a contagem por dia
(termina com "OK"). Não faça `git push` sem o usuário pedir.

Uma grade em `desenhos-gerados/` que o usuário queira guardar como exemplo vai
para `exemplos/` e é commitada na base, só com o ok dele.

## 5. Lembretes finais

- Para aparecer no perfil, o resultado precisa ir para o GitHub: `git push`, ou,
  na primeira vez e só quando o usuário pedir,
  `gh repo create repo-drawing-result --public --source=. --remote=origin --push`
  na pasta do resultado. O GitHub só conta commits da branch padrão.
- O GitHub calcula as cores em relação aos dias do próprio usuário. Se os tons
  ficarem parecidos no perfil, afaste os valores com uma linha
  `# niveis: 0 1 5 10 20` na grade e substitua o desenho (veja "Substituir um
  desenho").
- Os commits usam o `user.email` do git, que precisa estar cadastrado na conta
  do GitHub.

## Substituir um desenho e gerar a partir de grades existentes

Use para trocar o desenho de um ano, tirar um desenho, ou gerar os commits de
grades que já existem (por exemplo as de `exemplos/`). Nunca apague o `.git` de
nenhuma pasta nem reescreva o histórico: gere tudo numa pasta nova, que leva
poucos segundos.

1. Liste as grades (`exemplos/` e `desenhos-gerados/` na base, ou a pasta atual
   fora dela) e combine com o usuário quais entram, uma por ano. Com duas do
   mesmo ano, pergunte qual usar. Para trocar um desenho, desenhe e aprove a
   grade nova antes, como nos passos 2 e 3.
2. Escolha o destino:
   - **Acrescentar anos livres** a um resultado que já existe: use esse
     resultado. Confira os anos como no passo 1.
   - **Trocar ou tirar um desenho:** use uma pasta nova, que ainda não exista
     (ex. `../repo-drawing-result-2`). A pasta antiga fica como está; apagá-la
     é decisão do usuário.
3. A prévia (`--previa`) é opcional: mostre se o usuário pedir ou se a grade
   parecer estranha. Rode `--simular` com todas as grades, informe o total por
   ano e o destino, e peça o ok.
4. Gere todas as grades de uma vez:

   ```bash
   bash <skill>/gerar-commits.sh --destino <destino> <grade1> <grade2> ...
   ```

   O script valida todas antes de tocar no git e termina com um "OK" por
   desenho. Se falhar, mostre o erro.
5. Para publicar uma pasta nova no lugar do resultado antigo, o usuário apaga o
   repositório antigo dos desenhos no GitHub (pelo site ou com
   `gh repo delete <usuario>/<repo-dos-desenhos> --yes`). Não apague você: peça
   que ele faça, só depois do "OK", e lembre de conferir o nome: o repositório
   da base nunca é apagado nem recebe os commits dos desenhos. Depois, na pasta
   nova, envie com o mesmo nome, só quando o usuário pedir:

   ```bash
   gh repo create repo-drawing-result --public --source=. --remote=origin --push
   ```

Nunca faça rebase de um repositório com desenhos: os commits seriam recriados
com a data de hoje.
