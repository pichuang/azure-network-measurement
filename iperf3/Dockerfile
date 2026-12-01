FROM ubuntu:24.04
WORKDIR /opt/anm
COPY install.sh ./
COPY lib/ ./lib/
COPY iperf3/ ./iperf3/
RUN ./install.sh iperf3 && rm -rf /var/lib/apt/lists/*
ENTRYPOINT ["/usr/bin/iperf3"]
