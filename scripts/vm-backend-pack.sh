#!/usr/bin/env bash
# =====================================================================
# scripts/vm-backend-pack.sh
#
# POKRENUTI NA MAŠINI SA INTERNETOM (ili bilo gdje gdje je svjež repo —
# ne zahtijeva Docker ni npm, jer samo pakuje izvorni kod).
#
# Pakuje packages/shared/, backend/ (bez node_modules, dist, uploads i
# .env fajlova sa tajnama) i .dockerignore u:
#   artifacts/backend-code-<tag>.tar.gz (~1–2 MB)
#
# Na offline VM-u zatim pokrenuti ./scripts/vm-backend-build.sh koji
# čisto raspakuje ovaj kod (čuvajući backend/.env*) i gradi backend app
# image (backend/Dockerfile.vm) nad već učitanim deps image-om.
# =====================================================================
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh

require_cmd tar

OUT_FILE="${ARTIFACTS_DIR}/backend-code-${IMAGE_TAG}.tar.gz"

step "Provjera potrebnih fajlova u repozitoriju"
for required_path in \
  "packages/shared/package.json" \
  "backend/package.json" \
  "backend/Dockerfile.vm" \
  "backend/prisma/schema.prisma" \
  ".dockerignore"; do
  if [[ ! -e "${ROOT_DIR}/${required_path}" ]]; then
    err "Nedostaje očekivani fajl: ${ROOT_DIR}/${required_path}"
    exit 1
  fi
done

STAGE_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "${STAGE_DIR}"
}
trap cleanup EXIT

step "Pakovanje packages/shared + backend u ${OUT_FILE}"
(
  cd "${ROOT_DIR}" && tar -cf - \
    --exclude='node_modules' \
    --exclude='*/node_modules' \
    --exclude='dist' \
    --exclude='.turbo' \
    --exclude='coverage' \
    --exclude='uploads' \
    --exclude='.git' \
    packages/shared backend .dockerignore
) | (cd "${STAGE_DIR}" && tar -xf -)

# Ukloni sve .env* fajlove osim .env.example (da tajne sa lokalne mašine
# nikada ne odu u arhivu i ne prepišu backend/.env.prod na VM-u).
find "${STAGE_DIR}" -depth -name '.env*' ! -name '.env.example' -exec rm -rf {} +

(cd "${STAGE_DIR}" && tar -czf "${OUT_FILE}" packages/shared backend .dockerignore)

ARCHIVE_LIST="$(tar -tzf "${OUT_FILE}")"
ENV_MATCHES="$(grep -E '(^|/)\.env(\.|$)' <<<"$ARCHIVE_LIST" || true)"
if [[ -n "$ENV_MATCHES" ]] && grep -qv '\.env\.example$' <<<"$ENV_MATCHES"; then
  err "Sigurnosna provjera nije prošla: u arhivi je pronađen .env fajl!"
  rm -f "${OUT_FILE}"
  exit 1
fi

ok "Sačuvano: ${OUT_FILE} ($(du -h "$OUT_FILE" | cut -f1))"

echo -e "\n${c_bold}Sljedeći koraci (na VM-u):${c_reset}"
cat <<EOF
  1) scp "${OUT_FILE}" <user>@<vm-host>:/home/epbih/GitHub/sim-cards-web/artifacts/
  2) Na VM-u: ./scripts/vm-backend-build.sh /home/epbih/GitHub/sim-cards-web/artifacts/$(basename "$OUT_FILE")

Napomena: ako su mijenjane zavisnosti (package.json, backend/package.json ili
packages/shared/package.json), prvo ažuriraj i deps image preko
./scripts/vm-deps-build.sh -> ./scripts/vm-deps-load.sh.
EOF
