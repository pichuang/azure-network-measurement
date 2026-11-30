# report.awk — 彙整 scanlog TSV 成報表（scanreport 使用）
#
# 用法：awk -v label=<標題> -v days=<有紀錄的天數> -v asnfile=<ip\tASN\t組織 檔案或空字串> -f report.awk <log...>
# 輸入行：YYYY-MM-DDTHH:MM:SS <TAB> 來源IP <TAB> 協定 <TAB> 埠或 echo

BEGIN {
    FS = "\t"; TOP = 15; BAR = 40
    if (asnfile != "") {
        while ((getline line < asnfile) > 0) {
            split(line, fld, "\t"); asn[fld[1]] = fld[2]; org[fld[1]] = fld[3]
        }
        close(asnfile)
    }
}

NF >= 4 {
    total++
    ip = $2; pp = $3 "/" $4
    src[ip]++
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
    printf "scanlog 報表：%s（共 %d 天的紀錄）\n", label, days
    nsrc = 0; for (k in src) nsrc++
    printf "總筆數 %d、不重複來源 %d\n", total, nsrc

    printf "\n── 前 %d 名來源 ──\n", TOP
    printf "%5s  %-15s  %-8s  %-24s  %s\n", "筆數", "來源IP", "ASN", "組織", "協定/埠"
    n = rank(src, r)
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
