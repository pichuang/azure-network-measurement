# annotate.awk — 把 `tcpdump -l -nn -tt` 的輸出翻譯成易讀的中文說明（ipwatch 使用）
#
# 用法：gawk -v host=<主機IPv4> -v color=0|1 [-v gap=秒數] -f annotate.awk
# 輸入：tcpdump 行，可夾雜 "TICK <epoch>" 行（由 ipwatch 每 0.5 秒送入，用來判定逾時）
# 輸出：每個封包一行；探測 1 秒內沒有回應時，加印一行 NO-RESPONSE；
#       封包停止 gap 秒（預設 2）且沒有待回應探測時，印一行分隔線區分測試組；結束時印出依埠統計。

BEGIN {
    TIMEOUT = 1.0
    GAP = (gap != "") ? gap + 0 : 2
    SEP = "--------------------------------------------------------------------------------"
    if (color) {
        C_IN = "\033[36m"; C_OUT = "\033[32m"; C_WARN = "\033[1;31m"; C_RST = "\033[0m"
    }
}

function ts(t,    s, ms) {
    s = int(t)
    ms = int((t - s) * 1000)
    return strftime("%H:%M:%S", s) sprintf(".%03d", ms)
}

function emit(t, dir, proto, ports, flag, desc, c) {
    printf "%s%s  %s  %-4s %-14s %-13s %s%s\n", c, ts(t), dir, proto, ports, flag, desc, (c ? C_RST : "")
    fflush()
    if (t > last_ev) last_ev = t
    sep_done = 0
}

# 把 "a.b.c.d.port" 拆成 IP 與埠；沒有埠時 port 為空字串
function split_ep(s, out,    n, p) {
    sub(/:$/, "", s)
    n = split(s, p, ".")
    if (n == 5) { out["ip"] = p[1] "." p[2] "." p[3] "." p[4]; out["port"] = p[5] }
    else        { out["ip"] = s; out["port"] = "" }
}

function add_port(port) { if (!(port in seen_port)) { seen_port[port] = 1 } }

function flow(proto, a, b) {
    return proto SUBSEP a["ip"] SUBSEP a["port"] SUBSEP b["ip"] SUBSEP b["port"]
}

function sweep(now,    k, parts, port, proto) {
    for (k in pending) {
        if (now - pending[k] >= TIMEOUT) {
            split(k, parts, SUBSEP)
            proto = parts[1]
            port = (parts[2] == host) ? parts[3] : parts[5]
            emit(pending[k] + TIMEOUT, "⚠    ", proto, (proto == "ICMP" ? "-" : "-> " port),
                 "NO-RESPONSE", "無回應（可能被 UFW 丟棄）", C_WARN)
            if (proto == "ICMP") echo_miss++
            else noresp[port]++
            delete pending[k]
        }
    }
}

# tcpdump 的單行 ICMP 摘要沒有原 UDP 來源埠，只在候選唯一時配對。
function udp_unreachable(remote, local_ip, port,    k, parts, candidate) {
    for (k in pending) {
        split(k, parts, SUBSEP)
        if (parts[1] == "UDP" && parts[2] == remote && parts[4] == local_ip && parts[5] == port) {
            if (candidate != "") return
            candidate = k
        }
    }
    if (candidate != "") delete pending[candidate]
}

$1 == "TICK" {
    now = $2 + 0
    sweep(now)
    # 一組測試結束：閒置超過 GAP 秒、沒有待回應的探測，且本段閒置尚未印過分隔線
    if (last_ev > 0 && !sep_done && now - last_ev >= GAP && length(pending) == 0) {
        print SEP; fflush(); sep_done = 1
    }
    next
}

$2 != "IP" { next }

{
    t = $1 + 0
    sweep(t)
    split_ep($3, src); split_ep($5, dst)
    inbound = (dst["ip"] == host)
    dir = inbound ? "← IN " : "→ OUT"
    c = inbound ? C_IN : C_OUT
}

# ---- TCP ----
$6 == "Flags" {
    f = $7; gsub(/[\[\],]/, "", f)
    ports = src["port"] " -> " dst["port"]
    hport = inbound ? dst["port"] : src["port"]
    key = flow("TCP", src, dst)
    add_port(hport)
    if (f == "S") {
        label = "SYN"; desc = "連線請求"
        if (key in pending) desc = "連線請求（重送）"
        pending[key] = t
        syn[hport]++
    } else if (f == "S.") {
        label = "SYN-ACK"; desc = "主機已回應"
        reply = flow("TCP", dst, src)
        delete pending[reply]
        synack[hport]++; synack_sent[reply] = 1
    } else if (f ~ /R/) {
        label = "RST"; desc = "連線被重設"
        delete pending[flow("TCP", dst, src)]
        rst[hport]++
    } else if (f ~ /F/) {
        label = "FIN"; desc = "結束連線"
    } else if (f ~ /P/) {
        label = "PSH"; desc = "傳送資料"
    } else if (f == ".") {
        label = "ACK"; desc = "確認"
        if (key in synack_sent) { desc = "三向交握完成"; delete synack_sent[key] }
    } else {
        label = f; desc = "TCP"
    }
    emit(t, dir, "TCP", ports, label, desc, c)
    next
}

# ---- UDP ----（tcpdump 解碼 DNS 等協定時不會印 "UDP,"，因此以「有埠號且非 TCP／ICMP」判定）
$6 == "UDP," || $6 ~ /^UDP/ || ($5 ~ /:$/ && dst["port"] != "" && $6 != "ICMP") {
    ports = src["port"] " -> " dst["port"]
    hport = inbound ? dst["port"] : src["port"]
    add_port(hport)
    if (inbound) {
        pending[flow("UDP", src, dst)] = t
        udp[hport]++
        label = "UDP-PROBE"; desc = "UDP 探測"
    } else {
        delete pending[flow("UDP", dst, src)]
        label = "UDP-REPLY"; desc = "UDP 回應"
    }
    emit(t, dir, "UDP", ports, label, desc, c)
    next
}

# ---- ICMP ----
$6 == "ICMP" {
    msg = $0; sub(/^.* ICMP /, "", msg); sub(/, length [0-9]+$/, "", msg)
    ports = "-"
    if (msg ~ /^echo request/) {
        label = "ECHO-REQUEST"; desc = "ping 請求"; echo_req++
        if (match(msg, /^echo request, id ([0-9]+), seq ([0-9]+)/, echo))
            pending["ICMP", src["ip"], echo[1] ":" echo[2], dst["ip"], "-"] = t
    } else if (msg ~ /^echo reply/) {
        label = "ECHO-REPLY"; desc = "ping 回應"; echo_rep++
        if (match(msg, /^echo reply, id ([0-9]+), seq ([0-9]+)/, echo))
            delete pending["ICMP", dst["ip"], echo[1] ":" echo[2], src["ip"], "-"]
    } else if (match(msg, /udp port ([0-9]+) unreachable/, unreachable)) {
        p = unreachable[1]
        ports = "udp/" p
        label = "PORT-UNREACH"; desc = "traceroute 抵達終點（port unreachable）"
        if (!inbound) { udp_unreachable(dst["ip"], src["ip"], p); unreach[p]++; add_port(p) }
    } else if (msg ~ /time exceeded/) {
        label = "TTL-EXCEEDED"; desc = "TTL 逾時"
    } else {
        label = "ICMP"; desc = msg
    }
    emit(t, dir, "ICMP", ports, label, desc, c)
    next
}

END {
    printf "\n── 依埠統計（主機 %s）──\n", host
    printf "%-6s %4s %8s %4s %4s %13s %8s\n", "PORT", "SYN", "SYN-ACK", "RST", "UDP", "ICMP-UNREACH", "NO-RESP"
    n = 0
    for (p in seen_port) list[++n] = p + 0
    asort(list)
    for (i = 1; i <= n; i++) {
        p = list[i]
        printf "%-6s %4d %8d %4d %4d %13d %8d\n", p, syn[p], synack[p], rst[p], udp[p], unreach[p], noresp[p]
    }
    printf "ping：echo-request %d、echo-reply %d", echo_req, echo_rep
    if (echo_miss) printf "、NO-RESPONSE %d", echo_miss
    print ""
}
