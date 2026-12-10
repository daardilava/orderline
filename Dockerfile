# One image for both processes: the API and the worker differ only in the command.
#   API:    docker run IMAGE
#   Worker: docker run IMAGE python -m app.worker

# ---- build stage: install dependencies into a virtual environment
FROM python:3.12-slim AS build
WORKDIR /build
RUN python -m venv /venv
COPY requirements.txt .
RUN /venv/bin/pip install --no-cache-dir -r requirements.txt

# ---- runtime stage: only what is needed to run
FROM python:3.12-slim
ARG APP_VERSION=dev
ARG GIT_SHA=unknown
LABEL org.opencontainers.image.source="https://github.com/daardilava/orderline" \
      org.opencontainers.image.revision="${GIT_SHA}" \
      org.opencontainers.image.version="${APP_VERSION}"

ENV PATH="/venv/bin:$PATH" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    APP_VERSION=${APP_VERSION} \
    GIT_SHA=${GIT_SHA}

# A fixed, unprivileged user: the process cannot change the image or the system.
RUN useradd --uid 10001 --no-create-home --shell /usr/sbin/nologin orderline
COPY --from=build /venv /venv
WORKDIR /srv
COPY app ./app
COPY migrations ./migrations
COPY scripts/migrate.py ./scripts/migrate.py
USER 10001

EXPOSE 8000
CMD ["uvicorn", "app.api:app", "--host", "0.0.0.0", "--port", "8000"]
