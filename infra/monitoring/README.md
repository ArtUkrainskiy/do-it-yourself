# Monitoring

Optional, for any lab, from the first step on. No check needs it, and it changes no result.

```bash
./poly monitor up                    # Prometheus and Grafana: the running DB and the machine
./poly monitor up --telemetry        # the same, and a place for the traces, logs and metrics of your service
./poly monitor status                # the addresses
./poly monitor down                  # the history and your own dashboards are kept
```

| | Address | Setting in `.env` |
|---|---|---|
| Grafana, nobody has to log in | http://localhost:13000 | `POLY_GRAFANA_PORT` |
| Prometheus | http://localhost:19090 | `POLY_PROMETHEUS_PORT` |
| Jaeger (telemetry) | http://localhost:16686 | `POLY_JAEGER_PORT` |
| OTLP over HTTP, over gRPC (telemetry) | http://localhost:4318, `localhost:4317` | `POLY_OTLP_PORT`, `POLY_OTLP_GRPC_PORT` |

It takes about 0.5 GB of memory, with telemetry 0.7 GB, and a little of the processor. `./poly load` writes into the report whether it was on:
compare runs of the same kind. `./poly stop` stops it together with everything else; `./poly stop --wipe` also deletes your dashboards.

## Where to look

Start with the question, not with the tool.

| Question | Where |
|---|---|
| Is it the processor, the disk, or is everybody waiting? | *Processor of the machine*, at the top of every dashboard of a DB |
| Who waits for whom? | *Sessions: what the active ones wait for*, *The oldest transaction*, *Locks* |
| Which statement costs most? | *Where the time of the DB goes*, and the table below it. Only now `EXPLAIN` |
| Is it the DB at all, or a call to somebody else? | *What the service waits for* on the dashboard *Your service* |
| Why was this one request slow? | its trace in Jaeger; a line of the log has a link to it |
| Is it N+1? | *Calls out for one request*, or a trace with twenty equal spans |

The exporter follows the DB you start, and in an incident its database. What it asks itself is not in `pg_stat_statements`. It commits a few
transactions a second, though: that is the line you see when nothing else happens. When somebody holds a table for long, its size and its rows are missing for a while: the
exporter gives up after half a second instead of waiting with everybody else.

Your own dashboards: *New dashboard* in Grafana, they are saved there. The given ones cannot be changed, only copied; they are the files in
`dashboards/`.

## Your service

**Traces, logs, metrics: OpenTelemetry.** Take the SDK for your language ([list](https://opentelemetry.io/docs/languages/)). The ports are
the standard ones, so most SDKs need only a name:

```bash
export OTEL_SERVICE_NAME=my-service
export OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf
```

In Python, for example, without a change in the code (the libraries you use have to be among the supported ones):

```bash
pip install opentelemetry-distro opentelemetry-exporter-otlp-proto-http && opentelemetry-bootstrap -a install
opentelemetry-instrument python app.py
```

Traces are enough for the dashboard *Your service*: the collector counts requests, errors and latency from them.

In an incident the service runs in a container, and the address is already in its environment: add the SDK to `requirements.txt` and to the
`CMD` in the `Dockerfile`, then `./poly app restart`.

**Metrics: `GET /metrics`** in the format of Prometheus on port 8080. The service has to listen on `0.0.0.0`: Prometheus is in a container. On
Linux a firewall may still stand between them; OTLP does not have this problem.

## What is inside

Prometheus, Grafana, an exporter for each DB, node_exporter; with telemetry an OpenTelemetry collector, Jaeger and Loki. All of them are in
`infra/compose.yml`, with limits; `prometheus.yml`, `collector.yml` and `datasources.yml` are here. Redpanda is collected too, there is no
dashboard for it yet. Change what you like, then `./poly monitor up` again.
