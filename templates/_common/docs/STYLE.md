# Style & Brand - <project>

<!-- The VISUAL contract. DESIGN/TEDD pin what the app DOES and its data shapes; this pins how it LOOKS and
     FEELS to use. The aesthetic is HUMAN-OWNED - /design proposes defaults from the domain, you decide.
     ux-agent reviews every visible surface against this; doc-stats reads the Palette hexes below and flags
     CSS colors that are NOT here, so the contract cannot silently drift. Fill the <...> in; delete a row
     that does not apply. An UNFILLED palette (still <hex>) is ignored - no false findings on a fresh doc. -->

## Vibe
- Mood: <2-4 words - e.g. earth-toned, saturated, naturalistic, calm, high-readability>
- Audience + context: <who uses this, and where>
- Reference: <a site/app whose feel you want, or "none">

## Reference (a picture beats prose)
<!-- Drop 1-3 reference screenshots (target designs, or a site whose feel you want) into docs/references/ and
     list them here. ux-agent describe_image's the BUILT surface and compares it to these - rendered pixels
     catch what a markup review cannot: an unstyled page because the CSS / framework never linked, a broken
     layout, off-palette colors as they actually paint. Offline: local files, no external tool. Optional but
     high-leverage for a UI-heavy project; the external UI tools (superdesign / shadcn) are listed in
     docs/UI-TOOLING.md and are NOT installed by the kit. -->
- <docs/references/target-home.png> - <what to emulate: layout, spacing, hierarchy>
- <or "none - the palette + type below are the whole contract">

## Palette
<!-- Name each color and give a 6-digit HEX. doc-stats extracts these and WARNs when project CSS uses colors
     outside this set. Keep it small - a real palette is ~6-10 colors, not a rainbow. -->
| Token   | Hex     | Use                          |
|---------|---------|------------------------------|
| bg      | <hex>   | page background              |
| surface | <hex>   | cards / panels               |
| text    | <hex>   | body text                    |
| muted   | <hex>   | secondary text               |
| primary | <hex>   | primary actions / links      |
| accent  | <hex>   | highlights                   |
| danger  | <hex>   | destructive actions          |
| border  | <hex>   | dividers / input outlines    |

## Typography
- Font (UI): <stack>    Font (headings): <stack, or same as UI>
- Scale (px): <e.g. 14 / 16 / 20 / 28 / 40>    Body line-height: <e.g. 1.6>
- Reading width: <e.g. prose capped at 70ch>

## Layout & density
- Spacing scale (px): <e.g. 4 / 8 / 16 / 24 / 32>
- Density: <compact | comfortable>    Corner radius: <px>
- Breakpoints (px): <e.g. 360 / 768 / 1200>

## Components (conventions - so surfaces stay consistent)
- Buttons: <how primary / secondary / destructive differ>
- Forms: <label placement, required marker, error style>
- Nav: <where it lives, what it links, how the active item reads>
- States: <what EMPTY / LOADING / ERROR look like>

## Motion
<!-- How the UI MOVES, in words a person can picture. The owner chooses it: /design proposes two or three
     directions and waits for your pick; /proto records a dated motion decision HERE, not in the design doc.
     This file is never locked, so motion is retuned at any time without an unlock. dad motion-check reads
     exactly two lines of this section: the kind line below, and (optionally) the minimum line in the
     comment at the end. A UI that should not move gets `no motion` on its Kind line. Example kinds:
     "parallax conveyor", "slow sway with fade swaps", "static". Words only - no formulas, no easing,
     no timings written as code; the picture is the contract. -->
- Kind: <the kind of motion>
- Depth: <how SPEED, BLUR, SIZE, OPACITY and HAZE change with DEPTH - what is far, what is near>
- Rotation / cycling: <what ROTATION or CYCLING looks like on screen - what moves, in which direction, how often something is replaced>
- Enter / leave: <how a new item ENTERS and how an old one LEAVES>
- Reduced motion: <what happens under prefers-reduced-motion - what holds still, what still changes>
<!-- Worked example (a parallax conveyor), to read and then replace:
     Photos drift from right to left all the time. A far photo is small, blurred and hazy and takes
     minutes to cross the frame; a near photo is large and sharp and crosses in a fraction of that time.
     A photo that leaves one edge is followed by the next one drifting in from the other. A new upload
     fades in, sharp, at the front. With reduced motion everything holds still and the photos change
     with a slow fade. -->
<!-- - Motion check minimum: 2% -->
<!-- The line above is an example, shown inside a comment so that nothing is declared yet. It raises the
     share of the frame that must change between two frames before dad motion-check calls the page
     moving; /design writes the real line when the chosen direction needs one (the default is 0.05%). -->

## Branding
- Logo: <path, or "none yet - wordmark: <name>">
- Voice: <e.g. plain, warm, no jargon>

## Accessibility floor (non-negotiable)
- WCAG AA contrast on text; a visible focus ring on every control; hit targets >= 44px; honor
  `prefers-reduced-motion`. ux-agent and (for web) the a11y build gate hold this line.
