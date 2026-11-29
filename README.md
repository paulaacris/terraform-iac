# Multi-environment infrastructure with Terraform

Practice 2 – Infrastructure as Code: Terraform  
Universitat de les Illes Balears (UIB)  
Author: Paula Cristina Morro Negre

## 1. Project description

This project deploys the Pokédex application of Practice 1 using **Terraform** and the **Docker provider** (`kreuzwerker/docker`). Docker simulates a cloud: every resource (network, volume, image, container) is created from code, not by hand.

The project has seven parts, each one in its own Terraform module:

- **webapp**: a Flask app (Python) with several replicas. It shows a Pokédex of starter Pokémon and a list of "favorite Pokémon". The page shows which instance answered the request.
- **database**: a MySQL 8.0 database with a persistent volume.
- **cache**: a Redis server that keeps a copy of the favorites in memory. It is deployed only in prod.
- **loadbalancer**: an Nginx that distributes the traffic between the web instances.
- **storage**: a MinIO server that simulates AWS S3. It stores the Pokémon images that the web page shows.
- **monitoring**: Prometheus + cAdvisor (metrics), Loki + Promtail (logs) and Grafana (dashboards). Prod also has alert rules.
- **network**: a private Docker network for each environment.

The infrastructure can be deployed in two environments, **dev** and **prod**. Both can run at the same time, because every resource name contains the environment (`web-dev-1`, `web-prod-1`, `db-dev`, `db-prod`...).

## 2. Project structure

```
.
├── Makefile                    # commands to init, deploy, test and destroy
├── .gitignore                  # keeps state files and .tfvars out of git
├── app/                        # source code of the web app (from Practice 1)
│   ├── Dockerfile              # image of the web app (with healthcheck)
│   ├── requirements.txt
│   ├── app.py                  # Flask app: /, /status, /favoritos
│   └── index.html              # web page (Pokédex + instance + status + favorites)
├── enviroments/
│   ├── dev/
│   │   ├── main.tf             # which modules dev uses and with which options
│   │   ├── variables.tf        # variables that dev needs
│   │   ├── outputs.tf          # URLs shown after the deploy
│   │   └── terraform.tfvars    # values of dev (not in git)
│   └── prod/
│       ├── main.tf
│       ├── variables.tf
│       ├── outputs.tf
│       └── terraform.tfvars    # values of prod (not in git)
└── modules/                    # reusable modules, shared by dev and prod
    ├── network/
    ├── database/
    ├── cache/
    ├── webapp/
    ├── loadbalancer/
    ├── storage/
    └── monitoring/             # each module has main.tf, variables.tf and outputs.tf
```

**The modules contain the "how"** (one Docker resource set for each component) and **each environment contains the "what"** (which modules it uses and with which values). dev and prod never duplicate code, they call the same modules with different variables.

## 3. Architecture

```mermaid
flowchart LR
    U[Browser] -->|lb_port| LB[lb - Nginx]
    U -->|minio ports| M[(MinIO - S3)]
    U -->|grafana port| G[Grafana]

    subgraph env_net [Docker network pokedex-net-env]
        LB --> W1[web-env-1]
        LB --> W2[web-env-2]
        LB -. prod only .-> W3[web-env-3]
        W1 & W2 & W3 --> D[(db - MySQL)]
        W1 & W2 & W3 -. prod only .-> C[(cache - Redis)]
        D --- V[(volume db-data)]
        M --- VM[(volume minio-data)]

        CA[cAdvisor] -->|metrics| P[Prometheus]
        PT[Promtail] -->|logs| L[Loki]
        P --> G
        L --> G
    end
```

- Every service of one environment is in the same Docker network (`pokedex-net-<env>`). They find each other by container name (`db-dev`, `web-prod-2`...).
- The only entry point to the web is the load balancer. The web containers, MySQL and Redis have no `ports` section, so they cannot be reached from outside Docker.
- MySQL, MinIO, Loki and Grafana data are saved in Docker volumes, so they are not lost when the containers are removed.
- Prometheus reads the CPU and memory of every container from cAdvisor. Promtail reads the logs of every container through the Docker socket and sends them to Loki. Grafana reads from both.

## 4. Environments

| | dev | prod |
|---|---|---|
| Folder | `enviroments/dev` | `enviroments/prod` |
| Values | `terraform.tfvars` | `terraform.tfvars` |
| Web instances | 2 | 3 |
| Load balancer policy | Round-Robin | least_conn |
| Cache (Redis) | Not used (the page shows "Not applicable (dev)") | Redis with password, entries expire after 30 s |
| Restart policy | `no` | `unless-stopped` (high availability) |
| Alerts | Disabled | Enabled (2 rules) |
| Load balancer port | 8081 | 8080 |

Each environment has its **own network, database, volumes and passwords**. Data created in dev never appears in prod.

Both environments have their own Terraform state, because `terraform` is run inside each folder (`-chdir=enviroments/<env>`). This is why they can be deployed and destroyed independently.

## 5. Installation and run (step by step)

The Makefile uses shell commands, so on Windows you must run it from the Ubuntu console via WSL.

**Requirements:** Docker, Terraform and `make`.

**1. Clone the repository**

```bash
git clone https://github.com/paulaacris/terraform-iac.git
cd terraform-iac
```

**2. Create the `terraform.tfvars` files**

The real `.tfvars` files are not in the repository, so you have to create one in each environment folder.

File `enviroments/dev/terraform.tfvars`:

```hcl
env = "dev"
web_replicas = 2
lb_port = 8081
lb_policy = "" # empty = Round-Robin

mysql_root_password = "change_root_dev"
mysql_database = "practica"
mysql_user = "app"
mysql_password = "change_dev"

minio_user = "minio_dev"
minio_password = "change_minio_dev"
minio_api_port = 9000
minio_console_port = 9001

prometheus_port = 9090
grafana_port = 3000
grafana_user = "admin"
grafana_password = "change_grafana_dev"
```

File `enviroments/prod/terraform.tfvars`:

```hcl
env = "prod"
web_replicas = 3
lb_port = 8080
lb_policy = "least_conn;"

mysql_root_password = "change_root_prod"
mysql_database = "practica"
mysql_user = "app"
mysql_password = "change_prod"

redis_password = "change_redis_prod"

minio_user = "minio_prod"
minio_password = "change_minio_prod"
minio_api_port = 9010
minio_console_port = 9011

prometheus_port = 9091
grafana_port = 3001
grafana_user = "admin"
grafana_password = "change_grafana_prod"
```

Change the passwords and use different ones in each file. The variables are:

| Variable | Meaning | dev | prod |
|---|---|---|---|
| `env` | Name of the environment, used in all resource names | yes | yes |
| `web_replicas` | Number of web instances | yes | yes |
| `lb_port` | Port of your computer where the web is available | yes | yes |
| `lb_policy` | Nginx balancing policy (`""` = Round-Robin, `"least_conn;"`, `"ip_hash;"`) | yes | yes |
| `mysql_root_password`, `mysql_database`, `mysql_user`, `mysql_password` | MySQL configuration | yes | yes |
| `redis_password` | Redis password | no | yes |
| `minio_user`, `minio_password` | MinIO credentials | yes | yes |
| `minio_api_port`, `minio_console_port` | Ports of the S3 API and of the MinIO web console | yes | yes |
| `prometheus_port` | Port of Prometheus | yes | yes |
| `grafana_port`, `grafana_user`, `grafana_password` | Port and admin credentials of Grafana | yes | yes |

**3. Check the requirements and initialize Terraform**

```bash
make setup-dev
make setup-prod
```

This checks that Docker is installed and running, that Terraform is installed, and runs `terraform init` (it downloads the Docker provider).

**4. Deploy an environment**

```bash
make up-dev      # open http://localhost:8081
# or
make up-prod     # open http://localhost:8080
```

Terraform shows the plan and asks for confirmation (`yes`). The first deploy builds the web image and downloads the other images, so it can take a few minutes. At the end it prints the URLs of the web, MinIO, Grafana and Prometheus (they are the `outputs.tf` of the environment).

**5. Upload the Pokémon images to MinIO**

The web page loads the images from the bucket `statics` (path `statics/img/<id>.png`). Open the MinIO console (`http://localhost:9001` in dev, `http://localhost:9011` in prod), log in with the MinIO credentials, create the bucket `statics`, set its access policy to **public (read)** and upload the folder `img` with the images (in this example, each image for a given Pokémon is named after its corresponding number).

**6. Stop**

```bash
make destroy-dev       # removes everything Terraform created (asks for confirmation)
# or
make destroy-prod
```

`destroy` removes the containers, the network, **and the volumes**, because Terraform manages them.

 If you only want to remove the containers and keep the volumes, use:

```bash
make make down-dev
# or
make make down-prod
```

## 6. Makefile commands

All commands work for both environments. Add `-dev` or `-prod` to the end of the command name (`make up-prod`). If you do not add a suffix, the command uses `dev`.

The Makefile has a rule `%-dev` and `%-prod`. It runs the command again with `ENV=dev` or `ENV=prod`. The variable `ENV` chooses the Terraform folder (`enviroments/<ENV>`), the container names (`web-<ENV>-1`, `db-<ENV>`...) and the web port. Because of this, each command needs to be written only once.

| Command | What it does |
|---|---|
| `make setup-<env>` | Checks Docker and Terraform and runs `terraform init` |
| `make up-<env>` | `terraform apply`: creates or updates all the infrastructure |
| `make build-<env>` | Forces a rebuild of the web image (`-replace` on the image resource) |
| `make destroy-<env>` | `terraform destroy`: removes everything (containers, network and volumes) |
| `make down-<env>` | Removes only the containers of that environment. **Volumes are kept** |
| `make clean-<env>` | Removes the data volumes of that environment (not the Grafana, MinIO and Loki ones) |
| `make ps` | Shows the containers, their status (`healthy`) and ports |
| `make status-<env>` | Calls `/status` through the load balancer |
| `make favoritos-<env>` | Calls `/favoritos` and shows the origin of the data |
| `make balance-<env>` | Shows the `lb_policy` and makes 6 requests to see which instance answers each one |
| `make check-ports` | Shows the ports of the containers and tests which ones are open on localhost |
| `make show-vol` | Lists the Docker volumes |
| `make add-db-<env>` / `make show-db-<env>` | Inserts three test rows in `favoritos` / shows the table |
| `make stop-db-<env>` / `make start-db-<env>` | Stops / starts only the database |
| `make show-cache-<env>` | Shows what Redis has saved under the key `favoritos` (only prod) |
| `make stop-cache-<env>` / `make start-cache-<env>` | Stops / starts only the cache (only prod) |
| `make stop-web-<env>` / `make start-web-<env>` | Stops / starts the instance `web-<env>-1` (to test failover) |
| `make logs-<env>` | Shows the last 20 log lines of `web-<env>-1` |
| `make stress-cpu-prod` | Sends a lot of requests to prod to raise the CPU and memory of the web containers |

The Makefile uses `-parallelism=2` in Terraform. Without it, deploying many containers at the same time froze Docker on WSL2.

## 7. Load balancer

The load balancer is an **Nginx** container. Terraform generates its config dynamically inside `modules/loadbalancer/main.tf` and uploads it into the container, so the backend web list always matches the web containers created..

```nginx
upstream pokedex_backend {
    <lb_policy>
    server web-<env>-1:5000 max_fails=3 fail_timeout=10s;
    server web-<env>-2:5000 max_fails=3 fail_timeout=10s;
    ...
}
```

- The `server` lines are created with a `for` over the output `instance_names` of the webapp module. If you change `web_replicas` from 2 to 4, Nginx is configured with 4 backends without changing anything else.
- The policy is a variable (`lb_policy`), so each environment can use a different one from its `.tfvars`.
- `max_fails=3 fail_timeout=10s`: if an instance fails 3 times, Nginx stops sending requests to it for 10 seconds. The user does not see an error because Nginx sends the request to another instance.
- The web page shows the instance that answered the request (`Instancia: web-prod-2`). It comes from the field `instance` of `/status`, which the app reads from the variable `INSTANCE_NAME` that Terraform sets in each container.

**Why this policy?**

| Policy | `lb_policy` | When it is a good option |
|---|---|---|
| Round-Robin | `""` (default of Nginx) | Simple. All requests cost the same and all instances are equal. |
| Least Connections | `least_conn;` | Requests have different duration. Sends the request to the instance with fewer active connections. |
| IP Hash | `ip_hash;` | The same client always goes to the same instance (sticky sessions). Not needed here, because the app is stateless. |

## 8. Cache (prod)

The behavior is the same as in Practice 1. `GET /favoritos` works like this:

1. If Redis is available, it looks for the list there. If it finds it, it answers with `"origen": "cache (Redis)"`.
2. If not, it reads the list from MySQL, saves a copy in Redis for 30 seconds and answers with `"origen": "base de datos (MySQL)"`.
3. When a new favorite is added (`POST /favoritos`), the copy in Redis is deleted.

The cache is **shared by all the web instances**, because Redis is a separate container. If instance 1 saves the list in Redis, instance 2 can read it. If Redis stops, the app keeps working and reads from MySQL.

In Terraform, the webapp module receives `redis_host` and `redis_password` only if they are not empty. The dev environment does not call the cache module, so the web containers have no Redis variables and the app knows that there is no cache.

## 9. Static storage (MinIO)

MinIO is an object storage compatible with the AWS S3 API. It is used here as a simulated S3 for the static files (the Pokémon images) that the web page shows.

- The container runs `server /data` and has the web console on port 9001.
- The data is in the volume `minio-data-<env>`, so the images stay after a `destroy` of the containers with `make down`.
- It publishes two ports: the **API** (used by the browser to download the images) and the **console** (used by the administrator to upload files).
- The image of MinIO is fixed by its digest (`@sha256:...`) so every deploy uses exactly the same version.
- The web page builds the URL of each image as `http://localhost:<minio_api_port>/statics/img/<id>.png`. The page chooses the port according to the environment.

## 10. Monitoring and logs

| Component | Image | Function |
|---|---|---|
| cAdvisor | `cadvisor:v0.49.1` | Reads CPU, memory and state of every container |
| Prometheus | `prometheus:v2.55.1` | Collects the metrics from cAdvisor every 10 s and evaluates the alert rules |
| Promtail | `promtail:3.1.1` | Reads the logs of all containers from the Docker socket |
| Loki | `loki:3.1.1` | Stores the logs |
| Grafana | `grafana:11.3.0` | Web interface to see metrics and logs |

- The configuration of Prometheus, Promtail and Grafana is generated with `yamlencode()` in Terraform and uploaded to the containers. There are no config files to maintain by hand.
- Grafana is **provisioned**: the two data sources (Prometheus and Loki) already exist when it starts. You do not need to configure anything in the interface.
- **Metrics:** in Grafana, go to *Explore*, choose Prometheus and use for example `container_memory_usage_bytes{name=~"web-prod-.*"}` (memory) or `rate(container_cpu_usage_seconds_total{name=~"web-prod-.*"}[1m])` (CPU).
- **Logs:** in Grafana, go to *Explore*, choose Loki and use for example `{container="web-prod-1"}`. Every log line of every container is in Loki, so the logs of the whole infrastructure are centralized and can be queried from the same platform as the metrics.
- Loki and Grafana have their own volumes, so logs and dashboards are not lost when the containers are recreated.

### Alerts (prod)

The module has a variable `enable_alerts`. It is `false` in dev (monitoring is active but without alerts) and `true` in prod. When it is `true`, Terraform adds `rule_files` to the Prometheus configuration and uploads the rules:

| Alert | Condition | For | Severity |
|---|---|---|---|
| `WebInstanceDown` | `absent(container_last_seen{name="web-prod-1"})` | 10 s | critical |
| `HighContainerMemory` | memory of a web container > 150 MB | 15 s | warning |

The alerts can be seen in Prometheus, in the *Alerts* tab. To activate them:

- `WebInstanceDown`: run `make stop-web-prod`.
- `HighContainerMemory`: run `make stress-cpu-prod`.

## 11. High availability (prod)

- **3 web instances** behind the load balancer. If one fails, the other two keep answering.
- **`max_fails` and `fail_timeout`** in Nginx: a failed instance is removed from the rotation automatically.
- **`restart = "unless-stopped"`** in all the containers of prod, Docker starts them again if they crash.
- **Healthchecks** in the web, MySQL and Redis containers. The web image has a `HEALTHCHECK` that calls `/status`; MySQL uses `mysqladmin ping` and Redis uses `redis-cli ping`.
- **Persistent volumes** for the database and MinIO.
- `/status` always answers with HTTP 200 even if MySQL or Redis are down (the problem is shown in the JSON), so Docker does not restart a web instance because of a problem that is not its own.

## 12. Tests and results

### Test 1: both environments deploy and are healthy

```bash
make up-dev
make up-prod
make ps
```

**Result:**
```bash
NAMES             STATUS                        PORTS
lb-dev            Up About a minute             0.0.0.0:8081->80/tcp
web-dev-2         Up About a minute (healthy)   5000/tcp
minio-dev         Up About a minute             0.0.0.0:9000-9001->9000-9001/tcp
web-dev-1         Up About a minute (healthy)   5000/tcp
prometheus-dev    Up About a minute             0.0.0.0:9091->9090/tcp
loki-dev          Up About a minute             3100/tcp
grafana-dev       Up About a minute             0.0.0.0:3001->3000/tcp
promtail-dev      Up About a minute
db-dev            Up About a minute (healthy)   3306/tcp, 33060/tcp
cadvisor-dev      Up About a minute (healthy)   8080/tcp
lb-prod           Up 2 minutes                  0.0.0.0:8080->80/tcp
web-prod-1        Up 2 minutes (healthy)        5000/tcp
web-prod-3        Up 2 minutes (healthy)        5000/tcp
web-prod-2        Up 2 minutes (healthy)        5000/tcp
cache-prod        Up 2 minutes (healthy)        6379/tcp
minio-prod        Up 2 minutes                  0.0.0.0:9010->9000/tcp, 0.0.0.0:9011->9001/tcp
cadvisor-prod     Up 2 minutes (healthy)        8080/tcp
loki-prod         Up 2 minutes                  3100/tcp
grafana-prod      Up 2 minutes                  0.0.0.0:3000->3000/tcp
prometheus-prod   Up 2 minutes                  0.0.0.0:9090->9090/tcp
db-prod           Up 2 minutes (healthy)        3306/tcp, 33060/tcp
promtail-prod     Up 2 minutes
```

### Test 2: status endpoint

```bash
make status-dev
make status-prod
```

**Result:**
```bash
{"cache":"Not applicable (dev)","database":"Connected","environment":"dev","instance":"web-dev-1"}

{"cache":"Connected","database":"Connected","environment":"prod","instance":"web-prod-1"}
```

### Test 3: load balancer distributes the traffic

```bash
make balance-dev
make balance-prod
```

**Result (dev, 2 instances):**
```bash
lb_policy = "" # Vacío = Round-Robin
"instance":"web-dev-2"
"instance":"web-dev-1"
"instance":"web-dev-2"
"instance":"web-dev-1"
"instance":"web-dev-2"
"instance":"web-dev-1"
```

**Result (prod, 3 instances):**
```bash
lb_policy = "least_conn;"
"instance":"web-prod-2"
"instance":"web-prod-3"
"instance":"web-prod-1"
"instance":"web-prod-2"
"instance":"web-prod-3"
"instance":"web-prod-1"
```

### Test 4: failover (one instance falls)

```bash
make stop-web-prod
make balance-prod      # web-prod-1 no longer appears and the user gets no errors
make start-web-prod
```

**Result:**
```bash
docker stop web-prod-1

lb_policy = "least_conn;"
"instance":"web-prod-2"
"instance":"web-prod-3"
"instance":"web-prod-2"
"instance":"web-prod-3"
"instance":"web-prod-2"
"instance":"web-prod-3"

docker start web-prod-1
```

### Test 5: database and data persistence

```bash
make add-db-dev
make show-db-dev        # data before
make down-dev           # containers are removed, volumes are kept
make up-dev
make show-db-dev        # data after
```

**Result:**
```bash
id      nombre          creado
1       Snorlax         2026-11-29 18:24:44
2       Charmander      2026-11-29 18:24:44
3       Squirtle        2026-11-29 18:24:44
```

### Test 6: dev and prod are separated

```bash
make show-db-dev
make show-db-prod
```

**Result:**
```bash
id      nombre          creado
1       Snorlax         2026-11-29 18:24:44
2       Charmander      2026-11-29 18:24:44
3       Squirtle        2026-11-29 18:24:44

id      nombre  creado
1       fff     2026-11-29 14:35:07 # added in other test
```

### Test 7: cache works (prod)

```bash
make add-db-prod
make show-cache-prod    # empty, nothing is cached yet
make favoritos-prod     # origin: base de datos (MySQL)
make show-cache-prod    # now Redis has a copy
make favoritos-prod     # origin: cache (Redis)
```

**Result:**
```bash
{"items":[{"id":4,"nombre":"Squirtle"},{"id":3,"nombre":"Charmander"},{"id":2,"nombre":"Snorlax"},{"id":1,"nombre":"fff"}],"origen":"base de datos (MySQL)"}

# second time in cache
[{"id": 4, "nombre": "Squirtle"}, {"id": 3, "nombre": "Charmander"}, {"id": 2, "nombre": "Snorlax"}, {"id": 1, "nombre": "fff"}]
{"items":[{"id":4,"nombre":"Squirtle"},{"id":3,"nombre":"Charmander"},{"id":2,"nombre":"Snorlax"},{"id":1,"nombre":"fff"}],"origen":"cache (Redis)"}
```

### Test 8: ports

```bash
make check-ports
```

**Result:**
```bash
NAMES             PORTS
lb-dev            0.0.0.0:8081->80/tcp
web-dev-2         5000/tcp
promtail-dev
web-dev-1         5000/tcp
loki-dev          3100/tcp
grafana-dev       0.0.0.0:3001->3000/tcp
cadvisor-dev      8080/tcp
prometheus-dev    0.0.0.0:9091->9090/tcp
db-dev            3306/tcp, 33060/tcp
minio-dev         0.0.0.0:9000-9001->9000-9001/tcp
lb-prod           0.0.0.0:8080->80/tcp
web-prod-1        5000/tcp
web-prod-3        5000/tcp
web-prod-2        5000/tcp
cache-prod        6379/tcp
minio-prod        0.0.0.0:9010->9000/tcp, 0.0.0.0:9011->9001/tcp
cadvisor-prod     8080/tcp
loki-prod         3100/tcp
grafana-prod      0.0.0.0:3000->3000/tcp
prometheus-prod   0.0.0.0:9090->9090/tcp
db-prod           3306/tcp, 33060/tcp
promtail-prod
nc -zv localhost 8080 8081 9000 9001 3000 3001 9090 9091
Connection to localhost (127.0.0.1) 8080 port [tcp/http-alt] succeeded!
Connection to localhost (127.0.0.1) 8081 port [tcp/tproxy] succeeded!
Connection to localhost (127.0.0.1) 9000 port [tcp/*] succeeded!
Connection to localhost (127.0.0.1) 9001 port [tcp/*] succeeded!
Connection to localhost (127.0.0.1) 3000 port [tcp/*] succeeded!
Connection to localhost (127.0.0.1) 3001 port [tcp/*] succeeded!
Connection to localhost (127.0.0.1) 9090 port [tcp/*] succeeded!
Connection to localhost (127.0.0.1) 9091 port [tcp/*] succeeded!
```

### Test 9: MinIO serves the static files

1. Open the MinIO console in your browser, log in, and check that the `statics` bucket exists and contains the Pokémon image files.
2. Open the web application in the browser (for example `http://localhost:8080` in `prod`), open **DevTools** (`F12`), go to the **Network** tab, filter by **Img**, and reload the page (`Ctrl+R`).
3. Click on one of the loaded Pokémon image requests in the **Network** tab and verify in **Headers** / **Request URL** that its source URL points to MinIO (for example `http://localhost:9010/statics/...` or `http://localhost:9000/statics/...`) with status `200` and that the images render on the page.

### Test 10: monitoring of CPU and memory

1. Open Grafana (`http://localhost:3000` in dev, `http://localhost:3001` in prod) and go to **Explore**.
2. Run a CPU query for the web containers using `rate(container_cpu_usage_seconds_total{name=~"web-.*"}[1m]) * 100` (or adjust the `name` / `id` label if your cAdvisor labels use another name or `id="/non-systemd"`).
3. Run a memory query for the web containers using `container_memory_usage_bytes{name=~"web-.*"}` (or check the corresponding series in the **Table** / **Graph** view) and verify that values are returned for the web instances.

### Test 11: centralized logs

Open the web page several times, then in Grafana go to *Explore*, choose Loki and run `{container="web-prod-1"}`.

### Test 12: alert in prod

```bash
make stop-web-prod
```

Open Prometheus (`http://localhost:9091`), tab *Alerts*. After about 10 s, `WebInstanceDown` changes from `Pending` to `Firing`.

## 13. Security measures

- **No hardcoded credentials.** Passwords are only in the `terraform.tfvars` files. The `.tf` files only use variables (`var.mysql_password`).
- **`.tfvars` and state are not in git.** `.gitignore` excludes `*.tfvars`, `*.tfstate` and `.terraform/`.
- **No unnecessary ports.** The web instances, MySQL and Redis are only reachable inside the Docker network. The web is available only through the load balancer.
- **Non-root user.** The web container runs with a normal user (`appuser`).
- **Redis has a password.** It is set with `--requirepass`.
- **Fixed image versions.** All images have a version tag (and MinIO has a digest), not `latest`, so the deploy is reproducible.

## 14. Troubleshooting

- **`port is already allocated`**: another program uses that port. Change the port in the `terraform.tfvars` of that environment.
- **`make setup` says Docker or Terraform is not installed or not running**: install it, or start Docker Desktop / the Docker service.
- **Terraform asks for variables when running `make up`**: the `terraform.tfvars` file of that environment does not exist or has a missing variable.
- **Docker freezes when deploying (WSL2)**: the Makefile already limits Terraform with `-parallelism=2`. Try a lower value.
- **The images of the Pokédex do not appear**: check that the bucket `statics` exists in MinIO, that it is public, and that the images are in the folder `img`.
- **I changed the database password but it does not work**: MySQL only reads the password the first time it creates the volume. Run `make destroy-<env>` and deploy again (this deletes the data).

## 15. Use of AI tools

Claude Sonnet 5.5 (Anthropic) was used for the implementation of the frontend (which was not the point of the practice), explanation of Terraform and Docker concepts, help with the monitoring configuration and help with writing in English.





