FROM ubuntu:24.04
WORKDIR /opt/anm
COPY install.sh ./
COPY lib/ ./lib/
COPY mtr/ ./mtr/
RUN ./install.sh mtr && rm -rf /var/lib/apt/lists/*
ENTRYPOINT ["/opt/anm/mtr/run.sh"]
