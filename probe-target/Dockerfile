FROM ubuntu:24.04
WORKDIR /opt/anm
COPY install.sh ./
COPY lib/ ./lib/
COPY probe-target/ ./probe-target/
RUN ./install.sh probe-target && rm -rf /var/lib/apt/lists/*
ENTRYPOINT ["/opt/anm/probe-target/run.sh"]
