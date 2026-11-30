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

# shellcheck source=site-layout.sh
. "$(dirname "${BASH_SOURCE[0]}")/site-layout.sh"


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

site_head "Trust lists" "Signed trust lists of the APTITUDE pilot for the European Digital Identity Wallet ecosystem." index > "$INDEX"
cat >> "$INDEX" <<HEADER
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

site_foot >> "$INDEX"
echo "Generated $INDEX"
