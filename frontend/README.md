# Citizen Service Frontend Style Guide

This guide records the visual patterns currently used by the static frontend. It is a reference for extending the existing site, not a redesign specification. The implementation roadmap is in [`../IMPLEMENTATION_PLAN.md`](../IMPLEMENTATION_PLAN.md).

## Visual direction

The site uses a technology-oriented template style: deep navy backgrounds, bright blue highlights, rounded controls, and occasional orange or coral accents. The current page mixes template styles with custom report-form and map styles, so treat the values below as the existing palette and reuse them consistently when adding screens.

## Colors in use

| Use | Color | Current examples |
| --- | --- | --- |
| Deep navy | `#00204A` | Page and report surfaces |
| Navy gradient end | `#003366` | Report form background |
| Primary blue | `#4B8EF1` | Links, headings, focus states, primary actions |
| Blue hover | `#3A7BD4` | Report submit hover |
| Orange accent | `#E64B0E` | Emphasized heading text |
| Orange gradient | `#FF4500` to `#FF8C00` | Template gradient button |
| Coral map action | `#F75D59`, hover `#E54C48` | Map search button (inline page CSS) |
| Muted text | `#AFAFAF` | Paragraph text in the template styles |
| White | `#FFFFFF` | Form fields, buttons, and some surfaces |
| Form border | `#C8D2DF` | Responsive form controls |

## Typography

- Use **Roboto**, with a sans-serif fallback. It is the global font in the main stylesheet.
- Body copy is generally 15px with a generous 30px line height in the template styles. The report form and map use inherited sizing in places.
- Section headings are typically 30px and bold. The hero heading scales with viewport width using `clamp()` in `responsive.css`.
- Keep body text readable against its surface; muted gray text is currently used on dark backgrounds.

## Layout and surfaces

- The page is built with Bootstrap containers, rows, and columns, with template sections such as the header, hero, services, report form, and map.
- Use centered content containers and preserve the existing section spacing and responsive behavior.
- The report form uses a dark navy gradient, rounded corners, and internal padding. Inputs are white, full width, and rounded, with a blue focus treatment.
- The map is full width within its container, has a rounded edge in the responsive stylesheet, and scales its height with the viewport.
- Mobile layout changes are maintained in `assets/css/responsive.css`; keep controls usable at narrow widths and avoid horizontal overflow.

## Controls and interaction

- Primary report actions use blue backgrounds, white text, rounded corners, and a darker blue hover state.
- Template navigation and other calls to action use existing button classes such as `.gradient-button`, `.white-button`, and `.border-button` where appropriate.
- Inputs should have visible labels, adequate touch height, clear focus states, and consistent spacing. The responsive form controls use a minimum height of 2.75rem.
- Keep hover styling supplemental; it must not be the only indication that an element is interactive.

## Implementation notes

- Main template styling lives in `assets/css/templatemo-chain-app-dev.css`.
- Responsive page adjustments live in `assets/css/responsive.css` and are loaded after the template stylesheet.
- The map search button and map height currently have inline styles in `index.html`; new reusable styling should go in the appropriate stylesheet.
- Some older template selectors overlap with custom form rules. When extending a component, inspect the computed cascade and avoid adding another conflicting rule set.
- Prefer semantic HTML, explicit form labels, keyboard-visible focus, and sufficient color contrast for any new interface.
