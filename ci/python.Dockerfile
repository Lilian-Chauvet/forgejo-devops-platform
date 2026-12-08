FROM node:22-bookworm

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      python3 python3-venv python3-dev gcc pkg-config libmariadb-dev \
 && rm -rf /var/lib/apt/lists/*