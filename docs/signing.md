# Signing

The trust lists are signed with a private key that never leaves a YubiHSM. This page describes the signer, how to set it up, and how the repository switches from the default `dev` mode to it.

## Signing modes

| Mode | Where it runs | Key | Use |
| --- | --- | --- | --- |
| `dev` (default today) | GitHub-hosted runner | SoftHSM2 token; a new key per run, or a stable key from the secret `SIGNING_KEY_PEM` with `certs/root-signer.pem` | Testing the service. A new key per run cannot be pinned. |
| `yubihsm` | The signer runner of this repository | Key on the YubiHSM of this repository | Production |
| `softhsm` | The signer runner | Persistent SoftHSM2 token | Staging |

`DEFAULT_SIGNING_MODE` (repository variable) selects the mode of scheduled and push runs. A manual run can override it.

## The signer

The signer is an *instance* on the signer host `carol` of the SIROS Foundation, which runs several independent instances side by side. This instance has

- its own YubiHSM and its own root certificate;
- its own system user `sg-aptitude-trust-lists`, which is not root, and its own group `hsm-aptitude-trust-lists`. A udev rule gives only this group access to the USB device of the HSM, so the instance cannot open the HSM of another instance and the other way round;
- its own GitHub runner for this repository with the labels `signer` and `aptitude-trust-lists`. The workflow selects it with `runs-on: [self-hosted, Linux, X64, signer, aptitude-trust-lists]`;
- a PKCS#11 configuration of its own (`YUBIHSM_PKCS11_CONF`), so every job of the instance sees its HSM and no other.

`scripts/signer-host.sh` creates and manages the instances; it is the same script that serves every instance of the host.

```sh
# on the signer host
./signer-host.sh list-hsm                      # serial numbers of the attached YubiHSMs
sudo ./signer-host.sh packages
sudo ./signer-host.sh add aptitude-trust-lists \
  --hsm-serial <serial of the APTITUDE HSM> \
  --repo APTITUDE-Consortium/aptitude-trust-lists \
  --runner-token "$(gh api -X POST repos/APTITUDE-Consortium/aptitude-trust-lists/actions/runners/registration-token --jq .token)"
./signer-host.sh status
```

## Key ceremony

The ceremony runs on the signer host, with the person who holds the admin password present. The HSM belongs to this instance only. **Check the argument order before typing:** the positional syntax of `yubihsm-shell` differs between releases, so run `help put authkey`, `help generate asymmetric` and `help put option` first and adapt. What must hold: the labels below, `sign-ecdsa` and `get-opaque` as the only capabilities of the operational key, and a ceremony key that is deleted at the end.

```text
yubihsm-shell -C yhusb://serial=<serial>
> session open 1 password                       # factory default; replace it first
> put authkey 0 0x0002 admin 1 all all <new admin password>
> session close 0
> session open 2 <admin password>
> delete 0 0x0001 authentication-key             # the factory key

> generate asymmetric 0 0x0301 aptitude-trust-lists-signing 1 sign-ecdsa ecp256
> put authkey 0 0x0310 aptitude-trust-lists-ops 1 sign-ecdsa,get-opaque none <ops password>
> put authkey 0 0x0311 ceremony 1 sign-ecdsa,put-opaque,get-opaque none <ceremony password>
> put option force-audit 01
```

Create the root certificate for the key with the ceremony key (the tool stores it in the HSM and writes the public certificate):

```sh
export YUBIHSM_PKCS11_CONF=/etc/signers/aptitude-trust-lists/yubihsm_pkcs11.conf
tsl-tool -selfsign-cert \
  -pkcs11-uri "pkcs11:module=/usr/lib/x86_64-linux-gnu/pkcs11/yubihsm_pkcs11.so;pin=0311<ceremony password>;token=YubiHSM" \
  -key-label aptitude-trust-lists-signing -cert-label aptitude-trust-lists-root \
  -subject "APTITUDE trust lists" -days 3650 -output certs/root-signer.pem
```

Then delete the ceremony key (`delete 0 0x0311 authentication-key`), commit `certs/root-signer.pem` through a pull request, and store the admin and ops passwords offline. A wrapped backup on a second HSM follows the procedure of the SIROS `wrpac-ca-workflows` repository (`docs/hsm-ceremony.md`); decide at generation whether the key may be exported under wrap, because `exportable-under-wrap` cannot be added later.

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
