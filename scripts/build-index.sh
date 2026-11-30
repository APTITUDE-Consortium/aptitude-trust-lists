#!/usr/bin/env bash
#
# Build index.html, the landing page of the published trust lists, in the look of the APTITUDE website.
# Usage: build-index.sh <output-dir> [domain]
#
set -euo pipefail

OUTPUT_DIR="${1:?Usage: build-index.sh <output-dir> [domain]}"
TRUST_DOMAIN="${2:-trust-lists.aptitude.digital-identity-wallet.eu}"
YEAR=$(date -u +%Y)
BUILD_TIME=$(date -u +"%Y-%m-%d %H:%M UTC")
REPO_URL="https://github.com/${GITHUB_REPOSITORY:-APTITUDE-Consortium/aptitude-trust-lists}"
COMMIT="${GITHUB_SHA:-}"

GITHUB_SVG='<svg viewBox="0 0 24 24" aria-hidden="true"><path fill-rule="evenodd" clip-rule="evenodd" d="M12 .5C5.73.5.66 5.57.66 11.84c0 5.02 3.25 9.27 7.76 10.77.57.1.78-.25.78-.55 0-.27-.01-1-.02-1.96-3.16.69-3.83-1.52-3.83-1.52-.52-1.32-1.27-1.67-1.27-1.67-1.04-.71.08-.69.08-.69 1.15.08 1.76 1.18 1.76 1.18 1.02 1.76 2.69 1.25 3.34.96.1-.74.4-1.25.72-1.54-2.52-.29-5.18-1.26-5.18-5.6 0-1.24.44-2.25 1.17-3.04-.12-.29-.51-1.45.11-3.02 0 0 .96-.31 3.15 1.16.91-.25 1.89-.38 2.86-.38.97 0 1.95.13 2.86.38 2.18-1.47 3.14-1.16 3.14-1.16.62 1.57.23 2.73.11 3.02.73.79 1.17 1.8 1.17 3.04 0 4.35-2.67 5.31-5.21 5.59.41.35.78 1.05.78 2.12 0 1.53-.01 2.76-.01 3.14 0 .31.21.66.79.55 4.5-1.5 7.75-5.75 7.75-10.77C23.34 5.57 18.27.5 12 .5Z"/></svg>'

# Human-readable titles of the lists of the pilot; other lists show their file name.
title_for() {
  case "$1" in
    pid-providers)    echo "PID Providers|Providers of Person Identification Data" ;;
    wallet-providers) echo "Wallet Providers|Providers of EUDI Wallet solutions" ;;
    wrpac-providers)  echo "WRPAC Providers|Access Certificate Authorities for wallet-relying parties" ;;
    wrprc-providers)  echo "WRPRC Providers|Providers of registration certificates for wallet-relying parties" ;;
    eaa-providers)    echo "EAA Providers|Providers of electronic attestations of attributes" ;;
    list_of_trusted_lists-EU|aptitude-lotl) echo "APTITUDE List of Trusted Lists|Points to the lists of this site" ;;
    *)                echo "$1|" ;;
  esac
}

label_cell() {
  local info title what
  info=$(title_for "$1"); title="${info%%|*}"; what="${info#*|}"
  if [ -n "$what" ]; then
    printf '<span class="name">%s</span><span class="what">%s</span>' "$title" "$what"
  else
    printf '<span class="name">%s</span>' "$title"
  fi
}

# Published LoTE JSON files (any .json that is not a LoTL or a JWS), LoTL JSON files and TSL XML files.
# The lists of the pilot appear in a fixed order; other lists follow alphabetically.
order_key() {
  case "$(basename "$1" .json)" in
    pid-providers) echo 1 ;; wallet-providers) echo 2 ;; wrpac-providers) echo 3 ;; wrprc-providers) echo 4 ;; eaa-providers) echo 5 ;; *) echo 9 ;;
  esac
}
mapfile -t lote_files < <(find "$OUTPUT_DIR" -maxdepth 1 -name '*.json' -not -name '*.jws' -not -name 'list_of_trusted_lists*' -not -name 'aptitude-lotl*' \
  | while read -r f; do printf '%s %s\n' "$(order_key "$f")" "$f"; done | sort | cut -d' ' -f2-)
mapfile -t lotl_files < <(find "$OUTPUT_DIR" -maxdepth 1 \( -name 'list_of_trusted_lists*.json' -o -name 'aptitude-lotl*.json' \) -not -name '*.jws' | sort)
mapfile -t tsl_files < <(find "$OUTPUT_DIR" -maxdepth 1 -name '*.xml' | sort)

INDEX="$OUTPUT_DIR/index.html"

cat > "$INDEX" <<HEADER
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Trust lists — APTITUDE</title>
  <meta name="description" content="Signed trust lists of the APTITUDE pilot for the European Digital Identity Wallet ecosystem.">
  <link rel="icon" type="image/png" href="static/favicon.png">
  <link rel="stylesheet" href="static/aptitude.css">
</head>
<body>
  <a class="skip-link" href="#content">Skip to content</a>
  <header class="site-header">
    <div class="header-inner">
      <a href="https://aptitude.digital-identity-wallet.eu" aria-label="APTITUDE — For European Digital Identity">
        <img class="logo-aptitude" src="static/aptitude-logo.png" alt="APTITUDE — For European Digital Identity" width="465" height="108">
      </a>
      <nav class="site-nav" aria-label="Main">
        <ul>
          <li><a href="./" aria-current="page">Trust lists</a></li>
          <li><a href="https://aptitude-consortium.github.io/aptitude-eudi-wallet-specs/latest/">Specifications</a></li>
          <li><a href="https://aptitude.digital-identity-wallet.eu">Project website</a></li>
          <li><a class="social-icon" href="${REPO_URL}" aria-label="APTITUDE trust lists on GitHub">${GITHUB_SVG}</a></li>
        </ul>
      </nav>
    </div>
  </header>

  <main id="content" class="site-main">
    <h1>Trust lists</h1>
    <p class="domain"><code>${TRUST_DOMAIN}</code></p>
    <p class="lead">Signed lists of the trusted entities of the APTITUDE pilot, published as
      <a href="https://www.etsi.org/deliver/etsi_ts/119600_119699/119602/">ETSI TS 119 602</a> Lists of Trusted Entities (LoTE)
      and <a href="https://www.etsi.org/deliver/etsi_ts/119600_119699/119612/">ETSI TS 119 612</a> Trust Status Lists (TSL).
      Wallet Units, issuers and relying parties fetch the lists to evaluate trust.</p>

    <h2>Lists of Trusted Entities (LoTE)</h2>
    <table>
      <thead><tr><th scope="col">Trust list</th><th scope="col">Formats</th><th scope="col">Signed (JWS)</th></tr></thead>
      <tbody>
HEADER

list_row() {
  local f="$1" name label jws_name xml_name formats signed
  name=$(basename "$f"); label="${name%.json}"; jws_name="${name}.jws"; xml_name="${label}.xml"
  formats="<a class=\"btn\" href=\"$name\">JSON</a>"
  [ -f "$OUTPUT_DIR/$xml_name" ] && formats="$formats<a class=\"btn btn-outline\" href=\"$xml_name\">XML</a>"
  signed="-"
  [ -f "$OUTPUT_DIR/$jws_name" ] && signed="<a class=\"btn\" href=\"$jws_name\">JWS</a>"
  printf '        <tr><td>%s</td><td>%s</td><td>%s</td></tr>\n' "$(label_cell "$label")" "$formats" "$signed" >> "$INDEX"
}

if [ ${#lote_files[@]} -eq 0 ]; then
  echo '        <tr><td colspan="3" class="empty">No lists are published yet.</td></tr>' >> "$INDEX"
fi
for f in "${lote_files[@]}"; do list_row "$f"; done

printf '      </tbody>\n    </table>\n' >> "$INDEX"

if [ ${#lotl_files[@]} -gt 0 ]; then
  cat >> "$INDEX" <<LOTL_HEADER

    <h2>Lists of Trusted Lists (LoTL)</h2>
    <table>
      <thead><tr><th scope="col">List of lists</th><th scope="col">Formats</th><th scope="col">Signed (JWS)</th></tr></thead>
      <tbody>
LOTL_HEADER
  for f in "${lotl_files[@]}"; do list_row "$f"; done
  printf '      </tbody>\n    </table>\n' >> "$INDEX"
fi

if [ ${#tsl_files[@]} -gt 0 ]; then
  # LoTE XML files are listed next to their JSON files; only TSL documents without a JSON twin appear here.
  tsl_only=()
  for f in "${tsl_files[@]}"; do
    base=$(basename "$f" .xml)
    [ -f "$OUTPUT_DIR/$base.json" ] || tsl_only+=("$f")
  done
  if [ ${#tsl_only[@]} -gt 0 ]; then
    cat >> "$INDEX" <<TSL_HEADER

    <h2>Trust Status Lists (TSL)</h2>
    <table>
      <thead><tr><th scope="col">Trust list</th><th scope="col">XML</th></tr></thead>
      <tbody>
TSL_HEADER
    for f in "${tsl_only[@]}"; do
      name=$(basename "$f"); label="${name%.xml}"
      printf '        <tr><td>%s</td><td><a class="btn" href="%s">XML</a></td></tr>\n' "$(label_cell "$label")" "$name" >> "$INDEX"
    done
    printf '      </tbody>\n    </table>\n' >> "$INDEX"
  fi
fi

if [ -f "$OUTPUT_DIR/root-signer.pem" ]; then
  FINGERPRINT=$(openssl x509 -in "$OUTPUT_DIR/root-signer.pem" -noout -fingerprint -sha256 2>/dev/null | sed 's/sha256 Fingerprint=//;s/SHA256 Fingerprint=//')
  NOT_AFTER=$(openssl x509 -in "$OUTPUT_DIR/root-signer.pem" -noout -enddate 2>/dev/null | sed 's/notAfter=//')
  cat >> "$INDEX" <<ANCHOR

    <h2>Trust anchor</h2>
    <p>All lists on this site are signed with the certificate below. Download it to verify the signatures of the LoTE (JWS)
       and TSL (XML-DSIG) documents.</p>
    <table>
      <thead><tr><th scope="col">Certificate</th><th scope="col">SHA-256 fingerprint</th><th scope="col">Valid until</th></tr></thead>
      <tbody>
        <tr>
          <td><a class="btn" href="root-signer.pem" download>root-signer.pem</a></td>
          <td><code class="fingerprint">${FINGERPRINT}</code></td>
          <td>${NOT_AFTER}</td>
        </tr>
      </tbody>
    </table>
ANCHOR
fi

BUILD_REF=""
if [ -n "$COMMIT" ]; then
  BUILD_REF=" &middot; <a href=\"${REPO_URL}/commit/${COMMIT}\">${COMMIT:0:7}</a>"
fi

cat >> "$INDEX" <<FOOTER
  </main>

  <footer class="site-footer">
    <div class="footer-inner">
      <ul class="footer-row">
        <li><a href="https://aptitude.digital-identity-wallet.eu/legal-notice/">Legal notice</a></li>
        <li>&copy; All Rights Reserved Aptitude ${YEAR}</li>
        <li><a href="https://aptitude-consortium.github.io/aptitude-eudi-wallet-specs/latest/">Specifications</a></li>
        <li><a class="btn-blanc" href="https://aptitude.digital-identity-wallet.eu">The APTITUDE website</a></li>
      </ul>
      <div class="provided-by">
        <span>Trust list service technology provided by</span>
        <a class="logo-badge" href="https://siros.org" aria-label="SIROS Foundation"><img src="static/siros-logo.png" alt="SIROS Foundation" width="102" height="34"></a>
      </div>
      <p class="build-info">Built ${BUILD_TIME}${BUILD_REF} &middot; <a href="${REPO_URL}">Source</a></p>
    </div>
  </footer>
</body>
</html>
FOOTER
echo "Generated $INDEX"
