# Wiki de test local pour le skin Matrix.
#
# Gestionnaires pris en charge : docker (y compris via colima) et apple container.
# Le backend est détecté automatiquement ; forcer avec `make ENGINE=docker up`.
#
#   make up        démarre le wiki sur http://localhost:8080
#   make install   installe MediaWiki dans la base (une seule fois)
#   make down      arrête et supprime les conteneurs
#   make reset     supprime aussi la base et les volumes

SHELL := /bin/bash
.DEFAULT_GOAL := help

NAME ?= matrix-dev

# Port libre tiré au hasard au premier lancement, puis mémorisé dans
# dev/.port (supprimer ce fichier pour en choisir un autre).
PORT_FILE := dev/.port
PORT ?= $(shell \
	p=$$(cat $(PORT_FILE) 2>/dev/null); \
	if [ -n "$$p" ]; then echo $$p; exit 0; fi; \
	for i in $$(seq 10); do \
		p=$$((RANDOM % 900 + 8100)); \
		lsof -nP -iTCP:$$p -sTCP:LISTEN >/dev/null 2>&1 && continue; \
		echo $$p > $(PORT_FILE); echo $$p; break; \
	done)

COMPOSE := docker compose -f dev/compose.yaml

# docker d'abord (colima fournit le CLI docker), sinon apple container.
ENGINE ?= $(shell \
	if docker info >/dev/null 2>&1; then echo docker; \
	elif command -v container >/dev/null 2>&1; then echo container; \
	else echo none; fi)

WIKI := $(NAME)-wiki
DB   := $(NAME)-db
NET  := $(NAME)-net
VOL  := $(NAME)-db

.PHONY: help check up install down reset shell logs

help: ## Affiche cette aide
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-9s %s\n", $$1, $$2}'

check:
	@test "$(ENGINE)" != none || \
		{ echo "Aucun gestionnaire de conteneurs : installez docker, colima ou apple container." >&2; exit 1; }

up: check ## Démarre le wiki
ifeq ($(ENGINE),docker)
	PORT=$(PORT) $(COMPOSE) up -d
else
	@echo "Gestionnaire : apple container"
	@container delete --force $(WIKI) $(DB) >/dev/null 2>&1 || true
	@sleep 2
	@if lsof -nP -iTCP:$(PORT) -sTCP:LISTEN >/dev/null 2>&1; then \
		echo "Le port $(PORT) est déjà utilisé par un autre service ; essayez PORT=8090 make up." >&2; \
		exit 1; \
	fi
	@container volume create $(VOL) >/dev/null 2>&1 || true
	@container network create $(NET) >/dev/null 2>&1 || true
	container run -d --name $(DB) --network $(NET) \
		-e MARIADB_DATABASE=matrix_wiki \
		-e MARIADB_USER=matrix \
		-e MARIADB_PASSWORD=matrix \
		-e MARIADB_ROOT_PASSWORD=matrix-root \
		-v $(VOL):/var/lib/mysql \
		mariadb:11.4
	@echo "Attente de MariaDB…"
	@for i in $$(seq 60); do \
		container exec $(DB) healthcheck.sh --connect --innodb_initialized >/dev/null 2>&1 && break; \
		sleep 1; \
	done
	@db_ip=$$(container ls | awk -v n="$(DB)" '$$1 == n { print $$6 }' | cut -d/ -f1); \
	test -n "$$db_ip" || { echo "$(DB) n'a pas d'adresse IP." >&2; exit 1; }; \
	container run -d --name $(WIKI) --network $(NET) -p $(PORT):80 \
		-e MW_DB_HOST=$$db_ip \
		-e MW_SERVER=http://localhost:$(PORT) \
		-v "$(CURDIR):/var/www/html/skins/Matrix:ro" \
		-v "$(CURDIR)/dev/LocalSettings.php:/var/www/html/LocalSettings.php:ro" \
		mediawiki:1.46
endif
	@echo "Wiki : http://localhost:$(PORT)"

install: check ## Installe MediaWiki dans la base
ifeq ($(ENGINE),docker)
	$(COMPOSE) exec wiki php maintenance/run.php installPreConfigured
else
	container exec $(WIKI) php maintenance/run.php installPreConfigured
endif

down: check ## Arrête et supprime les conteneurs
ifeq ($(ENGINE),docker)
	$(COMPOSE) down
else
	-container delete --force $(WIKI) $(DB)
endif

reset: check ## Arrête tout et supprime les données
ifeq ($(ENGINE),docker)
	$(COMPOSE) down -v
else
	-container delete --force $(WIKI) $(DB)
	-container volume delete $(VOL)
	-container network delete $(NET)
endif

shell: check ## Ouvre un shell dans le conteneur wiki
ifeq ($(ENGINE),docker)
	$(COMPOSE) exec wiki bash
else
	container exec -it $(WIKI) bash
endif

logs: check ## Suit les journaux du conteneur wiki
ifeq ($(ENGINE),docker)
	$(COMPOSE) logs -f wiki
else
	container logs -f $(WIKI)
endif
