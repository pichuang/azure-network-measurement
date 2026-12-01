FROM ubuntu:24.04
WORKDIR /opt/anm
COPY install.sh ./
COPY lib/ ./lib/
COPY deadman/ ./deadman/
RUN ./install.sh deadman && rm -rf /var/lib/apt/lists/*
ENTRYPOINT ["/opt/anm/deadman/run.sh"]
