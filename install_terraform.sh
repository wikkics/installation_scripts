#!/bin/bash

# =============================================================================
#  Terraform Installer for Ubuntu
#  Installs the latest Terraform from HashiCorp's official APT repository
# =============================================================================

set -euo pipefail

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# ── Helpers ───────────────────────────────────────────────────────────────────
info()    { echo -e "${CYAN}[INFO]${NC}  $1"; }
success() { echo -e "${GREEN}[OK]${NC}    $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }

# ── Root check ────────────────────────────────────────────────────────────────
if [[ $EUID -ne 0 ]]; then
  error "Please run this script as root or with sudo.\n  Usage: sudo bash $0"
fi

# ── OS check ─────────────────────────────────────────────────────────────────
if ! grep -qi "ubuntu" /etc/os-release 2>/dev/null; then
  warn "This script is designed for Ubuntu. Detected OS may differ."
fi

echo ""
echo -e "${BOLD}============================================${NC}"
echo -e "${BOLD}       Terraform Installer for Ubuntu       ${NC}"
echo -e "${BOLD}============================================${NC}"
echo ""

# ── Step 1: Update package list ───────────────────────────────────────────────
info "Step 1/6 — Updating package list..."
apt-get update -qq
success "Package list updated."

# ── Step 2: Install dependencies ─────────────────────────────────────────────
info "Step 2/6 — Installing dependencies (gnupg, software-properties-common, curl, unzip)..."
apt-get install -y -qq gnupg software-properties-common curl unzip lsb-release
success "Dependencies installed."

# ── Step 3: Add HashiCorp GPG key ─────────────────────────────────────────────
info "Step 3/6 — Adding HashiCorp GPG key..."
KEYRING="/usr/share/keyrings/hashicorp-archive-keyring.gpg"

curl -fsSL https://apt.releases.hashicorp.com/gpg \
  | gpg --dearmor \
  | tee "$KEYRING" > /dev/null

success "GPG key added at $KEYRING"

# ── Step 4: Add HashiCorp APT repository ──────────────────────────────────────
info "Step 4/6 — Adding HashiCorp APT repository..."
DISTRO=$(lsb_release -cs)
REPO_LINE="deb [signed-by=${KEYRING}] https://apt.releases.hashicorp.com ${DISTRO} main"
echo "$REPO_LINE" | tee /etc/apt/sources.list.d/hashicorp.list > /dev/null
success "Repository added for Ubuntu ${DISTRO}."

# ── Step 5: Install Terraform ─────────────────────────────────────────────────
info "Step 5/6 — Installing Terraform..."
apt-get update -qq
apt-get install -y terraform
success "Terraform installed."

# ── Step 6: Enable autocomplete ───────────────────────────────────────────────
info "Step 6/6 — Enabling tab autocomplete for Terraform..."

SHELL_RC=""
REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME=$(eval echo "~$REAL_USER")

if [[ "$SHELL" == *"zsh"* ]]; then
  SHELL_RC="$REAL_HOME/.zshrc"
elif [[ "$SHELL" == *"bash"* ]]; then
  SHELL_RC="$REAL_HOME/.bashrc"
fi

if [[ -n "$SHELL_RC" ]]; then
  AUTOCOMPLETE_LINE='complete -C /usr/bin/terraform terraform'
  if ! grep -qF "$AUTOCOMPLETE_LINE" "$SHELL_RC" 2>/dev/null; then
    echo "" >> "$SHELL_RC"
    echo "# Terraform autocomplete" >> "$SHELL_RC"
    echo "$AUTOCOMPLETE_LINE" >> "$SHELL_RC"
    success "Autocomplete added to $SHELL_RC"
  else
    warn "Autocomplete already present in $SHELL_RC — skipping."
  fi
else
  warn "Could not detect shell rc file. Run 'terraform -install-autocomplete' manually."
fi

# ── Verification ──────────────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}--------------------------------------------${NC}"
echo -e "${BOLD}           Installation Summary             ${NC}"
echo -e "${BOLD}--------------------------------------------${NC}"

TF_VERSION=$(terraform version 2>/dev/null | head -n1)
TF_PATH=$(which terraform)

success "Version  : $TF_VERSION"
success "Binary   : $TF_PATH"
echo ""
echo -e "${GREEN}${BOLD}✅ Terraform is ready to use!${NC}"
echo ""
echo -e "  Run ${CYAN}terraform -help${NC} to see available commands."
echo -e "  Reload your shell: ${CYAN}exec bash${NC}  (or exec zsh)"
echo ""
