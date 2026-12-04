#!/usr/bin/env bash
# Desenha no gráfico de contribuições do GitHub a partir de uma grade de texto,
# criando commits com datas retroativas no repositório git da pasta atual ou da
# pasta indicada em --destino (cria o repositório se não existir).
#
# Uso:
#   bash <pasta-da-skill>/gerar-commits.sh --modelo 2021 > barco-2021.txt   # grade vazia
#   bash <pasta-da-skill>/gerar-commits.sh --simular barco-2021.txt          # valida e conta, sem git
#   bash <pasta-da-skill>/gerar-commits.sh --previa barco-2021.txt [p.html]  # mostra o desenho
#   bash <pasta-da-skill>/gerar-commits.sh barco-2021.txt                    # commits na pasta atual
#   bash <pasta-da-skill>/gerar-commits.sh --destino ../repo-drawing-barco-2021 barco-2021.txt
#
# Cada desenho fica num repositório próprio: o destino precisa ser uma pasta nova
# ou um repositório sem commits. Assim, trocar um desenho é apagar o repositório
# dele e gerar outro, sem refazer os demais. O primeiro commit leva junto um
# README.md e uma cópia da grade.
#
# A base do projeto (o repositório que tem este script em .agents/skills/desenho)
# nunca recebe desenhos: rodando nela, use --destino.
#
# Formato da grade:
#   - 7 linhas de células, de Domingo (1ª) a Sábado (7ª); cada caractere é uma
#     coluna (uma semana), como no gráfico do GitHub.
#   - Cada célula é um nível de 0 a 4. Dias fora do ano (início da primeira
#     coluna e fim da última) ficam com ".".
#   - Linhas que começam com "#" são comentários. "# ano: 2021" define o ano
#     (sem ela, o ano vem do nome do arquivo). "# niveis: 0 1 3 6 10" muda a
#     quantidade de commits de cada nível (esse é o padrão).
set -euo pipefail

command -v gawk >/dev/null || { echo "Este script precisa do gawk (vem com o Git Bash)." >&2; exit 1; }

AWK_COMUM='
function inicio(ano) {
  dow0 = strftime("%w", mktime(ano " 1 1 12 0 0")) + 0
  ndias = (ano % 4 == 0 && (ano % 100 != 0 || ano % 400 == 0)) ? 366 : 365
  ncol = int((ndias - 1 + dow0) / 7) + 1
}
# Índice do dia no ano (0 = 1º de janeiro) para a linha r (1-7) e a coluna c.
function indice(r, c) { return (c - 1) * 7 + (r - 1) - dow0 }
'

if [ "${1:-}" = "--modelo" ]; then
  ANO="${2:?Uso: bash gerar-commits.sh --modelo <ano>}"
  gawk -v ano="$ANO" "$AWK_COMUM"'
  BEGIN {
    inicio(ano)
    print "# ano: " ano
    print "# Domingo a Sábado, de cima para baixo. Níveis 0-4; \".\" = dia fora do ano."
    for (r = 1; r <= 7; r++) {
      linha = ""
      for (c = 1; c <= ncol; c++) { i = indice(r, c); linha = linha ((i >= 0 && i < ndias) ? "0" : ".") }
      print linha
    }
  }'
  exit 0
fi

USO="Uso: bash gerar-commits.sh [--destino <pasta>] <grade.txt>  |  --simular <grade.txt>  |  --previa <grade.txt> [saida.html]  |  --modelo <ano>"
DESTINO=""
MODO="commits"
HTML=""
case "${1:-}" in
  --destino) DESTINO="${2:?$USO}"; shift 2 ;;
  --simular) MODO="simular"; shift ;;
  --previa) MODO="previa"; shift; HTML="${2:-}" ;;
esac
ARG="${1:?$USO}"
[ -f "$ARG" ] || { echo "Grade não encontrada: $ARG" >&2; exit 1; }
# Caminho absoluto: com --destino, o script muda de pasta antes de criar os commits.
GRADE="$(cd "$(dirname "$ARG")" && pwd)/$(basename "$ARG")"
NOME=$(basename "$GRADE" .txt)
# A base do projeto, se o script estiver nela: usada no README do desenho.
DIR_SKILL="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_URL=""
if raiz=$(git -C "$DIR_SKILL" rev-parse --show-toplevel 2>/dev/null) && [ -f "$raiz/.agents/skills/desenho/gerar-commits.sh" ]; then
  BASE_URL=$(git -C "$raiz" remote get-url origin 2>/dev/null | sed 's/\.git$//' || true)
fi

# Lê e valida a grade. Saída: "ano AAAA" e depois "AAAA-MM-DD N" por dia com commits.
DIAS=$(tr -d '\r' < "$GRADE" | gawk -v arq="$(basename "$GRADE")" "$AWK_COMUM"'
function erro(msg) { print "Erro na grade: " msg > "/dev/stderr"; falhou = 1; exit 1 }
BEGIN {
  split("0 1 3 6 10", N, " ")
  split("Domingo Segunda Terça Quarta Quinta Sexta Sábado", NOME, " ")
}
/^[[:space:]]*#/ {
  if (match($0, /ano:[[:space:]]*([0-9]{4})/, m)) ano = m[1]
  if (match($0, /niveis:[[:space:]]*(.*)$/, m)) {
    if (split(m[1], v, " ") != 5) erro("\"# niveis:\" precisa de 5 números")
    for (i = 1; i <= 5; i++) { if (v[i] !~ /^[0-9]+$/) erro("nível inválido: " v[i]); N[i] = v[i] }
  }
  next
}
/^[[:space:]]*$/ { next }
{ sub(/[[:space:]]+$/, ""); L++; if (L <= 7) linha[L] = $0 }
END {
  if (falhou) exit 1
  if (L != 7) erro("são precisas 7 linhas (Domingo a Sábado), encontrei " L)
  if (!ano) {
    if (match(arq, /(19|20)[0-9][0-9]/, m)) ano = m[0]
    else erro("informe o ano com \"# ano: AAAA\" ou no nome do arquivo")
  }
  inicio(ano)
  for (r = 1; r <= 7; r++) {
    if (length(linha[r]) > ncol) erro(NOME[r] " (linha " r ") tem " length(linha[r]) " colunas; " ano " tem " ncol)
    for (c = 1; c <= ncol; c++) {
      ch = substr(linha[r], c, 1); i = indice(r, c)
      if (i >= 0 && i < ndias) {
        if (ch !~ /^[0-4]$/) erro(NOME[r] ", coluna " c ": esperado nível 0-4, encontrei \"" ch "\"")
      } else if (ch != "" && ch != "." && ch != " ") {
        erro(NOME[r] ", coluna " c ": esse dia não existe em " ano "; use \".\"")
      }
    }
  }
  print "ano " ano
  for (i = 0; i < ndias; i++) {
    c = int((i + dow0) / 7) + 1; r = (i + dow0) % 7 + 1
    n = N[substr(linha[r], c, 1) + 1]
    if (n > 0) print strftime("%Y-%m-%d", mktime(ano " 1 " (i + 1) " 12 0 0")) " " n
  }
}')

ANO=$(printf '%s\n' "$DIAS" | head -1 | cut -d' ' -f2)
DIAS=$(printf '%s\n' "$DIAS" | tail -n +2)
TOTAL=$(printf '%s\n' "$DIAS" | awk 'NF {s += $2; d++} END {printf "%d commits em %d dias", s, d}')

# --simular: a grade passou na validação; mostra o que seria criado, sem tocar no git.
if [ "$MODO" = "simular" ]; then
  echo "$ANO: $TOTAL"
  exit 0
fi

# --previa: o desenho em texto (·░▒▓█) e, se pedido, num HTML com as cores do GitHub.
if [ "$MODO" = "previa" ]; then
  tr -d '\r' < "$GRADE" | gawk -v ano="$ANO" -v total="$TOTAL" -v html="$HTML" -v titulo="$NOME" "$AWK_COMUM"'
  /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
  { sub(/[[:space:]]+$/, ""); if (++L <= 7) linha[L] = $0 }
  END {
    inicio(ano)
    split("jan fev mar abr mai jun jul ago set out nov dez", MES, " ")
    split("dom seg ter qua qui sex sáb", DIA, " ")
    split("· ░ ▒ ▓ █", BLOCO, " ")
    split("#ebedf0 #9be9a8 #40c463 #30a14e #216e39", COR, " ")
    # Coluna (0 = primeira) em que cada mês começa.
    for (m = 1; m <= 12; m++) col[m] = int((strftime("%j", mktime(ano " " m " 1 12 0 0")) - 1 + dow0) / 7)
    topo = sprintf("%" ncol "s", "")
    for (m = 1; m <= 12; m++) topo = substr(topo, 1, col[m]) MES[m] substr(topo, col[m] + 4)
    print "    " substr(topo, 1, ncol)
    for (r = 1; r <= 7; r++) {
      s = ""
      for (c = 1; c <= ncol; c++) { ch = substr(linha[r], c, 1); s = s ((ch ~ /^[0-4]$/) ? BLOCO[ch + 1] : " ") }
      print DIA[r] " " s
    }
    print ano ": " total
    if (html == "") exit
    S = 12; E = 2; X = 34; Y = 20; larg = X + ncol * (S + E); alt = Y + 7 * (S + E)
    printf "<meta charset=\"utf-8\"><title>%s</title>\n", titulo > html
    printf "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"100%%\" viewBox=\"0 0 %d %d\" font-family=\"sans-serif\" font-size=\"11\" fill=\"#57606a\" role=\"img\"><title>%s</title>\n", larg, alt, titulo > html
    for (m = 1; m <= 12; m++) printf "<text x=\"%d\" y=\"12\">%s</text>", X + col[m] * (S + E), MES[m] > html
    for (r = 2; r <= 6; r += 2) printf "<text x=\"0\" y=\"%d\">%s</text>", Y + (r - 1) * (S + E) + 10, DIA[r] > html
    print "" > html
    for (r = 1; r <= 7; r++)
      for (c = 1; c <= ncol; c++) {
        ch = substr(linha[r], c, 1)
        if (ch ~ /^[0-4]$/) printf "<rect x=\"%d\" y=\"%d\" width=\"%d\" height=\"%d\" rx=\"2\" fill=\"%s\"/>", X + (c - 1) * (S + E), Y + (r - 1) * (S + E), S, S, COR[ch + 1] > html
      }
    print "\n</svg>" > html
    print "HTML: " html
  }'
  exit 0
fi

[ -n "$DIAS" ] || { echo "A grade não tem nenhum dia com commits." >&2; exit 1; }

if [ -n "$DESTINO" ]; then
  mkdir -p "$DESTINO"
  cd "$DESTINO"
fi

# A base do projeto guarda o código e as grades; os desenhos vão para outro repositório.
if raiz=$(git rev-parse --show-toplevel 2>/dev/null) && [ -f "$raiz/.agents/skills/desenho/gerar-commits.sh" ]; then
  echo "Esta pasta é a base do projeto (tem a skill em .agents/); os desenhos não vão para ela." >&2
  echo "Use --destino com uma pasta nova para este desenho, por exemplo: --destino ../repo-drawing-$NOME" >&2
  exit 1
fi

# Testa o .git da própria pasta: uma pasta nova dentro de outro repositório ganha o seu.
[ -e .git ] || git init -q -b main

# Um desenho por repositório: trocar um desenho não obriga a refazer os outros.
if git rev-parse -q --verify HEAD >/dev/null; then
  echo "$(pwd) já tem commits; cada desenho vai num repositório próprio." >&2
  echo "Use --destino com uma pasta nova, por exemplo: --destino ../repo-drawing-$NOME" >&2
  exit 1
fi

echo "$ANO: $TOTAL"

mkdir -p desenhos
LOG="desenhos/$NOME.log"
cp "$GRADE" "desenhos/$NOME.txt"

# README do desenho: entra no primeiro commit, sem somar um commit a mais no gráfico.
{
  echo "# $NOME"
  echo
  echo "Desenho de $ANO no gráfico de contribuições do GitHub, feito com commits de"
  echo "datas retroativas. Os commits não têm código: cada um acrescenta uma linha em"
  echo "\`$LOG\`."
  # Os comentários da grade, menos "ano:", "niveis:" e a legenda do modelo.
  descricao=$(tr -d '\r' < "$GRADE" | grep '^[[:space:]]*#' | sed 's/^[[:space:]]*#[[:space:]]*//' |
    grep -v -e '^ano:' -e '^niveis:' -e 'Domingo a Sábado, de cima para baixo' -e '^$' || true)
  [ -z "$descricao" ] || { echo; printf '%s\n' "$descricao"; }
  echo
  echo "A grade que gerou o desenho está em \`desenhos/$NOME.txt\`."
  [ -z "$BASE_URL" ] || echo "Gerado com $BASE_URL."
} > README.md
# Os commits são escritos de uma vez com git fast-import, em vez de um
# "git commit" por pixel: o histórico é o mesmo, em segundos em vez de minutos.
BLOB_README=$(git -c core.autocrlf=false hash-object -w README.md)
BLOB_GRADE=$(git -c core.autocrlf=false hash-object -w "desenhos/$NOME.txt")
IDENT=$(git var GIT_AUTHOR_IDENT | sed 's/ [0-9]* [-+][0-9]*$//')
REF=$(git symbolic-ref HEAD)

printf '%s\n' "$DIAS" | LC_ALL=C gawk -v ident="$IDENT" -v ref="$REF" -v log_="$LOG" \
  -v readme="$BLOB_README" -v grade="$BLOB_GRADE" -v grade_path="desenhos/$NOME.txt" '
function data(s) { printf "data %d\n%s", length(s), s }
{
  split($1, d, "-")
  for (i = 1; i <= $2; i++) {
    # Meio-dia com fuso fixo (-03:00, ou seja 15h UTC) evita que o commit "pule"
    # de dia no gráfico do GitHub. O minuto é o número do commit no dia.
    quando = mktime(d[1] " " d[2] " " d[3] " 15 " i " 0", 1) " -0300"
    registro = registro $1 " #" i "\n"
    print "commit " ref
    print "author " ident " " quando
    print "committer " ident " " quando
    data("pixel " $1 " (" i "/" $2 ")\n")
    if (!primeiro++) {
      print "M 100644 " readme " README.md"
      print "M 100644 " grade " " grade_path
    }
    print "M 100644 inline " log_
    data(registro)
    print ""
  }
}' | git fast-import --quiet

# Atualiza a pasta com o que acabou de entrar no histórico.
git -c core.autocrlf=false reset -q --hard

# Conferência: commits por dia no git = grade.
real=$(git log --format=%ad --date=format:%Y-%m-%d | grep "^$ANO-" | sort | uniq -c | awk '{print $2" "$1}')
if [ "$real" = "$DIAS" ]; then
  echo "OK: a contagem por dia no git bate com a grade."
else
  echo "ERRO: a contagem por dia no git não bate com a grade." >&2
  exit 1
fi
echo "Registro: $LOG. Para enviar ao GitHub: gh repo create repo-drawing-$NOME --public --source=. --remote=origin --push"
