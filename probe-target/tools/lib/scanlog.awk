# scanlog.awk — 把 tcpdump 的連入探測精簡成每日 TSV（scanlog-capture 使用）
#
# 用法：LC_ALL=C SCANLOG_DIR=<輸出目錄> gawk -v host=<主機IPv4> [-v maxday=每日上限] -f scanlog.awk
# 輸入：`tcpdump -l -nn -tt` 的輸出（過濾條件已在 tcpdump 端套用）
# 輸出：<dir>/YYYY-MM-DD.log（本地日期），每行格式：
#       YYYY-MM-DDTHH:MM:SS <TAB> 來源IP <TAB> TCP|UDP|ICMP <TAB> 目的埠或 echo
# 超過每日預算時寫入標記（若空間足夠），然後略過當天其餘紀錄。

BEGIN {
    dir = ENVIRON["SCANLOG_DIR"]
    if (dir == "") { print "錯誤：未設定 SCANLOG_DIR" > "/dev/stderr"; exit 1 }
    if (maxday == "") maxday = 52428800
    if (marker == "") marker = "# scanlog: capped"
    marker_size = length(marker) + 1
    n = split(existing, entries, "\n")
    for (i = 1; i <= n; i++) {
        if (split(entries[i], entry, " ") == 3) {
            sizes[entry[1]] = entry[2] + 0
            capped[entry[1]] = entry[3] + 0
        }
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
    bytes = length(line) + 1
    if (sizes[day] + bytes + marker_size > maxday) {
        if (sizes[day] + marker_size <= maxday) {
            print marker >> cur
            fflush(cur)
            sizes[day] += marker_size
        }
        capped[day] = 1
        next
    }
    print line >> cur
    fflush(cur)
    sizes[day] += bytes
}
