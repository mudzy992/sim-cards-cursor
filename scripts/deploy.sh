#!/usr/bin/env bash
# =====================================================================
# scripts/deploy.sh — glavni izborni meni za build/deploy.
#
# Pokrenuti bez argumenata za interaktivni meni:
#   ./scripts/deploy.sh
#
# Skripta sama ne "zna" da li mašina na kojoj se pokreće ima internet —
# svaka opcija u meniju jasno piše GDJE se ta konkretna komanda treba
# pokrenuti (mašina sa internetom vs. VM offline).
# =====================================================================
cd "$(dirname "${BASH_SOURCE[0]}")"
source ./lib.sh

print_header() {
  echo -e "\n${c_bold}=== SIM Tracker — build/deploy meni ===${c_reset}\n"
}

vm_menu() {
  echo -e "\n${c_bold}-- VM (zatvoreni sistem, bez interneta) --${c_reset}"
  echo "   1) Backend deps image — build & export .tar.gz (NA MAŠINI SA INTERNETOM, kad se mijenja package.json)"
  echo "   2) Backend deps image — učitavanje .tar.gz na VM (NA VM-u, offline)"
  echo "   3) Backend kod — pakovanje backend-code-*.tar.gz (NA MAŠINI SA INTERNETOM, ~1–2 MB)"
  echo "   4) Backend — raspakivanje koda + offline build & deploy (NA VM-u, offline)"
  echo "   5) Frontend — build dist-a (NA MAŠINI SA INTERNETOM)"
  echo "   6) Frontend — deploy već pripremljenog dist-a (NA VM-u, offline)"
  echo "   7) Postgres/pgAdmin image-i — priprema (NA MAŠINI SA INTERNETOM)"
  echo "   8) Postgres/pgAdmin image-i — učitavanje (NA VM-u, offline)"
  echo "   9) Frontend base image (nginx:alpine) — priprema (NA MAŠINI SA INTERNETOM, samo jednom)"
  echo "  10) Frontend base image (nginx:alpine) — učitavanje (NA VM-u, offline, samo jednom)"
  echo "  11) Nazad"
  read -r -p "Izbor [1-11]: " vmc
  case "$vmc" in
    1) ./vm-deps-build.sh ;;
    2) ./vm-deps-load.sh ;;
    3) ./vm-backend-pack.sh ;;
    4) ./vm-backend-build.sh ;;
    5) ./vm-frontend-build.sh ;;
    6) ./vm-frontend-deploy.sh ;;
    7) ./postgres-image-prepare.sh ;;
    8) ./postgres-image-load.sh ;;
    9) ./vm-frontend-baseimage-prepare.sh ;;
    10) ./vm-frontend-baseimage-load.sh ;;
    11) return ;;
    *) warn "Nepoznat izbor." ;;
  esac
}

main_menu() {
  print_header
  echo "  1) Public (host, ima internet) — build & deploy"
  echo "  2) VM (zatvoreni sistem, bez interneta) — podmeni"
  echo "  3) Mobilna aplikacija — Android APK build (VM / Produkcija)"
  echo "  4) Izlaz"
  read -r -p "Izbor [1-4]: " choice
  case "$choice" in
    1) ./public-deploy.sh ;;
    2) vm_menu ;;
    3) ./mobile-build-android.sh ;;
    4) exit 0 ;;
    *) warn "Nepoznat izbor." ;;
  esac
}

main_menu
