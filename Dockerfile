FROM debian:bookworm-slim AS web-build

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl git unzip xz-utils && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch 3.50.3 https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:$PATH" FLUTTER_SUPPRESS_ANALYTICS=true
WORKDIR /build
COPY frontend/obraz_app/ ./
ARG OBRAZ_WEB_MODE=showcase
# Flutter archives can contain owners outside the builder's user namespace.
RUN if [ "$OBRAZ_WEB_MODE" = showcase ]; then skip_auth=true; analysis=false; else skip_auth=false; analysis=true; fi \
    && TAR_OPTIONS=--no-same-owner flutter build web --no-wasm-dry-run --dart-define=USE_MOCK=false \
    --dart-define=SKIP_AUTH="$skip_auth" --dart-define=ENABLE_APPEARANCE_ANALYSIS="$analysis" \
    --dart-define=API_BASE_URL=/api/v1

FROM python:3.13-slim-bookworm
WORKDIR /app
COPY backend/requirements.txt ./requirements.txt
RUN pip install --no-cache-dir -r requirements.txt
COPY backend/local_app.py backend/seed_demo.py backend/stylist_ai.py backend/supabase_auth.py backend/photo_processing.py ./backend/
COPY backend/demo_assets/ ./backend/demo_assets/
COPY supabase/migrations/ ./supabase/migrations/
COPY --from=web-build /build/build/web/ ./web/
# Background removal uses ONNX without PyMatting's JIT-compiled alpha matting.
ENV NUMBA_DISABLE_JIT=1
ENV OBRAZ_PUBLIC_DEMO=1 OBRAZ_DB_MEDIA=1 OBRAZ_PHOTO_DIR=/tmp/obraz-demo-photos OBRAZ_WEB_DIR=/app/web
CMD ["sh", "-c", "if [ -z \"$SUPABASE_URL\" ]; then python -m backend.seed_demo || exit; fi; exec uvicorn backend.local_app:app --host 0.0.0.0 --port \"${PORT:-10000}\""]
