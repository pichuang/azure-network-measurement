FROM ubuntu:24.04
WORKDIR /opt/anm
COPY install.sh ./
COPY lib/ ./lib/
COPY asn/ ./asn/
RUN ./install.sh asn && rm -rf /var/lib/apt/lists/*
ENTRYPOINT ["/opt/anm/asn/run.sh"]
