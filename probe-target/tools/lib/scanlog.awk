# scanlog.awk — 把 tcpdump 的連入探測精簡成每日 TSV（scanlog-capture 使用）
#
# 用法：awk -v host=<主機IPv4> -v dir=<輸出目錄> [-v maxday=每日上限bytes，預設 52428800] -f scanlog.awk
# 輸入：`tcpdump -l -nn -tt` 的輸出（過濾條件已在 tcpdump 端套用）
# 輸出：<dir>/YYYY-MM-DD.log（本地日期），每行格式：
#       YYYY-MM-DDTHH:MM:SS <TAB> 來源IP <TAB> TCP|UDP|ICMP <TAB> 目的埠或 echo
# 單日檔案達到 maxday 時寫入一行 "# scanlog：已達單日上限…" 後略過當天其餘紀錄（防止掃描洪水塞爆磁碟）

BEGIN { if (maxday == "") maxday = 52428800; maxday += 0 }

function ip_of(s,    p, n) {
    sub(/:$/, "", s)
    n = split(s, p, ".")
    return p[1] "." p[2] "." p[3] "." p[4]
}
function port_of(s,    p, n) {
    sub(/:$/, "", s)
    n = split(s, p, ".")
    return (n == 5) ? p[5] : ""
}

$2 != "IP" { next }
ip_of($5) != host { next }

{
    t = int($1)
    src = ip_of($3)
    if ($6 == "Flags")                          { proto = "TCP";  dport = port_of($5) }
    else if ($6 == "ICMP")                      { if ($0 !~ / ICMP echo request/) next
                                                  proto = "ICMP"; dport = "echo" }
    else if (port_of($5) != "")                 { proto = "UDP";  dport = port_of($5) }
    else next

    file = dir "/" strftime("%Y-%m-%d", t) ".log"
    if (file != cur) {
        if (cur != "") close(cur)
        cur = file; size = 0; capped = 0
        cmd = "stat -c %s \"" file "\" 2>/dev/null"          # 服務重啟時接續當天既有大小
        if ((cmd | getline sz) > 0) size = sz + 0
        close(cmd)
    }
    if (capped) next
    line = sprintf("%s\t%s\t%s\t%s", strftime("%Y-%m-%dT%H:%M:%S", t), src, proto, dport)
    if (size + length(line) + 1 > maxday) {
        printf "# scanlog：已達單日上限 %d bytes，今天之後的紀錄略過\n", maxday >> cur
        fflush(cur); capped = 1; next
    }
    print line >> cur
    fflush(cur)
    size += length(line) + 1
}
