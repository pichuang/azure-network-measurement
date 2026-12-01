FROM ubuntu:24.04
WORKDIR /opt/anm
COPY install.sh ./
COPY lib/ ./lib/
COPY sockperf/ ./sockperf/
RUN ./install.sh sockperf && rm -rf /var/lib/apt/lists/*
ENTRYPOINT ["/usr/bin/sockperf"]
