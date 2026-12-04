#!/usr/bin/env bash
# =====================================================================
# scripts/vm-backend-build.sh [putanja-do-backend-code.tar.gz]
#
# POKRENUTI NA VM-u (offline).
#
# Ako je prosljeđen (ili u artifacts/ pronađen) backend-code-*.tar.gz
# napravljen preko scripts/vm-backend-pack.sh na mašini sa internetom:
#   1) Čisto zamjenjuje packages/shared/ i backend/ izvorni kod
#      (čuvajući backend/.env*, backend/uploads/ i eventualni node_modules)
#   2) Builda backend app image (backend/Dockerfile.vm) koristeći deps
#      image koji je već učitan preko scripts/vm-deps-load.sh — bez
#      ikakvog npm install ili pristupa internetu.
#
# Preduslov: deps image mora već postojati lokalno (docker images | grep
# simtracker-backend-deps). Ako ne postoji, skripta to javlja i staje.
# =====================================================================
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh

require_cmd docker
require_cmd tar

DEPS_TAG="${DEPS_IMAGE_TAG:-${DEPS_IMAGE_LATEST}}"

if ! docker image inspect "${DEPS_TAG}" >/dev/null 2>&1; then
  err "Deps image '${DEPS_TAG}' nije pronađen lokalno."
  echo "Prvo pokreni (na mašini sa internetom) scripts/vm-deps-build.sh,"
  echo "prebaci artefakt na VM, pa na VM-u scripts/vm-deps-load.sh."
  exit 1
fi
ok "Koristim deps image: ${DEPS_TAG}"

FILE="${1:-}"
if [[ -z "$FILE" ]]; then
  FILE="$(ls -t "${ARTIFACTS_DIR}"/backend-code-*.tar.gz 2>/dev/null | head -n1 || true)"
  if [[ -n "$FILE" ]]; then
    warn "Argument nije prosljeđen, koristim najnoviji pronađeni fajl: ${FILE}"
  fi
fi

if [[ -n "$FILE" ]]; then
  if [[ ! -f "$FILE" ]]; then
    err "Fajl ne postoji: ${FILE}"
    exit 1
  fi

  ARCHIVE_LIST="$(tar -tzf "$FILE")"
  if ! grep -Eq '^\.?/?backend/package\.json$' <<<"$ARCHIVE_LIST" || \
     ! grep -Eq '^\.?/?packages/shared/package\.json$' <<<"$ARCHIVE_LIST"; then
    err "Arhiva '${FILE}' ne sadrži očekivane backend/ i packages/shared/ fajlove."
    exit 1
  fi

  ENV_MATCHES="$(grep -E '(^|/)\.env(\.|$)' <<<"$ARCHIVE_LIST" || true)"
  if [[ -n "$ENV_MATCHES" ]] && grep -qv '\.env\.example$' <<<"$ENV_MATCHES"; then
    err "Arhiva '${FILE}' sadrži .env fajl koji bi mogao ugroziti backend/.env.prod — prekidam!"
    exit 1
  fi

  step "Raspakivanje ${FILE} u ${ROOT_DIR} (čuvam backend/.env* i uploads/)"
  rm -rf \
    "${ROOT_DIR}/packages/shared/src" \
    "${ROOT_DIR}/packages/shared/test" \
    "${ROOT_DIR}/packages/shared/scripts" \
    "${ROOT_DIR}/packages/shared/dist" \
    "${ROOT_DIR}/backend/src" \
    "${ROOT_DIR}/backend/prisma" \
    "${ROOT_DIR}/backend/test" \
    "${ROOT_DIR}/backend/scripts" \
    "${ROOT_DIR}/backend/dist"
  tar -xzf "$FILE" -C "${ROOT_DIR}"
  ok "Backend i @sim-tracker/shared kod ažuriran iz arhive."
else
  warn "Nije pronađen artifacts/backend-code-*.tar.gz (ni prosljeđen kao argument)."
  if ! confirm "Graditi backend iz postojećeg lokalnog koda na VM-u (bez raspakivanja arhive)?"; then
    echo "Na mašini sa internetom pokreni: ./scripts/vm-backend-pack.sh"
    echo "Prebaci artifacts/backend-code-<tag>.tar.gz na VM pa ponovo pokreni ovu skriptu."
    exit 1
  fi
fi

if ! grep -q "Dockerfile\.vm" "${ROOT_DIR}/docker-compose.vm.app.yml" 2>/dev/null; then
  warn "docker-compose.vm.app.yml na VM-u ne referencira backend/Dockerfile.vm!"
  echo "Provjeri da li je docker-compose.vm.app.yml na VM-u ažuriran sa main grane."
fi

step "Build backend app image (offline)"
export DEPS_IMAGE_TAG="${DEPS_TAG}"
(cd "${ROOT_DIR}" && docker compose -f docker-compose.vm.app.yml build backend)
ok "Backend app image izgrađen."

if confirm "Podići (restart) backend kontejner sada?"; then
  (cd "${ROOT_DIR}" && docker compose -f docker-compose.vm.app.yml up -d backend)
  ok "Backend podignut."
  warn "Ako su dodane nove Prisma migracije ili je prva instalacija, pokreni:"
  echo "  docker exec -it sim-tracker-backend-vm sh -c 'npx prisma migrate deploy'"
else
  warn "Preskočeno pokretanje — pokreni ručno kad budeš spreman:"
  echo "  docker compose -f docker-compose.vm.app.yml up -d backend"
fi
