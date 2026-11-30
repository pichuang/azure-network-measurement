# scanlog.awk — 把 tcpdump 的連入探測精簡成每日 TSV（scanlog-capture 使用）
#
# 用法：SCANLOG_DIR=<輸出目錄> gawk -v host=<主機IPv4> [-v maxday=每日上限] -f scanlog.awk
# 輸入：`tcpdump -l -nn -tt` 的輸出（過濾條件已在 tcpdump 端套用）
# 輸出：<dir>/YYYY-MM-DD.log（本地日期），每行格式：
#       YYYY-MM-DDTHH:MM:SS <TAB> 來源IP <TAB> TCP|UDP|ICMP <TAB> 目的埠或 echo
# 單日檔案達到 maxday 時寫入一行 "# scanlog：已達單日上限…" 後略過當天其餘紀錄（防止掃描洪水塞爆磁碟）

BEGIN {
    dir = ENVIRON["SCANLOG_DIR"]
    if (maxday == "") maxday = 52428800
    n = split(existing, entries, "\n")
    for (i = 1; i <= n; i++) {
        if (split(entries[i], entry, " ") == 2) sizes[entry[1]] = entry[2] + 0
    }
}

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

    day = strftime("%Y-%m-%d", t)
    file = dir "/" day ".log"
    if (file != cur) {
        if (cur != "") close(cur)
        cur = file
    }
    if (capped[day]) next
    line = sprintf("%s\t%s\t%s\t%s", strftime("%Y-%m-%dT%H:%M:%S", t), src, proto, dport)
    if (sizes[day] + length(line) + 1 > maxday) {
        printf "# scanlog：已達單日上限 %d bytes，今天之後的紀錄略過\n", maxday >> cur
        fflush(cur); capped[day] = 1; next
    }
    print line >> cur
    fflush(cur)
    sizes[day] += length(line) + 1
}
