ENV_FILE	:= srcs/.env
COMPOSE		:= docker compose -f srcs/docker-compose.yml
SECRETS_DIR	:= secrets

DATA_PATH	?= $(shell sed -n 's/^DATA_PATH=//p' $(ENV_FILE))
DOMAIN_NAME	:= $(shell sed -n 's/^DOMAIN_NAME=//p' $(ENV_FILE))
export DATA_PATH

all: up

# macOS (no VM): /home/<login> does not exist there, use a folder in $HOME
mac:
	$(MAKE) up DATA_PATH=$(HOME)/inception-data

up: dirs secrets
	$(COMPOSE) up -d --build

dirs:
	@mkdir -p $(DATA_PATH)/mariadb $(DATA_PATH)/wordpress

secrets:
	@mkdir -p $(SECRETS_DIR)
	@[ -f $(SECRETS_DIR)/db_password.txt ] || \
		{ openssl rand -hex 16 > $(SECRETS_DIR)/db_password.txt; echo "created $(SECRETS_DIR)/db_password.txt"; }
	@[ -f $(SECRETS_DIR)/db_root_password.txt ] || \
		{ openssl rand -hex 16 > $(SECRETS_DIR)/db_root_password.txt; echo "created $(SECRETS_DIR)/db_root_password.txt"; }
	@[ -f $(SECRETS_DIR)/credentials.txt ] || \
		{ printf 'WP_ADMIN_PASSWORD=%s\nWP_USER_PASSWORD=%s\n' \
			"$$(openssl rand -hex 12)" "$$(openssl rand -hex 12)" > $(SECRETS_DIR)/credentials.txt; \
		echo "created $(SECRETS_DIR)/credentials.txt"; }
	@chmod 600 $(SECRETS_DIR)/*.txt

hosts:
	@grep -q "$(DOMAIN_NAME)" /etc/hosts || \
		echo "127.0.0.1 $(DOMAIN_NAME)" | sudo tee -a /etc/hosts > /dev/null
	@grep "$(DOMAIN_NAME)" /etc/hosts

down:
	$(COMPOSE) down

stop:
	$(COMPOSE) stop

start:
	$(COMPOSE) start

ps:
	$(COMPOSE) ps

logs:
	$(COMPOSE) logs -f

clean:
	$(COMPOSE) down --rmi all -v

fclean: clean
	@[ -n "$(DATA_PATH)" ] || { echo "DATA_PATH is empty, refusing to delete" >&2; exit 1; }
	sudo rm -rf $(DATA_PATH)

re: fclean all

.PHONY: all mac up dirs secrets hosts down stop start ps logs clean fclean re
