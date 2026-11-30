#!/usr/bin/env bash
#
# Build api.html: how to fetch and verify the published trust lists.
# Usage: build-api.sh <output-dir> [domain]
#
set -euo pipefail

OUTPUT_DIR="${1:?Usage: build-api.sh <output-dir> [domain]}"
TRUST_DOMAIN="${2:-trust-lists.aptitude.digital-identity-wallet.eu}"
YEAR=$(date -u +%Y)
BUILD_TIME=$(date -u +"%Y-%m-%d %H:%M UTC")
REPO_URL="https://github.com/${GITHUB_REPOSITORY:-APTITUDE-Consortium/aptitude-trust-lists}"
COMMIT="${GITHUB_SHA:-}"

# shellcheck source=site-layout.sh
. "$(dirname "${BASH_SOURCE[0]}")/site-layout.sh"

FINGERPRINT="" ; FINGERPRINT_HEX=""
if [ -f "$OUTPUT_DIR/root-signer.pem" ]; then
  FINGERPRINT=$(openssl x509 -in "$OUTPUT_DIR/root-signer.pem" -noout -fingerprint -sha256 | sed 's/^[^=]*=//')
  FINGERPRINT_HEX=$(printf '%s' "$FINGERPRINT" | tr -d ':')
fi

API="$OUTPUT_DIR/api.html"
site_head "API" "How to fetch and verify the signed trust lists of the APTITUDE pilot." api > "$API"

# One row per published list, from the files that exist.
rows=""
for f in "$OUTPUT_DIR"/*.json; do
  [ -f "$f" ] || continue
  n=$(basename "$f"); b="${n%.json}"
  x=""; [ -f "$OUTPUT_DIR/$b.xml" ] && x="<code>/$b.xml</code>"
  j=""; [ -f "$OUTPUT_DIR/$n.jws" ] && j="<code>/$n.jws</code>"
  rows="$rows        <tr><td><code>/$n</code></td><td>$j</td><td>$x</td></tr>"$'\n'
done

# Fixed text with @@DOMAIN@@, @@FINGERPRINT@@, @@FINGERPRINT_HEX@@ and @@ROWS@@ placeholders: the code samples keep their own $ and quotes.
body=$(cat <<'BODY'
    <h1>API</h1>
    <p class="domain"><code>https://@@DOMAIN@@</code></p>
    <p class="lead">The trust lists are static files. Fetch them with a plain HTTPS <code>GET</code>, no account or key needed,
      and verify the signature against the trust anchor of this site.</p>

    <h2>Files</h2>
    <p>Every list exists as JSON (the Lists of Trusted Entities, unsigned), as a signed JSON Web Signature (JWS) and as XML.
      The <a href="#fetch">LoTL</a> points to all lists.</p>
    <table>
      <thead><tr><th scope="col">JSON</th><th scope="col">Signed JWS</th><th scope="col">XML</th></tr></thead>
      <tbody>
@@ROWS@@      </tbody>
    </table>
    <table>
      <thead><tr><th scope="col">Path</th><th scope="col">Content</th><th scope="col">Media type</th></tr></thead>
      <tbody>
        <tr><td><code>/&lt;list&gt;.json</code></td><td>List of Trusted Entities as <a href="https://www.etsi.org/deliver/etsi_ts/119600_119699/119602/">ETSI TS 119 602</a> JSON</td><td><code>application/json</code></td></tr>
        <tr><td><code>/&lt;list&gt;.json.jws</code></td><td>The same list as compact JWS: <code>header.payload.signature</code>, ES256, with the signing certificate in <code>x5c</code></td><td><code>application/octet-stream</code></td></tr>
        <tr><td><code>/&lt;list&gt;.xml</code></td><td>The list as ETSI TS 119 602 XML with an XAdES signature</td><td><code>application/xml</code></td></tr>
        <tr><td><code>/list_of_trusted_lists-EU.json</code></td><td>List of Trusted Lists: the locations of all lists</td><td><code>application/json</code></td></tr>
        <tr><td><code>/root-signer.pem</code></td><td>Trust anchor: the certificate that verifies every signature</td><td><code>application/x-x509-ca-cert</code></td></tr>
        <tr><td><code>/status.json</code></td><td>Build time, signing mode and the signed lists, for monitoring</td><td><code>application/json</code></td></tr>
      </tbody>
    </table>

    <h2 id="fetch">Fetch</h2>
    <p>Start at the List of Trusted Lists and follow the <code>PointersToOtherLoTE</code> in its <code>ListAndSchemeInformation</code>, or fetch a list directly.</p>
    <pre><code># the list of lists, and its pointers
curl -s https://@@DOMAIN@@/list_of_trusted_lists-EU.json \
  | jq -r '.LoTE.ListAndSchemeInformation.PointersToOtherLoTE[].LoTELocation'

# one list, signed
curl -s -o pid-providers.json.jws https://@@DOMAIN@@/pid-providers.json.jws

# the entities of a list (empty while the list has none)
curl -s https://@@DOMAIN@@/pid-providers.json | jq '.LoTE.TrustedEntitiesList // []'</code></pre>
    <pre><code>// browser or Node: the files allow cross-origin requests
const base = "https://@@DOMAIN@@";
const lote = await (await fetch(`${base}/pid-providers.json`)).json();
console.log(lote.LoTE.ListAndSchemeInformation.NextUpdate);</code></pre>

    <h2 id="verify">Verify</h2>
    <p>The signed form is the one to trust. Compare the fingerprint of <code>root-signer.pem</code> with the value below, which
      APTITUDE also publishes in its project documentation, and pin it. Then check that the <code>x5c</code> certificate of the
      JWS is that anchor and that the signature verifies.</p>
    <table>
      <thead><tr><th scope="col">Trust anchor</th><th scope="col">SHA-256 fingerprint</th></tr></thead>
      <tbody><tr><td><a class="btn" href="root-signer.pem" download>root-signer.pem</a></td><td><code class="fingerprint">@@FINGERPRINT@@</code></td></tr></tbody>
    </table>
    <pre><code>import base64, json, urllib.request
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec, utils

BASE = "https://@@DOMAIN@@"
PINNED = "@@FINGERPRINT_HEX@@"   # SHA-256 of the trust anchor, pinned out of band

def b64url(x): return base64.urlsafe_b64decode(x + "=" * (-len(x) % 4))
def get(path): return urllib.request.urlopen(f"{BASE}/{path}").read()

anchor = x509.load_pem_x509_certificate(get("root-signer.pem"))
assert anchor.fingerprint(hashes.SHA256()).hex().upper() == PINNED, "unexpected trust anchor"

head, payload, sig = get("pid-providers.json.jws").decode().strip().split(".")
header = json.loads(b64url(head))
signer = x509.load_der_x509_certificate(base64.b64decode(header["x5c"][0]))
der = serialization.Encoding.DER
assert signer.public_bytes(der) == anchor.public_bytes(der), "signed by another certificate"

raw = b64url(sig)                      # ES256: r || s, 32 bytes each
der_sig = utils.encode_dss_signature(int.from_bytes(raw[:32], "big"), int.from_bytes(raw[32:], "big"))
anchor.public_key().verify(der_sig, f"{head}.{payload}".encode(), ec.ECDSA(hashes.SHA256()))

lote = json.loads(b64url(payload))     # verified
print(lote["LoTE"]["ListAndSchemeInformation"]["NextUpdate"])</code></pre>
    <p>The XML form carries an enveloped XAdES signature; verify it with any XAdES library against the same anchor.</p>

    <h2 id="fresh">Freshness and caching</h2>
    <ul>
      <li><code>ListIssueDateTime</code> and <code>NextUpdate</code> in <code>ListAndSchemeInformation</code> bound the validity of a list; <code>LoTESequenceNumber</code> increases with each issue.</li>
      <li>The site is rebuilt on every change and every twelve hours. Files are served with <code>Cache-Control: max-age=600</code>, so polling every few hours is enough.</li>
      <li>Conditional requests with <code>If-None-Match</code> or <code>If-Modified-Since</code> return <code>304</code> when nothing changed.</li>
      <li>Responses carry <code>Access-Control-Allow-Origin: *</code>, so web applications can fetch the lists directly.</li>
    </ul>

    <h2 id="monitor">Monitoring</h2>
    <p><a href="status.json"><code>/status.json</code></a> reports <code>status</code>, <code>lastBuild</code>, <code>signingMode</code>
      (<code>yubihsm</code> when the key is held in the hardware security module) and one entry per list with its <code>signed</code> state.</p>
BODY
)
body="${body//@@DOMAIN@@/$TRUST_DOMAIN}"
body="${body//@@FINGERPRINT_HEX@@/$FINGERPRINT_HEX}"
body="${body//@@FINGERPRINT@@/$FINGERPRINT}"
body="${body//@@ROWS@@/$rows}"
printf '%s\n' "$body" >> "$API"
site_foot >> "$API"
echo "Generated $API"
