NAME         := inception
COMPOSE_FILE := srcs/docker-compose.yml
ENV_FILE     := srcs/.env
SETUP        := ./srcs/requirements/tools/setup.sh
COMPOSE      := docker compose -p $(NAME) -f $(COMPOSE_FILE) --env-file $(ENV_FILE)
COMPOSE_ALL  := $(COMPOSE) --profile bonus

all: up

setup:
	@LOGIN="$(LOGIN)" $(SETUP)

up: setup
	@$(COMPOSE_ALL) rm -sf redis ftp static-site adminer backup >/dev/null 2>&1 || true
	@$(COMPOSE) up -d --build

bonus: setup
	@$(COMPOSE_ALL) up -d --build redis
	@WP_REDIS_HOST=redis $(COMPOSE_ALL) up -d --build

down:
	@$(COMPOSE_ALL) down

stop:
	@$(COMPOSE_ALL) stop

start:
	@$(COMPOSE_ALL) rm -sf redis ftp static-site adminer backup >/dev/null 2>&1 || true
	@$(COMPOSE) up -d

restart: down up

ps:
	@$(COMPOSE_ALL) ps

logs:
	@$(COMPOSE_ALL) logs -f --tail=100

clean:
	@if [ -f $(ENV_FILE) ]; then \
		$(COMPOSE_ALL) down -v --rmi all --remove-orphans; \
	else \
		echo "[clean] $(ENV_FILE) is missing: removing the $(NAME) containers, volumes and network by name"; \
		docker ps -aq --filter label=com.docker.compose.project=$(NAME) | xargs -r docker rm -f; \
		docker volume rm mariadb_data wordpress_data backup_data >/dev/null 2>&1 || true; \
		docker network rm $(NAME) >/dev/null 2>&1 || true; \
	fi

fclean: clean
	@LOGIN=$$(grep '^LOGIN=' $(ENV_FILE) 2>/dev/null | cut -d= -f2); LOGIN=$${LOGIN:-arvardan}; \
	 sudo rm -rf /home/$$LOGIN/data/mariadb /home/$$LOGIN/data/wordpress /home/$$LOGIN/data/backup

re: fclean all

.PHONY: all setup up bonus down stop start restart ps logs clean fclean re
