# Convenience wrappers around docker compose. Not required — use `docker compose` directly.
.PHONY: up down build ps logs clean

up:
	docker compose up -d --build

down:
	docker compose down

build:
	docker compose build

ps:
	docker compose ps

logs:
	docker compose logs -f

clean:
	docker compose down -v --remove-orphans
