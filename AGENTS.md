# Agent instructions

Trust lists of the APTITUDE pilot: ETSI TS 119 602 Lists of Trusted Entities (LoTE), ETSI TS 119 612 Trust Status Lists (TSL) and a List of Trusted Lists (LoTL), signed with a key in a YubiHSM and published as a static site at <https://trust-lists.aptitude.digital-identity-wallet.eu>. The service derives from `sirosfoundation/trust-lists`; the tool that builds and signs the lists is `tsl-tool` from `sirosfoundation/g119612`.

## How to make a change

1. Branch from `main` (`git switch -c <topic>`). `main` receives changes through pull requests only.
2. Change the files, then check them (see *Checks before a pull request*).
3. Commit with a short imperative subject and a body that says what changes and why. End every commit message with the attribution lines the session gives.
4. Push the branch and open a pull request with `gh pr create`. Keep title and description short and factual: what the change does, what it needs from the reviewer, the attribution line for the description. Put analysis and discussion in the chat.
5. Always give pull requests as full URLs (`https://github.com/APTITUDE-Consortium/aptitude-trust-lists/pull/N`), never a bare `#N`.
6. Reviews come from `@APTITUDE-Consortium/wp2-leads` (`.github/CODEOWNERS`). Merge (squash) only after a human has approved the pull request: an `APPROVED` review, not only green checks. Reply to every review thread, bot threads included, and resolve those you have addressed.
7. A change that is not yours to decide (a new trust anchor, an HSM assignment, a signing-mode switch) goes into the pull request as a question to the owners.

Write documentation and pull-request text as positive statements: say what a thing does.

### Checks before a pull request

- **Lists** (`lists/**`): the `Validate PR` check builds every list with `tsl-tool` unsigned. Run the same locally with the pinned tool version:

  ```sh
  # tsl-tool: https://github.com/sirosfoundation/g119612/releases (version pinned in .github/workflows/*.yml)
  for d in lists/*/; do
    tmp=$(mktemp -d); p=$(mktemp --suffix=.yaml)
    OUTPUT_DIR="$tmp" LIST_DIR="$d" PKCS11_URI= PKCS11_KEY_LABEL= PKCS11_CERT_LABEL= PKCS11_KEY_ID= envsubst < "$d/.pipeline.yaml" > "$p"
    sed -i -E '/^[[:space:]]*-[[:space:]]*("")?[[:space:]]*$/d' "$p"   # unsigned: drop empty signing arguments
    tsl-tool "$p"
  done
  ```

- **Site** (`scripts/`, `static/`): build into a scratch directory with sample files and read the result.

  ```sh
  mkdir -p /tmp/site && cp -r static certs/root-signer.pem /tmp/site/
  for f in pid-providers.json pid-providers.json.jws list_of_trusted_lists-EU.json; do curl -s https://aptitude-consortium.github.io/aptitude-trust-lists/$f -o /tmp/site/$f; done
  bash scripts/build-index.sh /tmp/site && bash scripts/build-api.sh /tmp/site
  ```

  Run the code samples of `api.html` before changing them; they are documentation that has to work.

- **Workflows** (`.github/workflows/`): `python3 -c "import yaml,sys; yaml.safe_load(open(sys.argv[1]))" <file>` and re-read every `${{ }}` expression for the cases push, schedule, and manual run with and without `DEFAULT_SIGNING_MODE`.

## Repository

```text
lists/<list>/scheme.yaml          scheme metadata: type URI, operator, territory, sequenceNumber, distribution point
lists/<list>/.pipeline.yaml       tsl-tool pipeline; ${LIST_DIR}, ${OUTPUT_DIR}, ${PKCS11_*} come from the workflow
lists/<list>/entities/<e>/        entity.yaml plus cert.pem or key.jwk
lists/aptitude-lotl/lotl.yaml     the LoTL: pointers to the lists, with their canonical locations
certs/root-signer.pem             the trust anchor (certificate of the HSM key)
scripts/site-layout.sh            page frame shared by the pages: head, navigation, footer
scripts/build-index.sh            landing page      scripts/build-api.sh   api.html      scripts/build-status.sh   status.json
scripts/hsm-audit-drain.sh        reads and clears the HSM audit log
scripts/signer-host.sh            multi-instance signer host manager (copy; see Signer)
scripts/assignments.conf          which HSM belongs to which instance
static/                           stylesheet and logos
docs/signing.md                   signing modes, signer, key ceremony, secrets
```

Lists: `pid-providers` (`EUPIDProvidersList`), `wallet-providers` (`EUWalletProvidersList`), `wrpac-providers` (`EUWRPACProvidersList`), `wrprc-providers` (`EUWRPRCProvidersList`), `eaa-providers` (`EUPubEAAProvidersList`), `aptitude-lotl` (`EUListOfTrustedLists`). Each LoTE is published as `.json`, `.json.jws` and `.xml`. The lists have no entities yet; entities come from the APTITUDE registration process, and CA roots are added by pull request after review by the supervisor team.

### Adding or changing an entity

Create `lists/<list>/entities/<name>/entity.yaml` (format in `README.md`) with `cert.pem` or `key.jwk` next to it, and open a pull request. The pipeline increments the sequence numbers (`increment-lote-sequence`); leave `sequenceNumber` in `scheme.yaml` alone unless the list is reset by decision of the owners. Entity statuses and service types are ETSI URIs (`http://uri.etsi.org/TrstSvc/TrustedList/Svcstatus/granted`, `.../Svctype/CA/QC`).

### Site facts

- Links inside the pages are relative, so the pages work under the canonical name and under `https://aptitude-consortium.github.io/aptitude-trust-lists/`. The signed content (LoTL pointers, distribution points) names the canonical domain by design.
- GitHub Pages serves one name per site. With the custom domain set, the `github.io` address redirects to it; without it, the canonical name answers 404. The custom domain is set once the DNS entry `trust-lists.aptitude.digital-identity-wallet.eu` CNAME `aptitude-consortium.github.io` resolves, then HTTPS is enforced (`gh api -X PUT repos/APTITUDE-Consortium/aptitude-trust-lists/pages -f cname=… ` and `-F https_enforced=true`). A redirect is part of the deployment: after changing the setting, deploy again.
- Pages answers `Access-Control-Allow-Origin: *` and `Cache-Control: max-age=600`; `api.html` documents both.

## Signing

`DEFAULT_SIGNING_MODE` (repository variable) is `yubihsm`. Push, schedule and manual runs with `signing_mode: default` use it. Modes: `dev` (SoftHSM, ephemeral key, GitHub-hosted runner), `softhsm` (persistent token), `yubihsm` (the signer runner on `carol`).

- A site signed in `dev` mode carries another trust anchor than the production site and every client that pinned the anchor rejects it. The `deploy` job refuses to publish a `dev` build while the default is a hardware mode. Test in `dev` with a branch or a fork, never by deploying.
- The trust anchor is `certs/root-signer.pem`. The workflow stops when the certificate in the token is not the one for the signing key or is not the published anchor. A changed anchor is a decision of the owners and needs a coordinated cutover with all relying parties.
- `tsl-tool` is pinned (`version:` in every workflow, currently v0.8.5). The signer host has no AVX2: use releases built for baseline x86-64 (v0.8.4 and later). Move the pin in one pull request across all workflows and run `Publish Trust Lists` by hand to confirm.
- Key ID `0301` and labels `aptitude-trust-lists-signing` / `aptitude-trust-lists-root` come from the repository secrets `YUBIHSM_*` (`docs/signing.md`). The values of secrets are never printed, committed or pasted into pull requests. Passwords and wrap-key material sit offline with the owners.

### The signer

The signer is an instance on the host `carol` (netbird; reach it by IP, the short name does not resolve; `ssh root@<ip>` with the maintainer's key). `scripts/signer-host.sh` manages instances: each has its own non-root user `sg-<name>`, group `hsm-<name>`, udev rule for one HSM serial, systemd-hardened GitHub runner (labels `signer`, `<name>`), PKCS#11 configuration and audit directory. The maintained copy of the script lives in `sirosfoundation/trust-lists`; change it there and copy it here.

- **HSM assignment.** YubiHSM serial `0034332292` belongs to this repository (`scripts/assignments.conf`). `signer-host.sh` refuses to attach an assigned HSM to another instance. Changing an assignment is a pull request to the owners and, for a release, `unassign <serial> --confirm-hsm-wiped` after the HSM has been reset.
- **Audit log.** The HSM runs with `force-audit`: when its 62 log entries are unread it refuses every operation (`CKR_DEVICE_MEMORY`, a crash in the module's find call, "Log buffer is full and forced audit is set"). `scripts/hsm-audit-drain.sh` reads and clears the log into `$YUBIHSM_AUDIT_DIR/audit.log` before each list (a list takes about 35 entries). Keep the drain in front of every signing step.
- **Tooling quirks.** `pkcs11-tool` (OpenSC 0.27) crashes in `yubihsm_pkcs11.so`; use `yubihsm-shell` to inspect the token. `yubihsm_pkcs11.conf` takes only `connector = yhusb://serial=<serial>`; any other option, `debug` included, aborts the module. A `yubihsm-shell` run that does not close its session keeps the slot for about 30 seconds, and the next session then gets a different id: wait, then use session 0, and always `session close`. Ubuntu 26.04 has no `yubihsm-connector`; the direct USB backend needs `libyubihsm-usb2`.
- **Objects on the HSM.** `0x0002` admin, `0x0300` wrap key, `0x0301` signing key and its certificate, `0x0310` operational key (`sign-ecdsa`, `get-opaque`, `get-log-entries`). The ceremony and the object table are in `docs/signing.md`.

## Related repositories

- `sirosfoundation/g119612`: `tsl-tool` (pipelines, signers, releases by tag).
- `sirosfoundation/trust-lists`: the SIROS trust lists and the maintained `signer-host/` tooling.
- `APTITUDE-Consortium/aptitude-eudi-wallet-specs`: specifications and the credential catalogue.
- `APTITUDE-Consortium/aptitude-wp2-deliverables`: deliverable D2.3, which describes the trust services this repository runs.
