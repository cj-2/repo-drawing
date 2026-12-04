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
#   bash <pasta-da-skill>/gerar-commits.sh --destino ../repo-drawing-result barco-2021.txt peixe-2022.txt
#
# Os desenhos ficam todos num repositório só, um por ano. Uma ou mais grades
# podem ir de uma vez; o script recusa um ano que já tenha commits no destino.
# Os commits são escritos com git fast-import, em segundos, então trocar um
# desenho é gerar todas as grades de novo numa pasta nova. O primeiro commit de
# cada desenho leva o README.md (com todos os desenhos em texto) e uma cópia da
# grade.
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

USO="Uso: bash gerar-commits.sh [--destino <pasta>] <grade.txt>...  |  --simular <grade.txt>...  |  --previa <grade.txt> [saida.html]  |  --modelo <ano>"
DESTINO=""
MODO="commits"
HTML=""
case "${1:-}" in
  --destino) DESTINO="${2:?$USO}"; shift 2 ;;
  --simular) MODO="simular"; shift ;;
  --previa) MODO="previa"; HTML="${3:-}"; set -- "${2:?$USO}" ;;
esac
[ $# -gt 0 ] || { echo "$USO" >&2; exit 1; }
# Caminhos absolutos: com --destino, o script muda de pasta antes de criar os commits.
GRADES=()
for arg in "$@"; do
  [ -f "$arg" ] || { echo "Grade não encontrada: $arg" >&2; exit 1; }
  GRADES+=("$(cd "$(dirname "$arg")" && pwd)/$(basename "$arg")")
done
# A base do projeto, se o script estiver nela: usada no README do resultado.
DIR_SKILL="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE_URL=""
if raiz=$(git -C "$DIR_SKILL" rev-parse --show-toplevel 2>/dev/null) && [ -f "$raiz/.agents/skills/desenho/gerar-commits.sh" ]; then
  BASE_URL=$(git -C "$raiz" remote get-url origin 2>/dev/null | sed 's/\.git$//' || true)
fi

# Lê e valida a grade. Saída: "ano AAAA" e depois "AAAA-MM-DD N" por dia com commits.
ler_grade() {
tr -d '\r' < "$1" | gawk -v arq="$(basename "$1")" "$AWK_COMUM"'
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
}'
}

total() { printf '%s\n' "$1" | awk 'NF {s += $2; d++} END {printf "%d commits em %d dias", s, d}'; }

# Lê e valida todas as grades antes de tocar no git.
declare -A ANO_DE DIAS_DE
for g in "${GRADES[@]}"; do
  saida=$(ler_grade "$g")
  ANO_DE[$g]=$(printf '%s\n' "$saida" | head -1 | cut -d' ' -f2)
  DIAS_DE[$g]=$(printf '%s\n' "$saida" | tail -n +2)
done

# --simular: as grades passaram na validação; mostra o que seria criado, sem git.
if [ "$MODO" = "simular" ]; then
  for g in "${GRADES[@]}"; do echo "${ANO_DE[$g]}: $(total "${DIAS_DE[$g]}")"; done
  exit 0
fi

GRADE="${GRADES[0]}"
NOME=$(basename "$GRADE" .txt)
ANO="${ANO_DE[$GRADE]}"
TOTAL=$(total "${DIAS_DE[$GRADE]}")

# Desenha uma grade em texto (·░▒▓█, com os meses em cima) e, se houver um
# caminho de HTML, grava também um <svg> com as cores do GitHub.
# Uso: desenhar <grade> <ano> <total ou vazio> <html ou vazio>
desenhar() {
  tr -d '' < "$1" | gawk -v ano="$2" -v total="$3" -v html="$4" -v titulo="$(basename "$1" .txt)" "$AWK_COMUM"'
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
    if (total != "") print ano ": " total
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
}

# A descrição de uma grade: os comentários, menos "ano:", "niveis:" e a legenda do modelo.
descricao() {
  tr -d '' < "$1" | grep '^[[:space:]]*#' | sed 's/^[[:space:]]*#[[:space:]]*//' |
    grep -v -e '^ano:' -e '^niveis:' -e 'Domingo a Sábado, de cima para baixo' -e '^$' || true
}

# --previa: o desenho em texto e, se pedido, num HTML com as cores do GitHub.
if [ "$MODO" = "previa" ]; then
  desenhar "$GRADE" "$ANO" "$TOTAL" "$HTML"
  exit 0
fi

# O GitHub soma os commits de cada dia: só um desenho por ano.
ORDEM=()
while read -r ano g; do ORDEM+=("$g"); done < <(for g in "${GRADES[@]}"; do echo "${ANO_DE[$g]} $g"; done | sort -n)
anos=$(for g in "${GRADES[@]}"; do echo "${ANO_DE[$g]}"; done | sort | uniq -d)
[ -z "$anos" ] || { echo "Duas grades para o mesmo ano: $anos. Escolha uma." >&2; exit 1; }
for g in "${GRADES[@]}"; do
  [ -n "${DIAS_DE[$g]}" ] || { echo "A grade $(basename "$g") não tem nenhum dia com commits." >&2; exit 1; }
done

if [ -n "$DESTINO" ]; then
  mkdir -p "$DESTINO"
  cd "$DESTINO"
fi

# A base do projeto guarda o código e as grades; os desenhos vão para outro repositório.
if raiz=$(git rev-parse --show-toplevel 2>/dev/null) && [ -f "$raiz/.agents/skills/desenho/gerar-commits.sh" ]; then
  echo "Esta pasta é a base do projeto (tem a skill em .agents/); os desenhos não vão para ela." >&2
  echo "Use --destino com a pasta dos desenhos, por exemplo: --destino ../repo-drawing-result" >&2
  exit 1
fi

# Testa o .git da própria pasta: uma pasta nova dentro de outro repositório ganha o seu.
[ -e .git ] || git init -q -b main

PAI=""
if git rev-parse -q --verify HEAD >/dev/null; then
  PAI=$(git rev-parse HEAD)
  for g in "${ORDEM[@]}"; do
    ja=$(git log --format=%ad --date=format:%Y | grep -c "^${ANO_DE[$g]}$" || true)
    if [ "$ja" -gt 0 ]; then
      echo "Já existem $ja commits em ${ANO_DE[$g]} neste repositório; o desenho ficaria misturado." >&2
      echo "Escolha outro ano ou gere todos os desenhos numa pasta nova (veja o README)." >&2
      exit 1
    fi
  done
fi

for g in "${ORDEM[@]}"; do echo "${ANO_DE[$g]}: $(total "${DIAS_DE[$g]}") ($(basename "$g"))"; done

mkdir -p desenhos

# README do resultado, com a prévia em texto de cada desenho que está em
# desenhos/. É refeito a cada desenho e entra no primeiro commit dele, com a
# data do desenho: nenhum commit com a data de hoje.
escrever_readme() {
  {
    echo "# $(basename "$(pwd)")"
    echo
    echo "Desenhos no gráfico de contribuições do GitHub, feitos com commits de datas"
    echo "retroativas, um desenho por ano. Os commits não têm código: cada um acrescenta"
    echo "uma linha em \`desenhos/<desenho>.log\`, e a grade de cada desenho está em"
    echo "\`desenhos/<desenho>.txt\`."
    [ -z "$BASE_URL" ] || { echo; echo "Gerado com $BASE_URL."; }
    for d in desenhos/*.txt; do
      [ -f "$d" ] || continue
      saida=$(ler_grade "$d" 2>/dev/null) || continue
      echo "$(printf '%s\n' "$saida" | head -1 | cut -d' ' -f2) $d"
    done | sort -n | while read -r ano d; do
      echo
      echo "## $ano: $(basename "$d" .txt)"
      desc=$(descricao "$d")
      [ -z "$desc" ] || { echo; printf '%s\n' "$desc"; }
      echo
      echo '```text'
      desenhar "$d" "$ano" "" ""
      echo '```'
      echo
      echo "$(total "$(ler_grade "$d" | tail -n +2)")."
    done
  } > README.md
}
IDENT=$(git var GIT_AUTHOR_IDENT | sed 's/ [0-9]* [-+][0-9]*$//')
REF=$(git symbolic-ref HEAD)

# Os commits são escritos de uma vez com git fast-import, em vez de um
# "git commit" por pixel: o histórico é o mesmo, em segundos em vez de minutos.
for g in "${ORDEM[@]}"; do
  nome=$(basename "$g" .txt)
  cp "$g" "desenhos/$nome.txt"
  blob=$(git -c core.autocrlf=false hash-object -w "desenhos/$nome.txt")
  escrever_readme
  BLOB_README=$(git -c core.autocrlf=false hash-object -w README.md)
  printf '%s\n' "${DIAS_DE[$g]}" | LC_ALL=C gawk -v ident="$IDENT" -v ref="$REF" -v log_="desenhos/$nome.log" \
    -v pai="$PAI" -v readme="$BLOB_README" -v grade="$blob" -v grade_path="desenhos/$nome.txt" '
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
        if (pai != "") print "from " pai
        if (readme != "") print "M 100644 " readme " README.md"
        print "M 100644 " grade " " grade_path
      }
      print "M 100644 inline " log_
      data(registro)
      print ""
    }
  }'
  PAI=""
done | git fast-import --quiet

# Atualiza a pasta com o que acabou de entrar no histórico.
git -c core.autocrlf=false reset -q --hard

# Conferência: commits por dia no git = grade, para cada desenho.
for g in "${ORDEM[@]}"; do
  ano="${ANO_DE[$g]}"
  real=$(git log --format=%ad --date=format:%Y-%m-%d | grep "^$ano-" | sort | uniq -c | awk '{print $2" "$1}')
  if [ "$real" = "${DIAS_DE[$g]}" ]; then
    echo "OK: $ano bate com a grade $(basename "$g")."
  else
    echo "ERRO: a contagem por dia de $ano não bate com a grade $(basename "$g")." >&2
    exit 1
  fi
done
echo "Para enviar ao GitHub: gh repo create $(basename "$(pwd)") --public --source=. --remote=origin --push"
