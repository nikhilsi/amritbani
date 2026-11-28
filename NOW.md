# Now

**Last Updated:** November 28, 2026

## Phase: spec done, build next

The spec ([docs/spec.md](docs/spec.md)) is approved by Nikhil and was revised after an independent review. All 25 findings are answered in [docs/reviews/2026-11-28-spec-review.md](docs/reviews/2026-11-28-spec-review.md). Next, the build steps (spec section 6) become CenterEye tasks.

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

The build steps are CenterEye tasks in the amritbani area, #636 to #647, each saying what done means. Steps 1 to 5 (up to the first milestone) are P1.

1. Step 1 (#636): the text pipeline (fetch, line-ID mapping, build, validate).
2. Step 2 (#637): the app shell.
