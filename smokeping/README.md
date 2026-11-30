# SmokePing

## Set deployment values

- Replace the example `host` addresses in [`config/Targets`](config/Targets) with your own probe targets.
- `HOST_PORT` defaults to `80`. Choose a different host port if another service uses port 80.
- To send alerts, set your own contact and mail values in [`config/General`](config/General), [`config/Alerts`](config/Alerts), and [`config/ssmtp.conf`](config/ssmtp.conf). Set `cgiurl` in `config/General` to the URL users can open.

## Start SmokePing

You need Docker with Compose. On Ubuntu, you can install it from the repository root:

```bash
bash smokeping/install-docker-ubuntu2204.sh
```

The installer doesn't add users to the `docker` group. That group grants root-equivalent access. If Docker needs `sudo`, run Compose with `sudo` instead.

From the repository root, start SmokePing on port 8080 so it can run alongside ifconfig.io on port 80:

```bash
cd smokeping
HOST_PORT=8080 docker compose up -d
docker compose ps
```

If you use `sudo`, use `sudo HOST_PORT=8080 docker compose up -d` for the start command. Omit the `HOST_PORT` assignment to use port 80. Open `http://localhost:8080/smokeping/smokeping.cgi` on the Docker host. Replace `localhost` and the port when opening the page remotely or using a different port.
