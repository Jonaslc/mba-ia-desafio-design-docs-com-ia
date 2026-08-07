#!/usr/bin/env bash
# QA do pacote de documentação — rodar da raiz do repositório
cd "$(git rev-parse --show-toplevel)" || exit 1
falhas=0

# caminhos que o FDD PROPÕE criar (não existem hoje, e tudo bem)
PROPOSTOS='^src/worker\.ts$|^src/modules/webhooks|^prisma/migrations/[0-9]+_webhook'

echo "== 1. quantidade de ADRs (esperado: 5 a 8) =="
n=$(ls docs/adrs/ADR-*.md 2>/dev/null | wc -l)
echo "   $n ADRs"
[ "$n" -ge 5 ] && [ "$n" -le 8 ] || { echo "   ✗ fora da faixa"; falhas=$((falhas+1)); }

echo "== 2. nomenclatura ADR-NNN-kebab-case =="
ls docs/adrs/ | grep -v '^README.md$' | grep -vE '^ADR-[0-9]{3}-[a-z0-9-]+\.md$' \
  && { echo "   ✗ nomes fora do padrão acima"; falhas=$((falhas+1)); }

echo "== 3. seções obrigatórias em cada ADR =="
shopt -s nullglob
for f in docs/adrs/ADR-*.md; do
  for s in Status Contexto Decisão Alternativas Consequências; do
    grep -qi "$s" "$f" || { echo "   ✗ $f sem seção '$s'"; falhas=$((falhas+1)); }
  done
done

echo "== 4. caminhos de código citados que não existem (ignorando os propostos) =="
# o lookbehind evita casar nomes de pacote npm como "@prisma/client"
grep -ohP '(?<![@\w-])(src|prisma|tests)/[A-Za-z0-9_./-]+' docs/*.md docs/adrs/*.md README.md 2>/dev/null \
  | sed 's/[.,)]*$//' | sort -u | grep -vE "$PROPOSTOS" \
  | while read -r p; do [ -e "$p" ] || echo "   ✗ INEXISTENTE: $p"; done

echo "== 5. timestamps citados que não existem na transcrição =="
grep -ohE '\[[0-9]{2}:[0-9]{2}\]' docs/*.md docs/adrs/*.md README.md 2>/dev/null | sort -u \
  | while read -r t; do grep -qF "$t" TRANSCRICAO.md || echo "   ✗ INVENTADO: $t"; done

echo "== 5b. pares timestamp+falante que não batem com a transcrição =="
# o check 5 só prova que o minuto existe. Este prova que a fala é daquele participante
# naquele minuto, que foi o erro real encontrado na Fase 4 ("[09:33] Larissa" em vez de "[09:32]").
pares=$(grep -ohP '\[\d{2}:\d{2}\]`? (Larissa|Marcos|Bruno|Diego|Sofia)' \
          docs/*.md docs/adrs/*.md README.md 2>/dev/null | tr -d '`' | sort -u \
        | while read -r t nome; do
            grep -qF "$t $nome:" TRANSCRICAO.md || echo "   ✗ PAR INEXISTENTE: $t $nome"
          done)
[ -n "$pares" ] && { echo "$pares"; falhas=$((falhas+1)); } || echo "   ✓ todos conferem"

echo "== 6. tracker: proporção de linhas com fonte TRANSCRICAO (meta ≥70%) =="
linhas=$(grep -cE '^\|' docs/TRACKER.md)
tr_ok=$(grep -cE '\[[0-9]{2}:[0-9]{2}\] (Larissa|Marcos|Bruno|Diego|Sofia)' docs/TRACKER.md)
cod=$(grep -c 'CODIGO' docs/TRACKER.md)
echo "   $linhas linhas de tabela | $tr_ok com timestamp válido | $cod com fonte CODIGO (meta ≥5)"

echo "== 7. matriz de erros usa prefixo WEBHOOK_ =="
grep -c 'WEBHOOK_' docs/FDD.md

echo "== 8. RFC referencia ≥2 ADRs por link =="
grep -oE '\(\.?/?(docs/)?adrs/ADR-[0-9]{3}[^)]*\)' docs/RFC.md | sort -u | wc -l

echo "== 9. nenhum arquivo de código foi tocado =="
git status --porcelain src/ prisma/ tests/ | grep . \
  && { echo "   ✗ CÓDIGO ALTERADO — reverter"; falhas=$((falhas+1))
     } || echo "   ✓ intacto"

echo "== 10. travessão '—' nos documentos entregues (regra de estilo: zero) =="
# blocos de código são ignorados: reproduzir um prompt literalmente é citação, não prosa,
# e reescrever a citação para passar no check faria o README mentir sobre o prompt usado.
tv=$(for f in docs/PRD.md docs/RFC.md docs/FDD.md docs/TRACKER.md docs/adrs/*.md README.md; do
       [ -e "$f" ] || continue
       n=$(awk '/^```/ {dentro = !dentro; next} !dentro' "$f" | grep -c '—')
       [ "$n" -gt 0 ] && echo "$f: $n"
     done)
[ -n "$tv" ] && { echo "$tv" | sed 's/^/   ✗ /'; falhas=$((falhas+1)); } || echo "   ✓ nenhum"

echo; echo "falhas estruturais: $falhas"
