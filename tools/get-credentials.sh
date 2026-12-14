#!/usr/bin/env bash
set -euo pipefail

USER_KEY="${K8S_LAB_USER_KEY:-$HOME/.ssh/id_ed25519_k8s_lab}"
CERT="${USER_KEY}-cert.pub"
export KUBECONFIG="${KUBECONFIG:-$HOME/.kube/k8s-lab.conf}"

SERVICES="argocd rabbitmq mongodb"

usage() {
  cat <<USAGE
Aufruf: $(basename "$0") <dienst>... | all

Gibt Benutzer und Passwort der Administratoren der Plattform aus.
Dienste: ${SERVICES}

Die Ausgabe erfolgt nur mit einem gültigen SSH-Zertifikat (${CERT}).
Fehlt es oder ist es abgelaufen: bash ssh/sign-cert.sh -a [-V 30m]
USAGE
}

fail() {
  echo "$1" >&2
  exit 1
}

require_valid_certificate() {
  [[ -f "$CERT" ]] || fail "Kein SSH-Zertifikat gefunden: $CERT. Ausstellen mit: bash ssh/sign-cert.sh -a"

  local valid_until valid_until_epoch
  valid_until="$(ssh-keygen -L -f "$CERT" | sed -n 's/^ *Valid: from .* to //p')"
  [[ -n "$valid_until" ]] || fail "Gültigkeit des Zertifikats nicht lesbar: $CERT"
  valid_until_epoch="$(date -d "$valid_until" +%s)"

  if (( valid_until_epoch <= $(date +%s) )); then
    fail "Das SSH-Zertifikat ist seit $valid_until abgelaufen. Neu ausstellen mit: bash ssh/sign-cert.sh -a"
  fi
}

read_secret_field() {
  local namespace="$1" secret="$2" field="$3"
  kubectl -n "$namespace" get secret "$secret" -o "jsonpath={.data.${field}}" | base64 -d
}

print_credentials() {
  local service="$1" username password
  case "$service" in
    argocd)
      username="admin"
      password="$(read_secret_field argocd argocd-initial-admin-secret password)"
      ;;
    rabbitmq)
      username="$(read_secret_field rabbitmq rabbitmq username)"
      password="$(read_secret_field rabbitmq rabbitmq password)"
      ;;
    mongodb)
      username="$(read_secret_field mongodb mongodb root-username)"
      password="$(read_secret_field mongodb mongodb root-password)"
      ;;
  esac
  printf '%-9s Benutzer: %s   Passwort: %s\n' "$service" "$username" "$password"
}

is_known_service() {
  [[ " $SERVICES " == *" $1 "* ]]
}

main() {
  if (( $# == 0 )) || [[ "$1" == "-h" || "$1" == "--help" ]]; then
    usage
    exit 0
  fi

  local requested=("$@")
  if [[ "$1" == "all" ]]; then
    read -r -a requested <<< "$SERVICES"
  fi

  local service
  for service in "${requested[@]}"; do
    is_known_service "$service" || fail "Unbekannter Dienst '$service'. Möglich: ${SERVICES} oder all"
  done

  command -v kubectl >/dev/null || fail "kubectl fehlt (siehe README, Werkzeuge in WSL)"
  require_valid_certificate

  for service in "${requested[@]}"; do
    print_credentials "$service"
  done
}

main "$@"
