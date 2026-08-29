#!/usr/bin/env bash
# Durable, idempotent setup for the ado.net_se dev environment.
# Installs the .NET 6 SDK, SQL Server 2022 + command-line tools, restores/builds
# the Linux-buildable console projects. Runs after the repo is checked out.
set -euo pipefail

DOTNET_INSTALL_DIR=/usr/local/dotnet
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DEBIAN_FRONTEND=noninteractive

echo "==> Installing base packages"
sudo apt-get update -qq
sudo apt-get install -y --no-install-recommends curl wget ca-certificates apt-transport-https gnupg unixodbc

# ---------------------------------------------------------------------------
# .NET 6 SDK (targets net6.0; net6.0-windows / .NET Framework projects are
# Windows-only and cannot build or run on Linux).
# ---------------------------------------------------------------------------
if [ ! -x "${DOTNET_INSTALL_DIR}/dotnet" ]; then
  echo "==> Installing .NET 6 SDK"
  curl -fsSL https://dot.net/v1/dotnet-install.sh -o /tmp/dotnet-install.sh
  chmod +x /tmp/dotnet-install.sh
  sudo /tmp/dotnet-install.sh --channel 6.0 --install-dir "${DOTNET_INSTALL_DIR}"
  sudo ln -sf "${DOTNET_INSTALL_DIR}/dotnet" /usr/local/bin/dotnet
fi

# Make the SDK discoverable in interactive shells.
sudo tee /etc/profile.d/dotnet.sh >/dev/null <<EOF
export DOTNET_ROOT=${DOTNET_INSTALL_DIR}
export PATH="\$PATH:${DOTNET_INSTALL_DIR}"
export DOTNET_CLI_TELEMETRY_OPTOUT=1
EOF

export DOTNET_ROOT="${DOTNET_INSTALL_DIR}"
export PATH="$PATH:${DOTNET_INSTALL_DIR}"

# ---------------------------------------------------------------------------
# SQL Server 2022 + tools (used by the AdoDataReader console app).
# ---------------------------------------------------------------------------
if [ ! -x /opt/mssql/bin/sqlservr ]; then
  echo "==> Installing SQL Server 2022"
  curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | sudo tee /etc/apt/trusted.gpg.d/microsoft.asc >/dev/null
  curl -fsSL https://packages.microsoft.com/config/ubuntu/22.04/mssql-server-2022.list | sudo tee /etc/apt/sources.list.d/mssql-server-2022.list >/dev/null
  curl -fsSL https://packages.microsoft.com/config/ubuntu/22.04/prod.list | sudo tee /etc/apt/sources.list.d/mssql-prod.list >/dev/null
  sudo apt-get update -qq
  sudo apt-get install -y mssql-server
  sudo ACCEPT_EULA=Y apt-get install -y mssql-tools18
fi

# SQL Server 2022 packages target Ubuntu 22.04 (libldap 2.5); Ubuntu 24.04 ships
# libldap 2.6. Provide the 2.5 runtime libraries inside SQL Server's own lib dir
# so the system libldap is untouched.
if [ ! -f /opt/mssql/lib/liblber-2.5.so.0 ]; then
  echo "==> Providing libldap 2.5 runtime for SQL Server"
  tmp="$(mktemp -d)"
  deb="$(curl -s http://security.ubuntu.com/ubuntu/pool/main/o/openldap/ \
    | grep -oE 'libldap-2.5-0_[^"]*_amd64.deb' | sort -V | tail -1)"
  wget -q "http://security.ubuntu.com/ubuntu/pool/main/o/openldap/${deb}" -O "${tmp}/libldap.deb"
  dpkg-deb -x "${tmp}/libldap.deb" "${tmp}/x"
  sudo cp -P "${tmp}"/x/usr/lib/x86_64-linux-gnu/liblber-2.5.so.0* /opt/mssql/lib/
  sudo cp -P "${tmp}"/x/usr/lib/x86_64-linux-gnu/libldap-2.5.so.0* /opt/mssql/lib/
  rm -rf "${tmp}"
fi

# ---------------------------------------------------------------------------
# Restore & build the Linux-buildable console projects.
# ---------------------------------------------------------------------------
echo "==> Building Linux-buildable projects"
cd "$(dirname "$0")/../.."
dotnet build ado.net_se.sln -v m

echo "==> install.sh complete"
