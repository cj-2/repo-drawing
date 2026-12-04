# 4. O script `gerar-commits.sh`

Leitura guiada do [script](../.agents/skills/desenho/gerar-commits.sh). Os
números de linha se referem à versão atual do arquivo. Vale ler com o script
aberto ao lado.

Ele tem dois modos:

```bash
bash gerar-commits.sh --modelo 2021 > desenhos-gerados/baleia-2021.txt     # imprime a grade vazia
bash gerar-commits.sh --destino ../repo-drawing-baleia-2021 desenhos-gerados/baleia-2021.txt   # cria os commits
```

Sem `--destino`, os commits vão para a pasta atual. Em qualquer caso, o destino
precisa ser uma pasta nova ou um repositório sem commits: cada desenho fica num
repositório próprio.

## Visão em blocos

| Linhas | Bloco | O que faz |
|---|---|---|
| 27–29 | Preparação | Modo estrito do bash e conferência do `gawk` |
| 31–39 | `AWK_COMUM` | Funções de calendário usadas pelos dois modos |
| 41–55 | `--modelo` | Imprime a grade vazia do ano |
| 57–73 | Argumentos | Lê `--destino`, guarda o caminho absoluto da grade e acha a base |
| 75–121 | Leitura da grade | Valida a grade e transforma em "data → commits" |
| 123–133 | Destino e trava | Vai para a pasta do desenho e recusa a base |
| 135–143 | Repositório | Cria o repositório e recusa um que já tenha commits |
| 145–166 | README e grade | Prepara o que entra no primeiro commit |
| 167–199 | Commits | Escreve todos os commits de uma vez com `git fast-import` |
| 201–208 | Conferência | Compara a contagem no git com a grade |

## Preparação (linhas 27–29)

```bash
set -euo pipefail
```

- `-e`: para no primeiro comando que falhar;
- `-u`: trata variável não definida como erro, em vez de string vazia;
- `-o pipefail`: um pipeline falha se **qualquer** etapa falhar, não só a
  última.

É o "modo estrito" que todo script bash que mexe em coisas importantes deveria
usar. O preço aparece mais adiante: comandos que falham de propósito precisam
de `|| true`.

Em seguida o script confere se o `gawk` existe. Ele precisa da versão GNU do
awk por três extensões: `strftime`, `mktime` e o terceiro argumento de
`match`, que guarda os grupos capturados num array.

## Funções de calendário (linhas 31–39)

```awk
function inicio(ano) {
  dow0 = strftime("%w", mktime(ano " 1 1 12 0 0")) + 0
  ndias = (ano % 4 == 0 && (ano % 100 != 0 || ano % 400 == 0)) ? 366 : 365
  ncol = int((ndias - 1 + dow0) / 7) + 1
}
function indice(r, c) { return (c - 1) * 7 + (r - 1) - dow0 }
```

- `mktime("2019 1 1 12 0 0")` transforma "ano mês dia hora minuto segundo" em
  timestamp Unix; `strftime("%w", ...)` devolve o dia da semana (0 = domingo).
  Usar meio-dia evita surpresas com horário de verão perto da meia-noite.
- `ndias` é a regra do ano bissexto: divisível por 4, exceto os seculares que
  não são divisíveis por 400 (1900 não é bissexto, 2000 é).
- `ncol` e `indice` são as fórmulas explicadas no
  [capítulo 3](03-grade-de-texto.md#a-conta-que-liga-a-grade-às-datas).

As funções ficam numa variável de shell (`AWK_COMUM`) e são coladas no começo
de cada programa awk. É um jeito simples de compartilhar código entre dois
programas awk sem criar um arquivo à parte.

## Modo `--modelo` (linhas 41–55)

Percorre 7 linhas × `ncol` colunas e imprime `0` quando `indice` cai dentro do
ano e `.` quando não. Como só escreve na saída padrão, é seguro rodar em
qualquer pasta.

## Argumentos (linhas 57–73)

```bash
if [ "${1:-}" = "--destino" ]; then
  DESTINO="${2:?$USO}"
  shift 2
fi
ARG="${1:?$USO}"
GRADE="$(cd "$(dirname "$ARG")" && pwd)/$(basename "$ARG")"
```

- `${2:?$USO}` para o script com a mensagem de uso se o valor faltar. É a
  forma curta de validar argumentos obrigatórios no bash.
- `shift 2` descarta `--destino` e a pasta, e o resto segue como se a opção
  não existisse.
- A grade vira um **caminho absoluto** logo aqui. Mais adiante o script muda
  de pasta para o destino; um caminho relativo como
  `desenhos-gerados/x.txt` deixaria de apontar para o arquivo.
- `NOME` é o nome da grade sem `.txt` (`baleia-2021`), usado no README, nos
  arquivos de registro e nas mensagens que sugerem a pasta
  `../repo-drawing-<nome>`.
- Se o próprio script está dentro da base, `BASE_URL` guarda a URL do
  `origin` dela, para o README do desenho apontar para o projeto. Instalado
  globalmente, fora de um repositório, o script deixa a URL vazia.

## Leitura e validação da grade (linhas 75–121)

A grade passa por `tr -d '\r'`, para aceitar arquivos salvos no Windows, e
depois por um programa awk que:

1. **Lê os comentários.** `match($0, /ano:[[:space:]]*([0-9]{4})/, m)` captura
   o ano em `m[1]`. O mesmo vale para `# niveis:`, que precisa de 5 números.
2. **Guarda as 7 primeiras linhas de células** e conta quantas vieram.
3. **No `END`, valida tudo.** São 7 linhas? O ano veio do comentário ou do
   nome do arquivo? Cada linha cabe em `ncol` colunas? Cada dia do ano tem um
   dígito de 0 a 4? Os dias fora do ano estão com `.`? Cada erro diz a linha
   (pelo nome do dia) e a coluna.
4. **Imprime o resultado** como texto simples: primeiro `ano AAAA` e depois uma
   linha `AAAA-MM-DD N` para cada dia com commits.

Um detalhe elegante está na geração das datas:

```awk
strftime("%Y-%m-%d", mktime(ano " 1 " (i + 1) " 12 0 0"))
```

Em vez de calcular mês e dia, o script pede "dia `i + 1` de janeiro". O
`mktime` normaliza valores fora do intervalo, então "32 de janeiro" vira 1º de
fevereiro, e "185 de janeiro" vira 4 de julho. A biblioteca de datas resolve
meses com tamanhos diferentes e anos bissextos.

Outro detalhe: `erro()` marca `falhou = 1` e chama `exit 1`. No awk, `exit`
dentro de uma regra ainda executa o bloco `END`, por isso o `END` começa com
`if (falhou) exit 1`, para não continuar validando uma grade que já falhou.

As linhas 119–120 separam a primeira linha (o ano) do resto (os dias). Passar
dados entre etapas como texto, uma linha por registro, é o estilo clássico de
Unix: fácil de inspecionar com `echo` e de processar com `awk`, `cut` e
`sort`.

## Destino e trava da base (linhas 123–133)

```bash
if [ -n "$DESTINO" ]; then
  mkdir -p "$DESTINO"
  cd "$DESTINO"
fi

if raiz=$(git rev-parse --show-toplevel 2>/dev/null) && [ -f "$raiz/.agents/skills/desenho/gerar-commits.sh" ]; then
  echo "Esta pasta é a base do projeto (tem a skill em .agents/); os desenhos não vão para ela." >&2
  exit 1
fi
```

Com `--destino`, o script cria a pasta se preciso e passa a trabalhar nela.
Tudo o que vem depois (`git init`, commits, conferência) acontece no destino.

A trava pergunta ao git qual é a raiz do repositório em que está
(`git rev-parse --show-toplevel`) e confere se essa raiz tem o próprio script
em `.agents/skills/desenho/`. Se tiver, é a base, e o script para. Isso cobre
os dois erros mais prováveis: esquecer o `--destino` e passar um destino dentro
da base (como `desenhos-gerados/x`), que o git enxerga como parte do mesmo
repositório.

É uma regra que poderia ficar só na documentação ou na skill, mas no código
ela vale para qualquer pessoa, com ou sem agente.

## Um repositório por desenho (linhas 135–143)

```bash
[ -e .git ] || git init -q -b main

if git rev-parse -q --verify HEAD >/dev/null; then
  echo "$(pwd) já tem commits; cada desenho vai num repositório próprio." >&2
  exit 1
fi
```

Se a pasta não tem `.git` próprio, ganha um repositório na branch `main`. O
teste olha o `.git` da própria pasta, e não `git rev-parse`, porque este
responderia "sim" para uma pasta nova dentro de outro repositório, e os
commits iriam para o repositório de fora.

Depois, se já existe algum commit (`git rev-parse -q --verify HEAD`), o script
para. Um desenho por repositório é o que permite trocar um desenho apagando só
o repositório dele. Versões antigas punham todos os anos num repositório só e
recusavam apenas um ano repetido; trocar um desenho obrigava a gerar todos de
novo.

O script não enxerga os seus outros repositórios, então a regra de "um desenho
por ano" do [capítulo 2](02-grafico-de-contribuicoes.md#por-que-só-um-desenho-por-ano)
fica com a skill, que procura o ano nas pastas `repo-drawing-*` antes de
desenhar.

## README e grade no primeiro commit (linhas 145–166)

Antes do laço, o script copia a grade para `desenhos/<nome>.txt` e escreve um
`README.md` curto: o que são aqueles commits, a descrição tirada dos
comentários da grade e a URL da base. Os dois entram no índice com `git add` e
vão no primeiro commit do desenho, junto com a primeira linha do registro.

Um commit à parte para o README cairia na data de hoje e somaria uma
contribuição no ano atual, em cada repositório de desenho. Indo no primeiro
commit, ele não muda nenhum quadradinho, e o repositório fica completo: quem o
abre vê o que é e tem a grade para gerar o desenho de novo.

## Criação dos commits (linhas 167–199)

```bash
BLOB_README=$(git hash-object -w README.md)
IDENT=$(git var GIT_AUTHOR_IDENT | sed 's/ [0-9]* [-+][0-9]*$//')

printf '%s\n' "$DIAS" | LC_ALL=C gawk '...
    quando = mktime(d[1] " " d[2] " " d[3] " 15 " i " 0", 1) " -0300"
    registro = registro $1 " #" i "\n"
    print "commit " ref
    print "author " ident " " quando
    print "committer " ident " " quando
    data("pixel " $1 " (" i "/" $2 ")\n")
    print "M 100644 inline " log_
    data(registro)
...' | git fast-import --quiet

git reset -q --hard
```

Em vez de rodar um `git commit` por pixel, o script descreve o histórico
inteiro num texto e entrega tudo de uma vez ao `git fast-import`, a ferramenta
que o git usa para importar repositórios de outros sistemas. Mil commits saem
em poucos segundos; com um `git commit` por pixel, levavam alguns minutos,
porque cada commit era um processo novo.

- **O formato do fast-import.** Cada commit é um bloco: `commit <branch>`, as
  linhas `author` e `committer`, a mensagem em `data <tamanho>` e as mudanças de
  arquivo em linhas `M`. `data` recebe o tamanho em bytes, por isso o `gawk`
  roda com `LC_ALL=C`: assim `length` conta bytes, não caracteres.
- **Uma data por commit.** O horário é sempre meio-dia em -03:00 e o minuto é
  o número do commit no dia (12:01, 12:02...). O fast-import quer a data como
  timestamp Unix mais o fuso, então o `gawk` calcula
  `mktime("... 15 <minuto> 0", 1)`: 15h em UTC, que é meio-dia em -03:00. O
  terceiro argumento `1` faz o `mktime` usar UTC, sem depender do fuso do
  computador.
- **As duas datas.** As linhas `author` e `committer` recebem a mesma data:
  são as duas datas que todo commit tem (veja o [capítulo 5](05-datas-no-git.md)).
  O nome e o e-mail vêm de `git var GIT_AUTHOR_IDENT`, o mesmo que um
  `git commit` usaria.
- **Por que um arquivo de registro.** Cada commit acrescenta uma linha em
  `desenhos/<nome>.log`, então nenhum commit é vazio e o arquivo serve de
  registro do que foi gerado. Com `M 100644 inline`, o conteúdo inteiro do
  arquivo vai junto em cada commit, e o `gawk` só precisa ir acumulando as
  linhas.
- **README e grade.** Os dois são gravados antes como objetos do git
  (`git hash-object -w`) e entram no primeiro commit pelo identificador, numa
  linha `M 100644 <sha> README.md`.
- **`git reset --hard` no fim.** O fast-import grava o histórico, mas não mexe
  na pasta. O `reset` deixa os arquivos da pasta iguais ao último commit.
- **`core.autocrlf=false`.** No Windows, o git costuma estar configurado para
  converter fins de linha. Desligar só nesses comandos mantém os arquivos
  iguais em qualquer sistema.

## Conferência (linhas 201–208)

```bash
real=$(git log --format=%ad --date=format:%Y-%m-%d | grep "^$ANO-" | sort | uniq -c | awk '{print $2" "$1}')
[ "$real" = "$DIAS" ]
```

O script lê o que ficou de fato no git, conta os commits por dia e compara com
a lista que saiu da grade. Ele não confia em si mesmo: se algum commit tiver
falhado ou caído no dia errado, a comparação mostra.

`--date=format:` formata a data de autor no fuso gravado no próprio commit
(-03:00), o mesmo usado para criá-los. Como o repositório começou vazio, esses
são os únicos commits dele, e a comparação é exata.

## Exercícios para quem quer mexer

1. **Limite de horário.** O minuto do commit é o número dele no dia. O que
   acontece com `# niveis: 0 1 3 6 100`? Como mudar o formato do horário para
   aceitar mais de 59 commits por dia?
2. **Simulação.** Acrescente um modo `--simular` que mostre os dias e a
   quantidade de commits sem tocar no git.
3. **Desempenho.** Troque o fast-import por um laço com um `git commit` por
   pixel e meça a diferença.
4. **Prévia no terminal.** Faça o modo `--modelo` aceitar uma grade e imprimi-la
   com `·░▒▓█` no lugar dos níveis.

## Próximo passo

Entenda as datas que o git guarda: [5. Datas no git](05-datas-no-git.md).
