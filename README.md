# aptitude-trust-lists

Trust lists of the APTITUDE pilot for the European Digital Identity Wallet ecosystem: [ETSI TS 119 602](https://www.etsi.org/deliver/etsi_ts/119600_119699/119602/) Lists of Trusted Entities (LoTE), [ETSI TS 119 612](https://www.etsi.org/deliver/etsi_ts/119600_119699/119612/) Trust Status Lists (TSL) and a List of Trusted Lists (LoTL).

**Live site:** <https://trust-lists.aptitude.digital-identity-wallet.eu>

The service follows the trust-list service of the SIROS Foundation ([sirosfoundation/trust-lists](https://github.com/sirosfoundation/trust-lists), BSD 2-Clause), and the site follows the look of the [APTITUDE website](https://aptitude.digital-identity-wallet.eu).

## How it works

1. Each trust list is a directory under `lists/` with a `scheme.yaml`, a `.pipeline.yaml` and its entities as YAML and certificates.
2. A pull request adds, changes or removes an entity. The `Validate PR` check builds every list.
3. On merge to `main`, and every twelve hours, the `Publish Trust Lists` workflow runs [tsl-tool](https://github.com/sirosfoundation/g119612), signs each list and deploys the result to GitHub Pages.
4. The site lists every list with its JSON, XML and signed (JWS) form, and the trust anchor. The [API page](https://trust-lists.aptitude.digital-identity-wallet.eu/api.html) shows how to fetch and verify them.

Agents and contributors find the working agreements, the signing setup and the known pitfalls in [AGENTS.md](AGENTS.md).

## Lists

| Directory | Type (ETSI TS 119 602) | Content |
| --- | --- | --- |
| `lists/pid-providers` | `EUPIDProvidersList` | Providers of Person Identification Data |
| `lists/wallet-providers` | `EUWalletProvidersList` | Wallet Providers |
| `lists/wrpac-providers` | `EUWRPACProvidersList` | Access Certificate Authorities for wallet-relying parties; the roots of each CA provider |
| `lists/wrprc-providers` | `EUWRPRCProvidersList` | Providers of registration certificates for wallet-relying parties |
| `lists/eaa-providers` | `EUPubEAAProvidersList` | Providers of electronic attestations of attributes |
| `lists/aptitude-lotl` | `EUListOfTrustedLists` | Points to the lists above |

The lists have no entities yet. Entities come from the registration process of APTITUDE; the CA roots are added by pull request after review by the supervisor team.

## Adding an entity

1. Create `lists/<list>/entities/<name>/entity.yaml`:

   ```yaml
   names:
     - language: en
       value: "Example Organisation"
   entityId: "https://example.org"
   status: "http://uri.etsi.org/TrstSvc/TrustedList/Svcstatus/granted"
   address:
     postal:
       streetAddress: "Example 123"
       locality: "City"
       postalCode: "12345"
       countryName: "XY"
     electronic:
       - "https://example.org/"
   informationURI:
     - language: en
       value: "https://information.example.org"
   services:
     - serviceNames:
         - language: en
           value: "Access certificate issuance"
       serviceType: "http://uri.etsi.org/TrstSvc/Svctype/CA/QC"
       status: "http://uri.etsi.org/TrstSvc/TrustedList/Svcstatus/granted"
   ```

2. Add the certificate as `cert.pem`, or a key as `key.jwk`, next to it.
3. Open a pull request.

## Repository structure

```text
lists/<list>/
  scheme.yaml            scheme metadata (type, operator, territory, distribution point)
  .pipeline.yaml         pipeline of tsl-tool
  entities/<entity>/     entity.yaml with cert.pem or key.jwk
certs/root-signer.pem    the published trust anchor
scripts/                 landing page, API page, status file, audit-log drain and the signer host script
static/                  logos and the stylesheet of the site
docs/signing.md          signing modes, the signer and its key ceremony
```

## Signing and hosting

[docs/signing.md](docs/signing.md) describes the signing modes, the signer (a YubiHSM of its own on a signer host that runs several independent instances, each with its own non-root runner user), and how the repository switches from `dev` to `yubihsm` signing.

The site is served by GitHub Pages at `trust-lists.aptitude.digital-identity-wallet.eu`; the DNS name is a CNAME to `aptitude-consortium.github.io`.

## License

BSD 2-Clause, see [LICENSE](LICENSE). The service is derived from the trust-list service of the SIROS Foundation and SUNET.
