#!/bin/bash
# Suíte inteira em processos paralelos, só com o resumo. Uso: tools/play/all.sh [--house=new]
cd "$(dirname "$0")/../.." || exit 1
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT; i=0; pids=()
for part in "core places rooms diary menu sound c1_return c2_your_turn" "c3_its_turn --half=0" "c3_its_turn --half=1" "c4_who_writes c5_doll_eyes c6_ending" "full:0 full:1 continue" "full:2 full:3 full:4"; do
	i=$((i + 1))
	# shellcheck disable=SC2086
	timeout 110 godot --headless --path . --fixed-fps 60 --script tools/play/run.gd -- $part "$@" > "$out/$i.txt" 2>&1 &
	pids+=($!)
done
failed=0; for pid in "${pids[@]}"; do wait "$pid" || failed=1; done
grep -hE -A4 "^FALHA |SCRIPT ERROR|travou" "$out"/*.txt
echo "ok: $(cat "$out"/*.txt | grep -c '^ok')  falhou: $failed"
exit $failed
