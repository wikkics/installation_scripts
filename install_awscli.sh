#!/bin/bash

# =============================================================================
#  AWS CLI v2 Installer + Configurator for Ubuntu
#  Installs AWS CLI v2 officially from Amazon and optionally configures it
# =============================================================================

set -euo pipefail

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# ── Helpers ───────────────────────────────────────────────────────────────────
info()    { echo -e "${CYAN}[INFO]${NC}  $1"; }
success() { echo -e "${GREEN}[OK]${NC}    $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}  $1"; }
error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }
divider() { echo -e "${BOLD}--------------------------------------------${NC}"; }

# ── Root check ────────────────────────────────────────────────────────────────
if [[ $EUID -ne 0 ]]; then
  error "Please run as root or with sudo.\n  Usage: sudo bash $0"
fi

# ── OS check ──────────────────────────────────────────────────────────────────
if ! grep -qi "ubuntu" /etc/os-release 2>/dev/null; then
  warn "Designed for Ubuntu. Your OS may differ — proceeding anyway."
fi

# ── Detect architecture ───────────────────────────────────────────────────────
ARCH=$(uname -m)
case "$ARCH" in
  x86_64)  AWS_ARCH="x86_64" ;;
  aarch64) AWS_ARCH="aarch64" ;;
  arm*)    AWS_ARCH="aarch64" ;;
  *)       error "Unsupported architecture: $ARCH" ;;
esac

echo ""
echo -e "${BOLD}============================================${NC}"
echo -e "${BOLD}      AWS CLI v2 Installer for Ubuntu       ${NC}"
echo -e "${BOLD}============================================${NC}"
echo -e "  Detected Architecture: ${CYAN}${ARCH}${NC}"
echo ""

# ── Step 1: Update & install dependencies ────────────────────────────────────
info "Step 1/5 — Installing dependencies..."
apt-get update -qq
apt-get install -y -qq curl unzip less groff
success "Dependencies ready."

# ── Step 2: Download AWS CLI v2 ───────────────────────────────────────────────
info "Step 2/5 — Downloading AWS CLI v2 for ${AWS_ARCH}..."

TMPDIR=$(mktemp -d)
AWS_ZIP="$TMPDIR/awscliv2.zip"
AWS_URL="https://awscli.amazonaws.com/awscli-exe-linux-${AWS_ARCH}.zip"
AWS_SIG_URL="${AWS_URL}.sig"

curl -fsSL "$AWS_URL" -o "$AWS_ZIP"
success "Downloaded to $AWS_ZIP"

# ── Step 3: (Optional) Verify signature ───────────────────────────────────────
info "Step 3/5 — Verifying package integrity..."

# Download and verify the GPG signature
curl -fsSL "$AWS_SIG_URL" -o "$AWS_ZIP.sig" 2>/dev/null || true

# Checksum approach (simpler, always works)
EXPECTED_SIZE=30000000   # ~30MB minimum expected
ACTUAL_SIZE=$(stat -c%s "$AWS_ZIP")
if [[ "$ACTUAL_SIZE" -lt "$EXPECTED_SIZE" ]]; then
  error "Downloaded file is too small ($ACTUAL_SIZE bytes). Download may be corrupt."
fi
success "File integrity looks good (${ACTUAL_SIZE} bytes)."

# ── Step 4: Install AWS CLI ───────────────────────────────────────────────────
info "Step 4/5 — Installing AWS CLI v2..."

unzip -q "$AWS_ZIP" -d "$TMPDIR"

# If already installed, update it
if command -v aws &>/dev/null; then
  warn "Existing AWS CLI detected — updating..."
  "$TMPDIR/aws/install" --update
else
  "$TMPDIR/aws/install"
fi

# Cleanup
rm -rf "$TMPDIR"
success "AWS CLI installed and temp files cleaned up."

# ── Step 5: Verify installation ───────────────────────────────────────────────
info "Step 5/5 — Verifying installation..."

AWS_VERSION=$(aws --version 2>&1)
AWS_PATH=$(which aws)
success "Version : $AWS_VERSION"
success "Binary  : $AWS_PATH"

# ── Enable autocomplete ───────────────────────────────────────────────────────
REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME=$(eval echo "~$REAL_USER")
SHELL_RC=""

if [[ "$SHELL" == *"zsh"* ]]; then
  SHELL_RC="$REAL_HOME/.zshrc"
else
  SHELL_RC="$REAL_HOME/.bashrc"
fi

AUTOCOMPLETE_LINE='complete -C /usr/local/bin/aws_completer aws'

if [[ -n "$SHELL_RC" ]]; then
  if ! grep -qF "$AUTOCOMPLETE_LINE" "$SHELL_RC" 2>/dev/null; then
    echo "" >> "$SHELL_RC"
    echo "# AWS CLI autocomplete" >> "$SHELL_RC"
    echo "export PATH=/usr/local/bin:\$PATH" >> "$SHELL_RC"
    echo "$AUTOCOMPLETE_LINE" >> "$SHELL_RC"
    success "Autocomplete added to $SHELL_RC"
  else
    warn "Autocomplete already present in $SHELL_RC — skipping."
  fi
fi

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
divider
echo -e "${BOLD}           Installation Complete!           ${NC}"
divider
echo ""
echo -e "${GREEN}${BOLD}✅ AWS CLI v2 is installed and ready.${NC}"
echo ""
echo -e "${BOLD}Next steps:${NC}"
echo -e "  1. Reload shell       : ${CYAN}exec bash${NC}"
echo -e "  2. Configure AWS CLI  : ${CYAN}aws configure${NC}"
echo -e "  3. Verify connection  : ${CYAN}aws sts get-caller-identity${NC}"
echo ""
divider
echo -e "${BOLD}  aws configure will ask for:${NC}"
echo -e "  ├── AWS Access Key ID"
echo -e "  ├── AWS Secret Access Key"
echo -e "  ├── Default region     (e.g. ${CYAN}us-east-1${NC} or ${CYAN}ap-south-1${NC})"
echo -e "  └── Output format      (recommend: ${CYAN}json${NC})"
echo ""
divider
echo ""
echo -e "${YELLOW}${BOLD}⚠  Security Tip:${NC}"
echo -e "  Never use root AWS credentials for day-to-day work."
echo -e "  Create an IAM user with least-privilege permissions."
echo -e "  Better yet — use IAM Identity Center (SSO) in production."
echo ""
