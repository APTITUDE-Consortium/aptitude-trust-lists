#!/usr/bin/env bash
# Page frame of the landing page and the API page: head, navigation and footer in the look of the
# APTITUDE website. Sourced by build-index.sh and build-api.sh, which set REPO_URL, COMMIT, YEAR and BUILD_TIME.

GITHUB_SVG='<svg viewBox="0 0 24 24" aria-hidden="true"><path fill-rule="evenodd" clip-rule="evenodd" d="M12 .5C5.73.5.66 5.57.66 11.84c0 5.02 3.25 9.27 7.76 10.77.57.1.78-.25.78-.55 0-.27-.01-1-.02-1.96-3.16.69-3.83-1.52-3.83-1.52-.52-1.32-1.27-1.67-1.27-1.67-1.04-.71.08-.69.08-.69 1.15.08 1.76 1.18 1.76 1.18 1.02 1.76 2.69 1.25 3.34.96.1-.74.4-1.25.72-1.54-2.52-.29-5.18-1.26-5.18-5.6 0-1.24.44-2.25 1.17-3.04-.12-.29-.51-1.45.11-3.02 0 0 .96-.31 3.15 1.16.91-.25 1.89-.38 2.86-.38.97 0 1.95.13 2.86.38 2.18-1.47 3.14-1.16 3.14-1.16.62 1.57.23 2.73.11 3.02.73.79 1.17 1.8 1.17 3.04 0 4.35-2.67 5.31-5.21 5.59.41.35.78 1.05.78 2.12 0 1.53-.01 2.76-.01 3.14 0 .31.21.66.79.55 4.5-1.5 7.75-5.75 7.75-10.77C23.34 5.57 18.27.5 12 .5Z"/></svg>'

# site_head <title> <description> <current: index|api>   prints the document start up to <main>
site_head() {
  local title="$1" description="$2" current="${3:-}" cur_index="" cur_api=""
  [ "$current" = index ] && cur_index=' aria-current="page"'
  [ "$current" = api ] && cur_api=' aria-current="page"'
  cat <<HEADER
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>${title} — APTITUDE</title>
  <meta name="description" content="${description}">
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
          <li><a href="./"${cur_index}>Trust lists</a></li>
          <li><a href="api.html"${cur_api}>API</a></li>
          <li><a href="https://aptitude-consortium.github.io/aptitude-eudi-wallet-specs/latest/">Specifications</a></li>
          <li><a href="https://aptitude.digital-identity-wallet.eu">Project website</a></li>
          <li><a class="social-icon" href="${REPO_URL}" aria-label="APTITUDE trust lists on GitHub">${GITHUB_SVG}</a></li>
        </ul>
      </nav>
    </div>
  </header>

  <main id="content" class="site-main">
HEADER
}

# site_foot   prints the end of <main>, the footer and the end of the document
site_foot() {
  BUILD_REF=""
  if [ -n "$COMMIT" ]; then
    BUILD_REF=" &middot; <a href=\"${REPO_URL}/commit/${COMMIT}\">${COMMIT:0:7}</a>"
  fi
  cat <<FOOTER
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
}
