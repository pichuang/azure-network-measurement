#!/usr/bin/env bash
# 從 probe-target 執行：bash tools/tests/run.sh
set -uo pipefail
export TZ=${TZ:-UTC} LC_ALL=C.UTF-8
[[ $EUID -eq 0 ]] || { echo "錯誤：測試擷取與檔案權限需要 root，請用 sudo 執行" >&2; exit 1; }
cd "$(dirname "$0")/.." || exit "$?"
test_dir=$(mktemp -d) || exit "$?"
trap 'rm -rf -- "$test_dir"' EXIT
pass=0; fail=0
ok(){ echo "PASS $1"; pass=$((pass+1)); }
bad(){ echo "FAIL $1"; fail=$((fail+1)); }
scratch(){ mktemp -d "$test_dir/case.XXXXXXXX"; }

test_annotate() {
  local f name out
  for f in tests/fixtures/annotate/*.in; do
    name=$(basename "$f" .in)
    if out=$(TZ=UTC gawk -v host=203.0.113.10 -v color=0 -f lib/annotate.awk "$f" 2>&1) &&
      [[ "$out" == "$(cat "tests/fixtures/annotate/$name.expected")" ]]; then ok "annotate/$name"
    else bad "annotate/$name"; diff <(echo "$out") "tests/fixtures/annotate/$name.expected" | head -10; fi
  done
}

test_gap() {
  # gap 調大時，同一份樣本不應出現分隔線
  local out
  if out=$(TZ=UTC gawk -v host=203.0.113.10 -v color=0 -v gap=10 -f lib/annotate.awk tests/fixtures/annotate/separator.in) &&
    [[ "$out" != *--------* ]]; then ok "annotate/gap-override"; else bad "annotate/gap-override"; fi
}

test_args() {
  # 參數錯誤必須 exit 2、stderr 含「用法」，而且不能呼叫 tcpdump
  local tmp marker a rc err
  local -a args
  tmp=$(scratch) || exit "$?"
  marker="$tmp/tcpdump-called"
  printf '#!/bin/sh\ntouch "%s"\n' "$marker" > "$tmp/tcpdump"; chmod +x "$tmp/tcpdump"
  for a in "" "999.0.2.1" "2001:db8::1" "192.0.2.1 70000" "192.0.2.1 abc" "192.0.2"; do
    read -r -a args <<< "$a"
    err=$(PATH="$tmp:$PATH" ./ipwatch "${args[@]}" 2>&1 >/dev/null); rc=$?
    if [[ $rc == 2 && "$err" == *用法* && ! -e "$marker" ]]; then ok "args/'$a'"
    else bad "args/'$a' (rc=$rc, tcpdump_called=$([[ -e $marker ]] && echo yes || echo no))"; fi
  done
}

test_scanlog() {
  # 每個樣本輸出到暫存目錄，逐檔比對 expected.d
  local f name tmp
  for f in tests/fixtures/scanlog/*.in; do
    name=$(basename "$f" .in); tmp=$(scratch) || exit "$?"
    local maxday=52428800; [[ $name == cap ]] && maxday=100
    if TZ=UTC LC_ALL=C SCANLOG_DIR="$tmp" gawk -v host=203.0.113.10 -v maxday="$maxday" -f lib/scanlog.awk "$f" 2>"$tmp/.err" &&
      diff -r --exclude=.err "$tmp" "tests/fixtures/scanlog/$name.expected.d" >/dev/null 2>&1 && [[ ! -s $tmp/.err ]]; then ok "scanlog/$name"
    else bad "scanlog/$name"; diff -r --exclude=.err "$tmp" "tests/fixtures/scanlog/$name.expected.d" | head -6; cat "$tmp/.err" | head -3; fi
  done
}

test_capture_cap() {
  local tmp logs caplog bytes err rc
  tmp=$(scratch) || exit "$?"
  logs="$tmp/"'logs "with \n and $"'
  caplog="$logs/2026-12-01.log"
  mkdir -- "$logs" "$tmp/small"
  cat > "$tmp/tcpdump" <<'EOF'
#!/usr/bin/env bash
exec head -n 5 tests/fixtures/scanlog/cap.in
EOF
  chmod +x "$tmp/tcpdump"
  if PATH="$tmp:$PATH" TZ=UTC SCANLOG_MAXDAY=100 SCANLOG_HOST=203.0.113.10 SCANLOG_IFACE=lo \
    SCANLOG_DIR="$logs" ./scanlog/scanlog-capture &&
    cmp -s -- "$caplog" tests/fixtures/scanlog/cap.expected.d/2026-12-01.log &&
    bytes=$(stat -c %s -- "$caplog") && (( bytes <= 100 )); then
    ok "scanlog/cap-budget ($bytes bytes)"
  else bad "scanlog/cap-budget"; fi

  if PATH="$tmp:$PATH" TZ=UTC SCANLOG_MAXDAY=100 SCANLOG_HOST=203.0.113.10 SCANLOG_IFACE=lo \
    SCANLOG_DIR="$logs" ./scanlog/scanlog-capture &&
    cmp -s -- "$caplog" tests/fixtures/scanlog/cap.expected.d/2026-12-01.log; then
    ok "scanlog/cap-restart"
  else bad "scanlog/cap-restart"; fi

  if PATH="$tmp:$PATH" TZ=UTC SCANLOG_MAXDAY=10 SCANLOG_HOST=203.0.113.10 SCANLOG_IFACE=lo \
    SCANLOG_DIR="$tmp/small" ./scanlog/scanlog-capture && [[ ! -e $tmp/small/2026-12-01.log ]]; then
    ok "scanlog/cap-smaller-than-marker"
  else bad "scanlog/cap-smaller-than-marker"; fi

  ln -s -- "$caplog" "$tmp/small/2026-12-01.log"
  err=$(PATH="$tmp:$PATH" SCANLOG_HOST=203.0.113.10 SCANLOG_IFACE=lo SCANLOG_DIR="$tmp/small" \
    ./scanlog/scanlog-capture 2>&1); rc=$?
  if [[ $rc != 0 && $err == *符號連結* ]]; then ok "scanlog/reject-symlink"
  else bad "scanlog/reject-symlink (rc=$rc)"; fi

  cat > "$tmp/stat" <<'EOF'
#!/usr/bin/env bash
for arg; do
    [[ $arg == *.log ]] && exit 42
done
exec /usr/bin/stat "$@"
EOF
  chmod +x "$tmp/stat"
  err=$(PATH="$tmp:$PATH" SCANLOG_HOST=203.0.113.10 SCANLOG_IFACE=lo SCANLOG_DIR="$logs" \
    ./scanlog/scanlog-capture 2>&1); rc=$?
  if [[ $rc != 0 && $err == *無法取得紀錄檔大小* ]]; then ok "scanlog/stat-error"
  else bad "scanlog/stat-error (rc=$rc)"; fi
}

test_prune() {
  local tmp i d n today
  today=$(date +%F)
  # 35 天的檔案（含今天），days=30 後應剩 31 個
  tmp=$(scratch) || exit "$?"
  for i in $(seq 0 34); do d=$(date -d "-$i day" +%F); echo x > "$tmp/$d.log"; touch -d "$d 12:00" "$tmp/$d.log"; done
  ./scanlog/scanlog-prune "$tmp" 30 200
  n=$(find "$tmp" -maxdepth 1 -type f -name '*.log' -printf '.' | wc -c)
  if [[ $n == 31 && -e $tmp/$today.log && ! -e $tmp/$(date -d -31day +%F).log ]]; then ok "prune/days"
  else bad "prune/days (left $n)"; fi
  # 總量超過 1 MB：從最舊刪到 <=1 MB，今天的檔案保留（即使單獨就超過上限）
  tmp=$(scratch) || exit "$?"
  for i in 0 1 2 3; do d=$(date -d "-$i day" +%F); head -c 400000 /dev/zero > "$tmp/$d.log"; touch -d "$d 12:00" "$tmp/$d.log"; done
  ./scanlog/scanlog-prune "$tmp" 30 1
  n=$(du -cb "$tmp"/*.log | tail -1 | cut -f1)
  if [[ $n -le 1048576 && -e $tmp/$today.log && ! -e $tmp/$(date -d -3day +%F).log ]]; then ok "prune/size"
  else bad "prune/size (bytes $n)"; fi
  head -c 2000000 /dev/zero > "$tmp/$today.log"
  ./scanlog/scanlog-prune "$tmp" 30 1
  if [[ -e $tmp/$today.log ]]; then ok "prune/keep-today"; else bad "prune/keep-today"; fi
}

test_prune_invalid() {
  local tmp dir err rc mb recent old
  tmp=$(scratch) || exit "$?"
  dir="$tmp/logs"
  mkdir -- "$dir" "$dir/2020-01-03.log"
  ln -s -- "$dir" "$tmp/alias"
  touch -- "$tmp/untouched"
  ln -s -- "$tmp/untouched" "$dir/2020-01-02.log"
  head -c 2000000 /dev/zero > "$dir/2026-02-31.log"
  touch -- "$dir/not-a-date.log"
  old="$dir/2020-01-01.log"
  recent="$dir/$(date -d 'yesterday' +%F).log"
  printf 'old' > "$old"
  printf 'keep' > "$recent"
  err=$(./scanlog/scanlog-prune "$tmp/alias/" 30 1 2>&1); rc=$?
  if [[ $rc != 0 && $err == *符號連結* && -e $old ]]; then ok "prune/reject-symlink-dir"
  else bad "prune/reject-symlink-dir"; fi
  for mb in 0 -1 1.5 abc ''; do
    err=$(./scanlog/scanlog-prune "$dir" 30 "$mb" 2>&1); rc=$?
    if [[ $rc != 0 && $err == *容量上限* && -e $old ]]; then ok "prune/invalid-capacity '$mb'"
    else bad "prune/invalid-capacity '$mb'"; fi
  done
  if ./scanlog/scanlog-prune "$dir" 30 01 && [[ ! -e $old && -f $recent && -e $tmp/untouched &&
    -L $dir/2020-01-02.log && -d $dir/2020-01-03.log && -f $dir/2026-02-31.log && -f $dir/not-a-date.log ]]; then
    ok "prune/only-valid-regular-logs"
  else bad "prune/only-valid-regular-logs"; fi
}

test_report() {
  local out
  if out=$(./scanreport 2026-12-01 --no-asn --dir tests/fixtures/report/logs 2>&1 | sed 's/[[:space:]]*$//') &&
    [[ "$out" == "$(cat tests/fixtures/report/2026-12-01.expected)" ]]; then ok "report/day"
  else bad "report/day"; diff <(echo "$out") tests/fixtures/report/2026-12-01.expected | head -10; fi
}
test_missing_day() {
  local out rc
  out=$(./scanreport 2020-01-01 --no-asn --dir tests/fixtures/report/logs 2>&1); rc=$?
  if [[ $rc == 0 && "$out" == *"沒有 2020-01-01 的紀錄（目錄 $PWD/tests/fixtures/report/logs）"* ]]; then
    ok "report/missing-day-absolute-dir"
  else bad "report/missing-day-absolute-dir (rc=$rc)"; fi
  out=$(./scanreport 1999-99-99 --no-asn 2>&1); rc=$?
  if [[ $rc == 2 && "$out" == *用法* ]]; then ok "report/bad-arg"; else bad "report/bad-arg (rc=$rc)"; fi
}
test_no_asn() {
  # 只有 --asn 才可連外並寫入快取
  local tmp out ip cache
  tmp=$(scratch) || exit "$?"
  cache="$tmp/"'asn\new.tsv'
  for ((ip = 1; ip <= 15; ip++)); do
    printf '192.0.2.%d\n' "$ip" >> "$tmp/expected-ips"
    printf '2026-12-01T00:00:00\t192.0.2.%d\tTCP\t443\n' "$ip"
  done > "$tmp/2026-12-01.log"
  printf '%s\n' '# scanlog: capped' '2026-12-01T00:00:00	999.0.2.1	TCP	443' \
    '2026-12-01T00:00:00	198.51.100.7	UDP	65536' >> "$tmp/2026-12-01.log"
  cat > "$tmp/nc" <<'EOF'
#!/usr/bin/env bash
set -e
stat -c %a -- "$SCANREPORT_CACHE" > "$ASN_REQUEST.mode"
cat > "$ASN_REQUEST"
printf 'AS | IP | BGP Prefix | CC | Registry | Allocated | AS Name\n'
printf '64500 | 192.0.2.1 | 192.0.2.0/24 | ZZ | example | 2001-01-01 | EXAMPLE-NET\n'
EOF
  chmod +x "$tmp/nc"
  if PATH="$tmp:$PATH" ASN_REQUEST="$tmp/request" SCANREPORT_CACHE="$cache" ./scanreport 2026-12-01 --dir "$tmp" > /dev/null &&
    PATH="$tmp:$PATH" ASN_REQUEST="$tmp/request" SCANREPORT_CACHE="$cache" ./scanreport --no-asn 2026-12-01 --dir "$tmp" > /dev/null &&
    [[ ! -e $tmp/request && ! -e $cache ]]; then ok "report/default-and-no-asn-offline"; else bad "report/default-and-no-asn-offline"; fi
  if out=$(PATH="$tmp:$PATH" ASN_REQUEST="$tmp/request" SCANREPORT_CACHE="$cache" ./scanreport 2026-12-01 --asn --dir "$tmp") &&
    [[ $out == *"總筆數 15、不重複來源 15"* ]] &&
    sed '1,2d; $d' "$tmp/request" | sort | cmp -s - <(sort "$tmp/expected-ips"); then
    ok "report/asn-shared-tsv-validation"
  else bad "report/asn-shared-tsv-validation"; fi
  if [[ $out == *"AS64500"*"EXAMPLE-NET"* && $(cat "$tmp/request.mode") == 600 ]] &&
    PATH="$tmp:$PATH" ASN_REQUEST="$tmp/request" SCANREPORT_CACHE="$cache" ./scanreport 2026-12-01 --asn --dir "$tmp" > /dev/null &&
    ! grep -Fxq '192.0.2.1' "$tmp/request"; then
    ok "report/asn-literal-cache-path-and-mode"
  else bad "report/asn-literal-cache-path-and-mode"; fi
}
test_range() {
  local tmp out rc
  tmp=$(scratch) || exit "$?"
  printf '%sT01:00:00\t192.0.2.5\tTCP\t80\n' "$(date +%F)" > "$tmp/$(date +%F).log"
  printf '%sT01:00:00\t192.0.2.6\tTCP\t80\n%sT02:00:00\t192.0.2.6\tTCP\t81\n' "$(date -d -2day +%F)" "$(date -d -2day +%F)" > "$tmp/$(date -d -2day +%F).log"
  printf '%sT01:00:00\t192.0.2.7\tTCP\t80\n' "$(date -d -9day +%F)" > "$tmp/$(date -d -9day +%F).log"
  out=$(./scanreport 7d --no-asn --dir "$tmp" 2>&1)
  if [[ "$out" == *"總筆數 3、不重複來源 2"* && "$out" == *"共 2 天的紀錄"* ]]; then ok "report/7d"
  else bad "report/7d"; fi
  out=$(./scanreport 08d --dir "$tmp" 2>&1); rc=$?
  if [[ $rc == 0 && $out == *"最近 8 天"* && $out == *"總筆數 3"* ]]; then ok "report/08d-decimal"
  else bad "report/08d-decimal"; fi
  out=$(./scanreport 367d --dir "$tmp" 2>&1); rc=$?
  if [[ $rc == 2 && $out == *"1 至 366 天"* ]]; then ok "report/day-bound"; else bad "report/day-bound"; fi
}

test_report_denied() {
  local tmp label out rc path
  tmp=$(scratch) || exit "$?"
  chmod 0711 -- "$test_dir" "$tmp"
  mkdir -- "$tmp/logs" "$tmp/logs/nested"
  touch -- "$tmp/logs/2026-12-01.log"
  for label in dir ancestor file; do
    case $label in
      dir) chmod 0700 -- "$tmp/logs"; path="$tmp/logs" ;;
      ancestor) path="$tmp/logs/nested" ;;
      file) chmod 0755 -- "$tmp/logs"; chmod 0600 -- "$tmp/logs/2026-12-01.log"; path="$tmp/logs" ;;
    esac
    out=$(runuser -u nobody -- ./scanreport 2026-12-01 --dir "$path" 2>&1); rc=$?
    if [[ $rc == 1 && $out == *權限不足*sudo* ]]; then ok "report/denied-$label"
    else bad "report/denied-$label (rc=$rc)"; fi
  done
}

test_ipwatch_badiface() {
  # tcpdump 起不來（介面不存在）時必須在數秒內以非 0 結束並顯示錯誤，不能靜默卡住
  local err rc
  err=$(IPWATCH_IFACE=nosuch-if0 IPWATCH_HOST=203.0.113.10 timeout 10 ./ipwatch 198.51.100.7 2>&1 >/dev/null); rc=$?
  if [[ $rc == 1 && "$err" == *tcpdump* && "$err" == *nosuch-if0* ]]; then ok "ipwatch/bad-iface"
  else bad "ipwatch/bad-iface (rc=$rc)"; fi
}
test_capture_stderr() {
  # scanlog-capture 不得丟棄 tcpdump 的錯誤輸出（交給 journal）
  local err tmp rc
  tmp=$(scratch) || exit "$?"
  err=$(SCANLOG_IFACE=nosuch-if0 SCANLOG_HOST=203.0.113.10 SCANLOG_DIR="$tmp" timeout 10 ./scanlog/scanlog-capture 2>&1 >/dev/null); rc=$?
  if [[ $rc == 1 && "$err" == *nosuch-if0* ]]; then ok "scanlog/tcpdump-error"
  else bad "scanlog/tcpdump-error (rc=$rc)"; fi
}

test_parser_errors() {
  local tmp err rc pid script pidfile args
  tmp=$(scratch) || exit "$?"
  mkdir -- "$tmp/logs"
  cat > "$tmp/tcpdump" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$$" > "$CAPTURE_PID"
exec sleep 300
EOF
  cat > "$tmp/gawk" <<'EOF'
#!/usr/bin/env bash
if [[ -n ${CAPTURE_PID:-} ]]; then
    for ((i = 0; i < 100; i++)); do
        [[ -s $CAPTURE_PID ]] && exit 42
        sleep .01
    done
    exit 43
fi
exit 42
EOF
  chmod +x "$tmp/tcpdump" "$tmp/gawk"
  for script in ipwatch scanlog/scanlog-capture; do
    args=()
    [[ $script == ipwatch ]] && args=(198.51.100.7)
    pidfile="$tmp/${script##*/}.pid"
    err=$(PATH="$tmp:$PATH" CAPTURE_PID="$pidfile" IPWATCH_IFACE=lo IPWATCH_HOST=203.0.113.10 \
      SCANLOG_IFACE=lo SCANLOG_HOST=203.0.113.10 SCANLOG_DIR="$tmp/logs" timeout 5 "./$script" "${args[@]}" 2>&1 >/dev/null); rc=$?
    if [[ $rc == 42 && $err == *"gawk exit 42"* ]] && read -r pid < "$pidfile" && ! kill -0 "$pid" 2>/dev/null; then
      ok "$script/parser-error-and-reap"
    else bad "$script/parser-error-and-reap (rc=$rc)"; fi
  done
  err=$(PATH="$tmp:$PATH" ./scanreport 2026-12-01 --dir tests/fixtures/report/logs 2>&1); rc=$?
  if [[ $rc == 42 && $err == *解析紀錄* ]]; then ok "report/parser-error"
  else bad "report/parser-error (rc=$rc)"; fi
}

test_mktemp_error() {
  local tmp tools err rc
  tmp=$(scratch) || exit "$?"
  tools=$PWD
  printf '#!/bin/sh\nexit 42\n' > "$tmp/mktemp"
  printf '#!/bin/sh\ntouch tcpdump-called\n' > "$tmp/tcpdump"
  chmod +x "$tmp/mktemp" "$tmp/tcpdump"
  touch -- "$tmp/.failed"
  err=$(cd "$tmp" && PATH="$tmp:$PATH" IPWATCH_IFACE=lo IPWATCH_HOST=203.0.113.10 \
    "$tools/ipwatch" 198.51.100.7 2>&1); rc=$?
  if [[ $rc != 0 && $err == *暫存檔* && ! -e $tmp/tcpdump-called && -e $tmp/.failed ]]; then
    ok "ipwatch/mktemp-failure"
  else bad "ipwatch/mktemp-failure (rc=$rc)"; fi
}

test_annotate
test_gap
test_ipwatch_badiface
test_capture_stderr
test_parser_errors
test_mktemp_error
test_args
test_scanlog
test_capture_cap
test_prune
test_prune_invalid
test_report
test_missing_day
test_no_asn
test_range
test_report_denied
echo "---- $pass passed, $fail failed"
[[ $fail == 0 ]]
