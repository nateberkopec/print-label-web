# syntax=docker/dockerfile:1

FROM ruby:4.0-slim AS base

RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential \
      fontconfig \
      fonts-dejavu-core \
      fonts-liberation \
      fonts-noto-cjk \
      libvips42 \
      libvips-dev \
      pkg-config \
    && rm -rf /var/lib/apt/lists/* \
    && fc-cache -f

WORKDIR /app

COPY Gemfile Gemfile.lock ./
RUN bundle config set --local deployment true \
    && bundle config set --local without 'development test' \
    && bundle install --jobs 4 --retry 3 \
    && rm -rf /usr/local/bundle/cache

COPY app ./app
COPY lib ./lib
COPY public ./public
COPY views ./views
COPY bin/serve ./bin/serve
COPY config.ru ./config.ru

RUN useradd --uid 1000 --create-home --shell /bin/bash appuser \
    && chown -R appuser:appuser /app

USER appuser

ENV RACK_ENV=production \
    HOST=0.0.0.0 \
    PORT=4567 \
    PRINTER_IP=192.168.1.86 \
    PRINTER_PORT=9100 \
    DEFAULT_TAPE_WIDTH=12

EXPOSE 4567

CMD ["bundle", "exec", "puma", "-b", "tcp://0.0.0.0:4567", "-t", "2:8", "config.ru"]
