#!/usr/bin/env bash
# 從 probe-target 執行：bash tools/tests/run.sh
set -u
cd "$(dirname "$0")/.."
export TZ=Asia/Taipei LC_ALL=C.UTF-8
pass=0; fail=0
ok(){ echo "PASS $1"; pass=$((pass+1)); }
bad(){ echo "FAIL $1"; fail=$((fail+1)); }

test_annotate() {
  local f name out
  for f in tests/fixtures/annotate/*.in; do
    name=$(basename "$f" .in)
    out=$(gawk -v host=203.0.113.10 -v color=0 -f lib/annotate.awk "$f" 2>&1)
    if [[ "$out" == "$(cat "tests/fixtures/annotate/$name.expected")" ]]; then ok "annotate/$name"
    else bad "annotate/$name"; diff <(echo "$out") "tests/fixtures/annotate/$name.expected" | head -10; fi
  done
}

test_gap() {
  # gap 調大時，同一份樣本不應出現分隔線
  local out
  out=$(gawk -v host=203.0.113.10 -v color=0 -v gap=10 -f lib/annotate.awk tests/fixtures/annotate/separator.in)
  [[ "$out" != *--------* ]] && ok "annotate/gap-override" || bad "annotate/gap-override"
}

test_args() {
  # 參數錯誤必須 exit 2、stderr 含「用法」，而且不能呼叫 tcpdump
  local tmp marker a rc err
  tmp=$(mktemp -d); marker="$tmp/tcpdump-called"
  printf '#!/bin/sh\ntouch "%s"\n' "$marker" > "$tmp/tcpdump"; chmod +x "$tmp/tcpdump"
  for a in "" "999.0.2.1" "2001:db8::1" "192.0.2.1 70000" "192.0.2.1 abc" "192.0.2"; do
    err=$(PATH="$tmp:$PATH" ./ipwatch $a 2>&1 >/dev/null); rc=$?
    if [[ $rc == 2 && "$err" == *用法* && ! -e "$marker" ]]; then ok "args/'$a'"
    else bad "args/'$a' (rc=$rc, tcpdump_called=$([[ -e $marker ]] && echo yes || echo no))"; fi
  done
  rm -rf "$tmp"
}

test_scanlog() {
  # 每個樣本輸出到暫存目錄，逐檔比對 expected.d
  local f name tmp
  for f in tests/fixtures/scanlog/*.in; do
    name=$(basename "$f" .in); tmp=$(mktemp -d)
    local maxday=52428800; [[ $name == cap ]] && maxday=100
    LC_ALL=C SCANLOG_DIR="$tmp" gawk -v host=203.0.113.10 -v maxday=$maxday -f lib/scanlog.awk "$f" 2>"$tmp/.err"
    if diff -r --exclude=.err "$tmp" "tests/fixtures/scanlog/$name.expected.d" >/dev/null 2>&1 && [[ ! -s $tmp/.err ]]; then ok "scanlog/$name"
    else bad "scanlog/$name"; diff -r --exclude=.err "$tmp" "tests/fixtures/scanlog/$name.expected.d" | head -6; cat "$tmp/.err" | head -3; fi
    rm -rf "$tmp"
  done
}

test_prune() {
  local tmp i d n today
  today=$(date +%F)
  # 35 天的檔案（含今天），days=30 後應剩 31 個
  tmp=$(mktemp -d)
  for i in $(seq 0 34); do d=$(date -d "-$i day" +%F); echo x > "$tmp/$d.log"; touch -d "$d 12:00" "$tmp/$d.log"; done
  ./scanlog/scanlog-prune "$tmp" 30 200
  n=$(ls "$tmp"/*.log | wc -l)
  [[ $n == 31 && -e $tmp/$today.log && ! -e $tmp/$(date -d -31day +%F).log ]] && ok "prune/days" || bad "prune/days (left $n)"
  rm -rf "$tmp"
  # 總量超過 1 MB：從最舊刪到 <=1 MB，今天的檔案保留（即使單獨就超過上限）
  tmp=$(mktemp -d)
  for i in 0 1 2 3; do d=$(date -d "-$i day" +%F); head -c 400000 /dev/zero > "$tmp/$d.log"; touch -d "$d 12:00" "$tmp/$d.log"; done
  ./scanlog/scanlog-prune "$tmp" 30 1
  n=$(du -cb "$tmp"/*.log | tail -1 | cut -f1)
  [[ $n -le 1048576 && -e $tmp/$today.log && ! -e $tmp/$(date -d -3day +%F).log ]] && ok "prune/size" || bad "prune/size (bytes $n)"
  head -c 2000000 /dev/zero > "$tmp/$today.log"
  ./scanlog/scanlog-prune "$tmp" 30 1
  [[ -e $tmp/$today.log ]] && ok "prune/keep-today" || bad "prune/keep-today"
  rm -rf "$tmp"
}

test_report() {
  local out
  out=$(./scanreport 2026-12-01 --no-asn --dir tests/fixtures/report/logs 2>&1 | sed 's/[[:space:]]*$//')
  if [[ "$out" == "$(cat tests/fixtures/report/2026-12-01.expected)" ]]; then ok "report/day"
  else bad "report/day"; diff <(echo "$out") tests/fixtures/report/2026-12-01.expected | head -10; fi
}
test_missing_day() {
  local out rc
  out=$(./scanreport 2020-01-01 --no-asn --dir tests/fixtures/report/logs 2>&1); rc=$?
  [[ $rc == 0 && "$out" == *"沒有 2020-01-01 的紀錄"* ]] && ok "report/missing-day" || bad "report/missing-day (rc=$rc)"
  out=$(./scanreport 1999-99-99 --no-asn 2>&1); rc=$?
  [[ $rc == 2 && "$out" == *用法* ]] && ok "report/bad-arg" || bad "report/bad-arg (rc=$rc)"
}
test_no_asn() {
  # 只有 --asn 才可連外並寫入快取
  local tmp out
  tmp=$(mktemp -d)
  printf '#!/bin/sh\ntouch "%s/nc-called"\ncat >/dev/null\nprintf "AS      | IP               | BGP Prefix          | CC | Registry | Allocated  | AS Name\\n64500   | 203.0.113.9      | 203.0.113.0/24      | TW | apnic    | 2001-01-01 | EXAMPLE-NET Example Org, TW\\n"\n' "$tmp" > "$tmp/nc"; chmod +x "$tmp/nc"
  PATH="$tmp:$PATH" ./scanreport 2026-12-01 --no-asn --dir tests/fixtures/report/logs >/dev/null 2>&1
  [[ ! -e $tmp/nc-called ]] && ok "report/no-asn-offline" || bad "report/no-asn-offline"
  out=$(PATH="$tmp:$PATH" SCANREPORT_CACHE="$tmp/asn.tsv" ./scanreport 2026-12-01 --asn --dir tests/fixtures/report/logs 2>&1)
  [[ -e $tmp/nc-called && "$out" == *"AS64500"*"EXAMPLE-NET"* ]] && ok "report/asn-lookup" || bad "report/asn-lookup"
  rm -f "$tmp/nc-called"
  out=$(PATH="$tmp:$PATH" SCANREPORT_CACHE="$tmp/asn.tsv" ./scanreport 2026-12-01 --asn --dir tests/fixtures/report/logs 2>&1)
  # 快取有 203.0.113.9，但其餘兩個 IP 仍未快取會再查；確認快取那筆有寫入
  grep -q $'^203.0.113.9\t' "$tmp/asn.tsv" && ok "report/asn-cache" || bad "report/asn-cache"
  rm -rf "$tmp"
}
test_range() {
  local tmp out
  tmp=$(mktemp -d)
  printf '%sT01:00:00\t192.0.2.5\tTCP\t80\n' "$(date +%F)" > "$tmp/$(date +%F).log"
  printf '%sT01:00:00\t192.0.2.6\tTCP\t80\n%sT02:00:00\t192.0.2.6\tTCP\t81\n' "$(date -d -2day +%F)" "$(date -d -2day +%F)" > "$tmp/$(date -d -2day +%F).log"
  printf '%sT01:00:00\t192.0.2.7\tTCP\t80\n' "$(date -d -9day +%F)" > "$tmp/$(date -d -9day +%F).log"
  out=$(./scanreport 7d --no-asn --dir "$tmp" 2>&1)
  [[ "$out" == *"總筆數 3、不重複來源 2"* && "$out" == *"共 2 天的紀錄"* ]] && ok "report/7d" || bad "report/7d"
  rm -rf "$tmp"
}

test_ipwatch_badiface() {
  # tcpdump 起不來（介面不存在）時必須在數秒內以非 0 結束並顯示錯誤，不能靜默卡住
  local err rc
  err=$(IPWATCH_IFACE=nosuch-if0 IPWATCH_HOST=203.0.113.10 timeout 10 ./ipwatch 198.51.100.7 2>&1 >/dev/null); rc=$?
  [[ $rc == 1 && "$err" == *tcpdump* && "$err" == *nosuch-if0* ]] && ok "ipwatch/bad-iface" || bad "ipwatch/bad-iface (rc=$rc)"
}
test_capture_stderr() {
  # scanlog-capture 不得丟棄 tcpdump 的錯誤輸出（交給 journal）
  local err tmp
  tmp=$(mktemp -d)
  err=$(SCANLOG_IFACE=nosuch-if0 SCANLOG_HOST=203.0.113.10 SCANLOG_DIR="$tmp" timeout 10 ./scanlog/scanlog-capture 2>&1 >/dev/null)
  [[ "$err" == *nosuch-if0* ]] && ok "scanlog/capture-stderr" || bad "scanlog/capture-stderr"
  rmdir "$tmp"
}

test_annotate
test_gap
test_ipwatch_badiface
test_capture_stderr
test_args
test_scanlog
test_prune
test_report
test_missing_day
test_no_asn
test_range
echo "---- $pass passed, $fail failed"
[[ $fail == 0 ]]
