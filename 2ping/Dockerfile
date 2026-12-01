FROM ubuntu:24.04
WORKDIR /opt/anm
COPY install.sh ./
COPY lib/ ./lib/
COPY 2ping/ ./2ping/
RUN ./install.sh 2ping && rm -rf /var/lib/apt/lists/*
ENTRYPOINT ["/usr/bin/2ping"]
