# report.awk — 彙整 scanlog TSV 成報表（scanreport 使用）
#
# 用法：gawk -v label=<標題> -v days=<有紀錄的天數> -f report.awk <log...>
# 輸入行：YYYY-MM-DDTHH:MM:SS <TAB> 來源IP <TAB> 協定 <TAB> 埠或 echo

BEGIN {
    FS = "\t"; TOP = 15; BAR = 40
    asnfile = ENVIRON["SCANREPORT_ASN_FILE"]
    if (asnfile != "") {
        while ((status = (getline line < asnfile)) > 0) {
            split(line, fld, "\t"); asn[fld[1]] = fld[2]; org[fld[1]] = fld[3]
        }
        if (status < 0) {
            printf "錯誤：無法讀取 ASN 快取 %s：%s\n", asnfile, ERRNO > "/dev/stderr"
            failed = 1
            exit 1
        }
        close(asnfile)
    }
}

function valid_record(    octet, i) {
    if (NF != 4 || $1 !~ /^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-5][0-9]:[0-5][0-9]$/ ||
        substr($1, 12, 2) + 0 > 23 || split($2, octet, ".") != 4) return 0
    for (i = 1; i <= 4; i++) {
        if (octet[i] !~ /^(0|[1-9][0-9]{0,2})$/ || octet[i] + 0 > 255) return 0
    }
    if ($3 == "ICMP") return $4 == "echo"
    return ($3 == "TCP" || $3 == "UDP") && $4 ~ /^(0|[1-9][0-9]{0,4})$/ && $4 + 0 <= 65535
}

valid_record() {
    ip = $2
    src[ip]++
    if (candidates) next
    total++
    pp = $3 "/" $4
    if (!((ip, pp) in seen)) { seen[ip, pp] = 1; sp[ip] = (ip in sp) ? sp[ip] SUBSEP pp : pp }
    port[pp]++
    hour[substr($1, 12, 2) + 0]++
}

# 依筆數由大到小、同筆數依名稱排序
function rank(arr, out,    k, n) {
    n = 0
    for (k in arr) out[++n] = sprintf("%012d\t%s", 999999999999 - arr[k], k)
    asort(out)
    for (k = 1; k <= n; k++) sub(/^[0-9]+\t/, "", out[k])
    return n
}

function portset(ip,    parts, n, i, s) {
    n = split(sp[ip], parts, SUBSEP)
    asort(parts)
    s = ""
    for (i = 1; i <= n && i <= 6; i++) s = s (i > 1 ? "," : "") parts[i]
    if (n > 6) s = s ",…"
    return s
}

END {
    if (failed) exit 1
    n = rank(src, r)
    if (candidates) {
        for (i = 1; i <= n && i <= TOP; i++)
            if (!(r[i] in asn)) print r[i]
        exit
    }
    if (!total) {
        printf "沒有 %s 的有效紀錄\n", label
        exit
    }
    printf "scanlog 報表：%s（共 %d 天的紀錄）\n", label, days
    printf "總筆數 %d、不重複來源 %d\n", total, n

    printf "\n── 前 %d 名來源 ──\n", TOP
    printf "%5s  %-15s  %-8s  %-24s  %s\n", "筆數", "來源IP", "ASN", "組織", "協定/埠"
    for (i = 1; i <= n && i <= TOP; i++) {
        ip = r[i]
        a = (asnfile == "") ? "-" : ((ip in asn) ? asn[ip] : "?")
        o = (asnfile == "") ? "-" : ((ip in org) ? substr(org[ip], 1, 24) : "?")
        printf "%5d  %-15s  %-8s  %-24s  %s\n", src[ip], ip, a, o, portset(ip)
    }

    printf "\n── 前 %d 名目的埠 ──\n", TOP
    printf "%5s  %s\n", "筆數", "協定/埠"
    n = rank(port, q)
    for (i = 1; i <= n && i <= TOP; i++) printf "%5d  %s\n", port[q[i]], q[i]

    printf "\n── 每小時分布 ──\n"
    max = 0; for (h = 0; h < 24; h++) if (hour[h] > max) max = hour[h]
    for (h = 0; h < 24; h++) {
        b = ""
        if (hour[h] > 0) { w = int(hour[h] * BAR / max); if (w < 1) w = 1; for (j = 0; j < w; j++) b = b "#" }
        printf "%02d  %5d  %s\n", h, hour[h], b
    }
}
