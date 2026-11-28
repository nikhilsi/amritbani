# Now

**Last Updated:** November 28, 2026

## Phase: spec

The spec is drafted in [docs/spec.md](docs/spec.md). It waits for Nikhil's approval. An independent review follows, then the build steps become CenterEye tasks.

## Decided (Nov 28)

- Name and site: AmritBani, amritbani.app (registered at Cloudflare).
- A reader like GitaVani with Play at every level. The line being recited lights up. It remembers where you stopped. Speed control.
- All books in: Sri Guru Granth Sahib Ji and the Dasam Granth, with the banis as lists pointing into them.
- The first cut is the full app. iPhone first. Downloads at run time are fine.
- Text from BaniDB only. Audio from Khalis Foundation first. Licensing is Nikhil's call.
- The BaniDB partner form went in on Nov 28. The build doesn't wait for the reply.
- The spec's nine open questions are answered (spec section 8): Learn in version one; both books inside the app; audio from our own Cloudflare R2 copies; SGPC length by default with the choices easy to find; Bhai Rajinderpal Singh for the daily banis and Master Darshan Singh Ji for the whole books, with other voices a tap away; 0.75x added; Dukh Bhanjani Sahib plays without the highlight for now; Android after the iPhone beta.
- Nikhil asks the friend about his recordings once a beta is in his hands.

## Approval line (Nikhil, Nov 28)

"I approve and authorize claude code to do the comits, ushes, testing, etc for this new app we are building."

- Covered: commits, pushes and testing in this repo, without stopping to ask.
- Still needs Nikhil's go each time: TestFlight uploads, App Store submissions, website deploys, DNS changes and anything paid.

## Next

1. Nikhil approves the short spec.
2. Independent review of `docs/spec.md`. Every finding gets a written answer in `docs/reviews/`.
3. Build steps become tasks (spec section 6).
