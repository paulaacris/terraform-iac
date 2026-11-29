ENV ?= dev
ENV_DIR := enviroments/$(ENV)
# para evitar bloqueos en WSL2
PARALLELISM := 2 
PORT := $(if $(filter prod,$(ENV)),8080,8081)

url:
	@echo "=== DEV ==="
	@echo 'grafana_url = "http://localhost:3001"'
	@echo 'minio_console_url = "http://localhost:9001"'
	@echo 'prometheus_url = "http://localhost:9091"'
	@echo 'web_instances = ["web-dev-1", "web-dev-2"]'
	@echo 'web_url = "http://localhost:8081"'
	@echo ""
	@echo "=== PROD ==="
	@echo 'grafana_url = "http://localhost:3000"'
	@echo 'minio_console_url = "http://localhost:9011"'
	@echo 'prometheus_url = "http://localhost:9090"'
	@echo 'web_instances = ["web-prod-1", "web-prod-2", "web-prod-3"]'
	@echo 'web_url = "http://localhost:8080"'

setup:                                     
	@echo "Checking Docker requirements..."
	@command -v docker >/dev/null 2>&1 || { echo "Docker no está instalado"; exit 1; }
	@docker info >/dev/null 2>&1 || { echo "Docker no está en ejecución"; exit 1; } 
	@echo "Checking Docker requirements..."
	@command -v terraform >/dev/null 2>&1 || { echo "Terraform no está instalado"; exit 1; }
# 	Descarga providers e inicializa el estado de Terraform en el entorno
	terraform -chdir=$(ENV_DIR) init                                       

build: # Fuerza a reconstruir la imagen Docker de la aplicación web
	terraform -chdir=$(ENV_DIR) apply -replace="module.webapp.docker_image.webapp" -parallelism=$(PARALLELISM) 

up: # Levanta o actualiza toda la infraestructura del entorno elegido
	terraform -chdir=$(ENV_DIR) apply -parallelism=$(PARALLELISM)        

destroy: # Destruye la infraestructura del entorno para probar persistencia tras recrear
	terraform -chdir=$(ENV_DIR) destroy -parallelism=$(PARALLELISM)       

down:
	-docker rm -fv $$(docker ps -aq --filter "name=-$(ENV)")

clean:
	-docker volume rm $$(docker volume ls -q | grep -E -- "$(ENV)" | grep -v -E "grafana|minio|loki")

ps: # Muestra los contenedores activos y su estado (Up / healthy)
	docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 

status: 
	curl http://localhost:$(PORT)/status 

favoritos:
	curl http://localhost:$(PORT)/favoritos     

check-ports: # Muestra puertos de contenedores y comprueba cuáles están abiertos en localhost
	docker ps --format "table {{.Names}}\t{{.Ports}}"   
	-nc -zv localhost 8080 8081 9000 9001 3000 3001 9090 9091            

show-vol: # Lista los volúmenes Docker existentes en el equipo
	docker volume ls       

show-db: # Muestra los registros guardados en la tabla favoritos de MySQL
	docker exec db-$(ENV) sh -c 'mysql -u $$MYSQL_USER -p"$$MYSQL_PASSWORD" $$MYSQL_DATABASE -e "SELECT * FROM favoritos;"' # Ejecuta un SELECT dentro del contenedor db-<env>

add-db: # Inserta Pokémon de prueba en la tabla favoritos para probar persistencia
	docker exec db-$(ENV) sh -c 'mysql -u $$MYSQL_USER -p"$$MYSQL_PASSWORD" $$MYSQL_DATABASE -e "INSERT INTO favoritos (nombre) VALUES (\"Snorlax\"), (\"Charmander\"), (\"Squirtle\");"' 

stop-db: # Apaga únicamente el contenedor de base de datos del entorno
	docker stop db-$(ENV)

start-db: # Arranca de nuevo el contenedor de base de datos del entorno
	docker start db-$(ENV) 

show-cache:
	docker exec cache-$(ENV) sh -c 'redis-cli -a "$$REDIS_PASSWORD" --no-auth-warning GET favoritos'

stop-cache: # Apaga únicamente el contenedor de caché del entorno
	docker stop cache-$(ENV)

start-cache: # Arranca de nuevo el contenedor de caché del entorno
	docker start cache-$(ENV)

balance:
	@grep -E '^[[:space:]]*lb_policy[[:space:]]*=' $(ENV_DIR)/*.tfvars || true
	@for i in 1 2 3 4 5 6; do \
		curl -s http://localhost:$(PORT)/status | grep -o '"instance":"[^"]*"'; \
	done

stop-web:
	docker stop web-$(ENV)-1

start-web:
	docker start web-$(ENV)-1


logs:
	docker logs web-$(ENV)-1 --tail 20

stress-cpu-prod:
	@echo "Generando carga en prod..."
	@for i in $$(seq 1 20); do for j in $$(seq 1 1500); do curl -s http://localhost:8080/ >/dev/null || true; done & done; wait
	

# pattern 
%-dev:
	$(MAKE) $* ENV=dev

%-prod:
	$(MAKE) $* ENV=prod