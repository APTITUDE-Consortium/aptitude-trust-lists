# Signing

The trust lists are signed with a private key that never leaves a YubiHSM. This page describes the signer, how to set it up, and how the repository switches from the default `dev` mode to it.

## Signing modes

| Mode | Where it runs | Key | Use |
| --- | --- | --- | --- |
| `dev` (default today) | GitHub-hosted runner | SoftHSM2 token; a new key per run, or a stable key from the secret `SIGNING_KEY_PEM` with `certs/root-signer.pem` | Testing the service. A new key per run cannot be pinned. |
| `yubihsm` | The signer runner of this repository | Key on the YubiHSM of this repository | Production |
| `softhsm` | The signer runner | Persistent SoftHSM2 token | Staging |

`DEFAULT_SIGNING_MODE` (repository variable, `yubihsm` today) selects the mode of scheduled, push and manual runs; a manual run can choose another mode. The `deploy` job does not publish a `dev` build while the default is a hardware mode, because a site signed with an ephemeral key carries another trust anchor than the production site.

## The signer

The signer is an *instance* on the signer host `carol` of the SIROS Foundation, which runs several independent instances side by side. This instance has

- its own YubiHSM and its own root certificate;
- its own system user `sg-aptitude-trust-lists`, which is not root, and its own group `hsm-aptitude-trust-lists`. A udev rule gives only this group access to the USB device of the HSM, so the instance cannot open the HSM of another instance and the other way round;
- its own GitHub runner for this repository with the labels `signer` and `aptitude-trust-lists`. The workflow selects it with `runs-on: [self-hosted, Linux, X64, signer, aptitude-trust-lists]`;
- a PKCS#11 configuration of its own (`YUBIHSM_PKCS11_CONF`), so every job of the instance sees its HSM and no other.

`scripts/signer-host.sh` creates and manages the instances; it is the same script that serves every instance of the host (the maintained copy lives in `sirosfoundation/trust-lists`).

```sh
# on the signer host
./signer-host.sh list-hsm                      # serial numbers of the attached YubiHSMs
sudo ./signer-host.sh packages
sudo ./signer-host.sh add aptitude-trust-lists \
  --hsm-serial 0034332292 \
  --repo APTITUDE-Consortium/aptitude-trust-lists \
  --runner-token "$(gh api -X POST repos/APTITUDE-Consortium/aptitude-trust-lists/actions/runners/registration-token --jq .token)"
./signer-host.sh status
```

## HSM assignment

The YubiHSM with serial number **0034332292** on `carol` belongs to this repository, `APTITUDE-Consortium/aptitude-trust-lists`. `scripts/assignments.conf` records the assignment, and `signer-host.sh` reads it next to the script, so `add` refuses to attach this HSM to any other instance and refuses to attach another HSM to this instance. Releasing the HSM takes an explicit `unassign <serial> --confirm-hsm-wiped` after the HSM has been reset. Changes to the assignment are changes to `scripts/assignments.conf` and go through review by the repository owners.

## Key ceremony

The ceremony of 2026-11-30 ran on `carol` with the HSM at factory state. The commands below are the ones that ran. The positional syntax of `yubihsm-shell` differs between releases (2.7.1 here), so run `help put authkey` and `help generate asymmetric` first when repeating it.

| Object | ID | Label | Domain | Capabilities |
| --- | --- | --- | --- | --- |
| Admin authentication key | `0x0002` | `aptitude-admin` | all | all; replaced the factory key `0x0001`, which was deleted |
| Wrap key (AES-256) | `0x0300` | `aptitude-wrap` | 1 | `export-wrapped`, `import-wrapped` |
| Signing key (P-256) | `0x0301` | `aptitude-trust-lists-signing` | 1 | `sign-ecdsa`, `exportable-under-wrap` |
| Root certificate | `0x0301` | `aptitude-trust-lists-root` | 1 | opaque object, read with `get-opaque` |
| Operational authentication key | `0x0310` | `aptitude-trust-lists-ops` | 1 | `sign-ecdsa`, `get-opaque`, `get-log-entries` |

A temporary ceremony key (`0x0311`, `sign-ecdsa,put-opaque,get-opaque,delete-opaque`) stored the certificate and was deleted afterwards. The passwords and the wrap key material sit offline with the repository owners.

```text
yubihsm-shell -C yhusb://serial=0034332292
> session open 1 password                        # factory default
> put authkey 0 0x0002 aptitude-admin all all all <admin password>
> session close 0
> session open 2 <admin password>
> delete 0 0x0001 authentication-key
> put wrapkey 0 0x0300 aptitude-wrap 1 export-wrapped,import-wrapped sign-ecdsa,exportable-under-wrap <32 bytes hex>
> generate asymmetric 0 0x0301 aptitude-trust-lists-signing 1 sign-ecdsa,exportable-under-wrap ecp256
> put authkey 0 0x0310 aptitude-trust-lists-ops 1 sign-ecdsa,get-opaque,get-log-entries none <ops password>
> put authkey 0 0x0311 aptitude-ceremony 1 sign-ecdsa,put-opaque,get-opaque,delete-opaque none <ceremony password>
> put option 0 force-audit 01
```

The root certificate comes from `tsl-tool` (v0.8.4) signing with the ceremony key, and the tool stores it in the HSM under the label `aptitude-trust-lists-root`:

```sh
export YUBIHSM_PKCS11_CONF=/etc/signers/aptitude-trust-lists/yubihsm_pkcs11.conf
tsl-tool -selfsign-cert \
  -pkcs11-uri "pkcs11:module=/usr/lib/x86_64-linux-gnu/pkcs11/yubihsm_pkcs11.so;pin=0311<ceremony password>;token=YubiHSM" \
  -key-label aptitude-trust-lists-signing -key-id 0301 -cert-label aptitude-trust-lists-root \
  -subject "APTITUDE Trust Lists" -days 3650 -output certs/root-signer.pem
```

`certs/root-signer.pem` is the trust anchor: subject `CN=APTITUDE Trust Lists`, valid to 2036-11-27, SHA-256 fingerprint `AD:D3:26:AE:6E:FB:07:FE:0B:4D:0D:03:49:52:61:B5:9C:06:CD:7C:E4:53:C5:C3:8C:C8:E3:33:A5:B1:F4:A7`. The operational key signs and reads the certificate and cannot create, delete or export anything.

### Audit log

`force-audit` is on: the HSM refuses every operation once its 62-entry log buffer is full and unread. The operational key holds `get-log-entries` so that the signer host can read the log into `/var/log/signers/` and mark it consumed. The entries of the ceremony are in `/var/log/signers/aptitude-trust-lists-audit-ceremony.log`.

### Backup

The signing key is `exportable-under-wrap`. A second YubiHSM receives a copy by loading the same wrap key material (`put wrapkey`), then `get wrapped` on this HSM and `put wrapped` on the second one, following `docs/hsm-ceremony.md` of the SIROS `wrpac-ca-workflows` repository.

## Repository settings

| Kind | Name | Value |
| --- | --- | --- |
| Secret | `YUBIHSM_PKCS11_MODULE` | `/usr/lib/x86_64-linux-gnu/pkcs11/yubihsm_pkcs11.so` |
| Secret | `YUBIHSM_PIN` | `0310` followed by the ops password |
| Secret | `YUBIHSM_TOKEN_LABEL` | `YubiHSM` |
| Secret | `YUBIHSM_KEY_LABEL` | `aptitude-trust-lists-signing` |
| Secret | `YUBIHSM_CERT_LABEL` | `aptitude-trust-lists-root` |
| Secret | `YUBIHSM_KEY_ID` | `0301` |
| Variable | `DEFAULT_SIGNING_MODE` | `yubihsm` once the runner and the secrets exist |

The workflow checks, before it signs, that the certificate in the HSM matches the key and that `certs/root-signer.pem` is that certificate.

## Switching

1. Set up the instance and run the ceremony.
2. Merge the pull request with `certs/root-signer.pem`.
3. Add the secrets, then run `Publish Trust Lists` by hand with `signing_mode` set to `yubihsm`.
4. Set `DEFAULT_SIGNING_MODE` to `yubihsm`.

Until step 4 the scheduled runs sign in `dev` mode.
