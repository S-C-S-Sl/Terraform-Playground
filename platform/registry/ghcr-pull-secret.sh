#!/usr/bin/env bash
# platform/registry/ghcr-pull-secret.sh
# Legt im Namespace des Produkts das Pull-Secret "ghcr-pull" für die private Registry ghcr.io an
# (oder aktualisiert es). Das Chart products/shop/chart referenziert es über imagePullSecrets.
# Zugangsdaten gehören nicht ins Repo: Benutzer und Token kommen aus der Umgebung oder werden
# abgefragt. Das Token ist ein GitHub Personal Access Token (classic) mit dem Recht read:packages.
#
#   bash platform/registry/ghcr-pull-secret.sh                 # GHCR_USER/GHCR_TOKEN aus der .env, sonst Abfrage
#   GHCR_USER=name GHCR_TOKEN=... bash platform/registry/ghcr-pull-secret.sh
#   NAMESPACE=shop-dev SECRET_NAME=ghcr-pull bash platform/registry/ghcr-pull-secret.sh
# Reihenfolge: Umgebungsvariable, dann .env im Repo-Root, dann Abfrage.
set -euo pipefail

NAMESPACE="${NAMESPACE:-shop-dev}"
SECRET_NAME="${SECRET_NAME:-ghcr-pull}"

command -v kubectl >/dev/null || { echo "kubectl fehlt (siehe README, Werkzeuge in WSL)" >&2; exit 1; }

# GHCR_USER und GHCR_TOKEN aus der .env lesen (nur diese beiden, die Datei wird nicht ausgeführt)
env_file="$(cd "$(dirname "$0")/../.." && pwd)/.env"
if [ -f "$env_file" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    case "$line" in GHCR_USER=*|GHCR_TOKEN=*) ;; *) continue ;; esac
    key="${line%%=*}"
    value="${line#*=}"
    case "$value" in
      \'*\') value="${value#\'}"; value="${value%\'}" ;;
      \"*\") value="${value#\"}"; value="${value%\"}" ;;
    esac
    if [ -n "$value" ] && [ -z "${!key:-}" ]; then export "$key=$value"; fi
  done < "$env_file"
fi

if [ -z "${GHCR_USER:-}" ]; then read -rp "GitHub-Benutzer für ghcr.io: " GHCR_USER; fi
if [ -z "${GHCR_TOKEN:-}" ]; then read -rsp "Token (read:packages): " GHCR_TOKEN; echo; fi
[ -n "$GHCR_USER" ] && [ -n "$GHCR_TOKEN" ] || { echo "Benutzer und Token werden benötigt" >&2; exit 1; }

# Namespace gehört dem Produkt; hier nur sicherstellen, dass er existiert
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f - >/dev/null

# Secret als YAML über die Standardeingabe: das Token steht nie in einer Prozessliste
auth="$(printf '%s:%s' "$GHCR_USER" "$GHCR_TOKEN" | base64 -w0)"
dockerconfig="$(printf '{"auths":{"ghcr.io":{"username":"%s","password":"%s","auth":"%s"}}}' \
  "$GHCR_USER" "$GHCR_TOKEN" "$auth" | base64 -w0)"
kubectl apply -f - >/dev/null <<YAML
apiVersion: v1
kind: Secret
metadata:
  name: ${SECRET_NAME}
  namespace: ${NAMESPACE}
type: kubernetes.io/dockerconfigjson
data:
  .dockerconfigjson: ${dockerconfig}
YAML

echo "Secret $NAMESPACE/$SECRET_NAME für ghcr.io ist angelegt."
