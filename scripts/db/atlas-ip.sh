#!/usr/bin/env bash
# Prints this Codespace's public IP address and how to allow it, temporarily,
# in MongoDB Atlas (Security > Network Access). Codespaces get a new address
# from time to time, so do this when the API cannot reach Atlas.
#
# Manual by design for now. To automate later, give a restricted Atlas API key
# (Project Network Access Manager role only) as Codespaces secrets and add an
# entry with "deleteAfterDate" through the Atlas Admin API
# (POST /api/atlas/v2/groups/{groupId}/accessList). See docs/cloud-development.md.
set -euo pipefail

IP="$(curl -fsS https://api.ipify.org || curl -fsS https://ifconfig.me)"
cat <<EOF
This Codespace's public IP: $IP

In MongoDB Atlas > Security > Network Access > Add IP Address:
  Access List Entry: $IP
  Comment:           codespace ${CODESPACE_NAME:-dev}
  Tick "This entry is temporary and will be deleted in" and choose 6 hours.
Then check the API:  curl -s -H "X-Dev-Access-Token: \$DEV_ACCESS_TOKEN" localhost:4000/api/v1/health/ready
EOF
