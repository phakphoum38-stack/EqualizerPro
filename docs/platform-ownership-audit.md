# Platform ownership and third-party audit

Verification date: 2026-12-31 (reviewed again during the parallel CI closeout)

## Repository evidence

| Item | Finding | Evidence |
| --- | --- | --- |
| Source repository | Verified repository: `phakphum12345/EqualizerPro-player` | https://github.com/phakphum12345/EqualizerPro-player |
| Repository ownership type | GitHub API reports this repository as a fork and template; do not treat the upstream project as owned by this account | https://api.github.com/repos/phakphum12345/EqualizerPro-player |
| License | Repository metadata reports MIT | Repository API above |
| GitHub Pages | `has_pages=false`; no Pages deployment is configured | Repository API above |
| GitHub releases | Releases API returned an empty list at verification time | https://api.github.com/repos/phakphum12345/EqualizerPro-player/releases |
| GitHub downloads | `has_downloads=false` | Repository API above |
| Homepage | Repository homepage is null | Repository API above |
| App Store / Google Play listing | No ownership evidence found in repository metadata or the inspected README. Do not claim either store listing belongs to this project. | Requires account-owner confirmation before publishing |

## Name collisions — not this project

- https://tachyonfactory.com/equalizerpro/ describes a separate historical iOS Equalizer Pro product by Tachyon Factory / mix1009. It is not evidence of ownership or affiliation with this Flutter repository.
- https://equalizerpro.com is associated with a Windows equalizer product and is not linked from this repository metadata. Do not use it as the project homepage.
- Search results also include third-party APK catalog pages for similarly named Android applications. Do not download, redistribute, or attribute those APKs to this project.

## Repository documentation risks observed

The default-branch README at verification time claims inline YouTube playback on Android/iOS/macOS/web and links build workflows under a different GitHub owner. These claims are inconsistent with the new external-link-only YouTube implementation and the actual repository owner. PR #8 contains the intended README correction; do not represent the correction as deployed until merged.

## Deployment status

The repository API reports GitHub Pages disabled, no homepage, no GitHub releases, and downloads disabled. This remains a metadata audit, not proof that the owner has no separate private deployment. No live deployment URL is verified by this audit.

## Required follow-up

1. Owner must confirm the canonical project website/domain, if any.
2. Owner must confirm whether Google Play / Apple App Store developer accounts exist and provide listing URLs before they are marked owned.
3. Correct default-branch README links and product claims after the related PRs merge.
4. Review third-party package licenses from the resolved dependency graph before shipping; this audit does not grant permission to copy third-party source code.
5. Do not publish unsigned iOS archives or debug-signed Android builds as production-ready releases.

## Audit interpretation

This audit records repository and public listing metadata observed during the review. It does not establish ownership of similarly named third-party apps, domains, or packages, and it must be refreshed before any release or public ownership claim.

## Evidence maintenance

Record the canonical project URL, package identifier, evidence date and source URL for each ownership or license finding. Re-check external listings and license terms before release; do not infer project ownership from a matching display name.
