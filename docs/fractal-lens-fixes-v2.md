# fixes needed in app

## 1
first is editing this buttons area in the sidebar, see first attached image.

## visual
1. the button text should be 10px. 400 font-weight.
2. the icons should be 16px by 16px.
3. the button text color should be token `color-button-text`. 
4. the icons have paths. each path's stroke should be set to token `color-button-fill`.
5. both these tokens SHOULD be in the Theme Editor.
6. the icons should use the icon files i have specified. they are in the folder `/03stations/fractal-lens/docs/thumbnails`, as both svg and PDF templates. Here they are again
- for add group button - icon-group.svg
- for add link button - icon-link.svg
- for theme editr button - icon-themer.svg
- for history button - icon-history.svg
- for time view button - icon-time.svg
- for export button - icon-export.svg

## functional
- below the current buttons are 2 buttons: a button to select "History" and a button to select "Time View. see second attached image. remove these buttons and this section.
- instead, add these are buttons in the above section itself, in the same styling as those buttons. tha'ts why there is an icon file for history button and time view button.
- add a button "Export". Clicking this button exports the currently selected view of the user (whatever link items are in their main view area) as a json file. User should receive toast confirmation of download begin and download done. messages should be captured in console. icon for this button is specified above.
- use these button labels:
	- "Add Group"
	- "Add Link"
	- "Themer"
	- "History"
	- 'Views"
	- "Export"
- so there should be 6 buttons total, all in same styling, each with own icon and label.
- show them in a grid of 2 columns, and 3 rows, gap 16px - responsive grid.

## completion checklist:
1. new styling implemented for the sidebar buttons.
2. new specific icons being used.
3. specific tokens being used, tokens part of Theme Editor.
4. current History and Time View sections removed.
5. History and Time View added as one of the the 6 buttons.
6. Export button and functionality check, with required console and toast updates.

## 2 
next:

1. there should be gap of 32px between the header, and these buttons, in the sidebar
(whether through a margin-bottom on header, or margin-top on buttons area, or a row-gap -> whichever way works best with current setup). refer attached image 1

2. the groups view, has label text "Groups", it should be in 10px, font weight 400, and use color token `color-secondary`. This token MUST be in the Theme Editor.

3. each group item must be in the following styling:
group dot must be 16px by 16px, 100% opacity
group name text must be font size 14px, 400 font weight, color token `color-primary`. 
group text of "XYZ Links" showing count, must be font size 10px, 400 font weight, color token `color-secondary`.
each group item must be in a  container that has padding of 8px.
the drag button must use `icon-drag.pdf` from the icons set supplied. and should be in 16px by 16px size.

4. for current/selected group, 
replace the dot with the icon `icon-active.pdf`. it should use fill color token `color-primary`.
group text of "XYZ Links" showing count must now use `color-primary`, for text inside current/selected group.
the container for selected group currently has a generic green background color. see 2nd attached image. 
	- it should use as background color, the default color of the selected group. and default fallback token is `color-theme`.
	- the container also has a strong border-radius. Change that to border-radius of 4px.

5. Hover dynamics.
there are no hover dynamics currently.
in the buttons in the sidebar, on hover, the text color token and icon color token should change to `color-primary`.
for the group items, on hover, the drag icon color token should change to `color-primary`. 
the container background token should be `color-lowest`.

## 3

1. in the grid of cards, cards often bulge in width. see attached first 2 images. i think this needs word-break/word-wrap/break-word kind of checks on the title, description, link. either way - please fix this. 
2. currently the grid shows 7 columns. set a maximum of 5 columns, never more than that. and minimum should be able to fall down to 1 column if needed - pure responsiveness. 
3. grid should have gap 16px
4. the cards should have border-radius of 2px, currently is more.
5. recheck what is the issue with getting page descriptions. how come even for youtube links there are no descriptions. most web pages have title, image and description in their `<head>` metadata so what's the issue.

## 4

1. increase the browser-panel default height to 200px.
2. if it is user's first time loading app or if on load links are 0 - then show browser-panel by default otherwise keep browser-panel closed by default.
3. keep terminal-panel closed by default.
4. for the cards, detailed styling is defined at `#### link-card`, `#### link-info` in `/03stations/fractal-lens/docs/fractal-lens-theme-editor.md`.
5. You must replicate that styling for the cards and inside them.
6. answer these questions:
	- after restyling, what will be the card padding?
	- from where, and what icon files will you use? 


## 5.

1. mandatory usage of tokens
	- browser-panel background, whether open or closed, should be `color-panel-2`.
	- console-panel background, whether open or closed, should be `color-panel-2`.
	- main-view-panel background should be `color-main-surface`.
	- styling of the "Open" button in both panels that is visible when the panels are closed:
	- font-size: 12px, font weight: 400, padding: 4px
	- background color token `color-button-fill-dark`, and text color token `color-primary`.
	- button has on-hover state, on-hover background color token `color-theme`.

2. from the styling and tokens use in sidebar-panel, understand general styling to use in sidebar-right.
3. sidebar-right styling detailed in `## sidebar-right`, and the `### panel-header`, `### theme-settings`, and `### theme-colors` following it in `/03stations/fractal-lens/docs/fractal-lens-theme-editor.md`. implement this completely.
	- dropdown for themes here has same issue that was in dropdown for time period in browser-panel we fixed it there. use same styling and tokens.
	- save theme button should have a hover state, on hover background color token`color-button-fill-dark`.
	- completely follow specified styling for `### theme-colors`, and modify as needed to make it nicely responsive.

4. after this, check and confirm, that across the app now the only tokens being used are:
color-primary: #FFFFFF
color-secondary: #959595
color-button-text: #E7E7E7
color-button-fill: #E7E7E7
color-button-fill-dark: #404040
color-lowest: #070807
color-panel: #0E0E0E
color-panel-2: #121212
color-main-surface: #080808
color-border: #1B1B1B
color-border-card: #313131
color-theme: #338917
color-card-link: #616161
color-card-fill: #BABABA
and ALL of these are present in the Theme Editor as separate and independent colors?

5. are any other colors being used, which are not covered in the tokens? List them and state where they are being used.

6. in the Theme Editor, the color picker opens the picker type in first attached image here, and to close it user has to click the red close button on that window. replace it with the hex code color picker shown in second attached image here, and it opens relative to where the color box is, and closes on outside click.

OBJECTIVES:
1. finish the styling and layout upgrades to the app which standardize text sizes, colors, theme, layouts, paddings etc. across the app into a consistent system.
2. ensure that 1) the tokens used cover all app visuals colors used, and 2) all of them are present in Theme Editor.



