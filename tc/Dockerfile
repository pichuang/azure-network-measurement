FROM ubuntu:24.04
WORKDIR /opt/anm
COPY install.sh ./
COPY lib/ ./lib/
COPY tc/ ./tc/
RUN ./install.sh tc && rm -rf /var/lib/apt/lists/*
ENTRYPOINT ["/opt/anm/tc/run.sh"]
