# Detailed notes for theme and theme editor

Also use Figma, file - https://www.figma.com/design/0PAHcsZvbFyZ0hXwIMm2sh/backups?node-id=400-2&t=w1mDTifKnTl7vuRs-1, page "exporter", layer "fractal-lens-theme" and inside it the layers "A. annotated sidebar", "B. annotated browser panel", "C. annotated main view" and "D. annotated console panel".

## layout
normal view - grid, 2 columns - sidebar, central-panel
alternate view (when theme editor open) - grid, 3 columns, sidebar, central-panel, sidebar-right

### normal view
sidebar width 240px, and is draggable
central-panel takes up 100% of remaining width available.
all heights 100%

### alternate view
sidebar width 240px, is draggable
sidebar-right width 320px, is draggable
central-panel takes up 100% of remaining width available.
all heights 100%

## sidebar
component - sidebar-panel
is a flex, column,  row-gap 32px, padding 16px
background color token `color-panel`
has right border 1px color token `color-border`.
inside it, 3 elements - 
	- sidebar-header, sidebar-settings, sidebar-groups

### sidebar-header
flex, row, justify-content flex-start, align-items center, gap 8px
- sidebar-header text uses token `color-primary` and component `component-text-header`
	18px, line-height 110%, font-weight 600
- sidebar-header-logo
	20px x 20px

### sidebar-settings
grid, 3 columns, 2 rows, gap 8px
contains 6 sidebar-buttons
icon in each button is 16px x 16px.
- sidebar-button uses token `color-button-text` for text color. 
- sidebar-button icon svg uses token `color-button-fill` for fill color.
- sidebar-button is styled as component `component-button-small`.

### sidebar-groups
flex, column, row-gap 16px, contains sidebar-items, one item for each group.
length 100%, overflow-y scroll when too many groups.
- sidebar-item
	flex, row, column-gap 8px, align-items center, padding 8px
	contains 3 elements: item-dot, item-text, button-drag
		- item-dot is 16px x 16px with border-radius 8px
		- button-drag is 16px x 16px, justified to flex-end of the row
		- item-text is flex column, row-gap 2px, contains main-text and small-text
		- main-text uses component `component-text-main` and token `color-primary`
		- small-text uses component `component-text-small` and token `color-secondary`
	item-dot has background color, default color of the group this sidebar-item is for
	button-drag icon svg fill is token `color-secondary`
		&:hover - has hover state, fill is token `color-primary`
	main-text shows group name
	small-text shows count of links in group
	&:active - has active state - selected group/group that's currently in view
		- active sidebar-item uses background color - default color of the group it is for
		- active sidebar-item small-text token `color-primary`
		- active sidebar-item button-drag fill token `color-primary`
		- active sidebar-item item-dot is a specific icon `icon-active` with fill color token `color-primary`.
	&:hover - has hover state
		- sidebar-item:hover uses background token `color-lowest`.

## central-panel
main component, flex, column, row-gap 0, padding 0, justify-content: flex-start/top
has 3 elements: browser-panel, main-view-panel, console-panel
browser-panel is sticky to the top
console-panel is sticky to the bottom
main-view-panel takes up remaining all available space

### browser panel
flex, column, padding 16px, row-gap 16px, width 100%
height 120px and is draggable 
background uses `color-panel-2` token
has 2 items inside: panel-head, panel-items
- panel-head
	- flex, row, padding 0, align-items top/start, justify-content space-between, width 100%
	- contains 2 elements: panel-title, panel-buttons
	- panel-title
		- flex, column, row-gap 2px
		- inside, title uses component `component-text-header` and token `color-primary`.
		- inside, sub-title uses component `component-text-small` and token `color-secondary`.
	- panel-buttons
		- flex, row, column-gap 16px, 3 buttons
		- button-close is 16px x 16px, fill token `color-primary`
		- button-sync is styled as `component-button-small`
		- button-toggle is styled as `component-button-small` with toggler height 16px width 34px, inside-circle 14px x 14px, circle background uses token `color-theme` and toggler background uses `color-button-fill` token.
- panel-items
	- flex, column, row-gap 16px
	- each panel-item inside is 100% width, flex, row, column-gap 16px
	- panel-item
		- checkbox is 16px x 16px
		- text-1 uses token `color-primary` and component `component-text-main`
		- text-2 uses token `color-secondary` and component `component-text-main`
		- button-full uses token `color-primary` for text color, token `color-button-fill-dark` for background color
		- button-full uses component `component-button-fitted`.

### main-view panel
flex, column, padding 16px, row-gap 16px, width 100%, background uses `color-main-surface` token
height 100%, ie, takes up the complete available height after subtracting (height of browser-panel open/closed + height of console-panel open/closed). 
has 1px border top and bottom in color token `color-border`
has 2 items inside: panel-head, panel-items 

#### panel-head inside main-view-panel
flex, row, padding 0, align-items center, justify-content space-between, width 100%
has 2 elements: panel-head-search and panel-buttons items
	- panel-head-search should be justified left/flex-start, panel-buttons justified right/flex-end
	- panel-head-search
		- input with padding 4px 8px 4px 8px
		- uses component `component-text-12`. use token `color-primary` for text color, `color-lowest` for background color, `color-border` for border color.
		- min-width: 400px, at `@media (min-width: 721px)`
	- panel-buttons
		- flex, row, column-gap 8px, align-items: center
		- text in button-view and button-sort uses component `component-text-small` and color token `color-secondary`
		- icons in button-view use icon svg fill color token `color-button-fill`. 16px x 16px size.
		- dropdown for button-sort background token `color-lowest` and border color token `color-border`, `color-primary` for text color, component `component-text-12` for text

#### panel-grid inside main-view-panel
grid, 4 x 1fr columns, responsive so that columns go down to 3 x 1fr, then 2 x 1fr, then 1 x 1fr depending on width.
gap 16px
contains elements - link-card

#### link-card
element of each link item in the grid
flex, column, gap 0, padding 0, width: 100%
background color token `color-panel-2`, border color token `color-border-card`.
contains 2 elements: link-thumb, link-info
link-thumb is image, aspect-ratio 3/2, width 100%

#### link-info
flex, column, padding 16px, height 100%
justify-content space-between, ie - info-body height to fill full height available, info-rest is aligned to bottom of container.
- info-body
	- flex, column, row-gap 8px
	- has link title, description, url
	- title: shows only 2 lines, if longer it cuts it and shows “...” at end. Uses component `component-card-title` and color token `color-primary`.
	- description: shows up to 4 lines, if longer it cuts it and shows “...” at end. Uses component `component-card-subtext` and color token `color-secondary`.
	- link: shows only 1 line, if longer it cuts it and shows “...” at end. Uses component `component-card-link` which has color token `color-card-link` and hover state token `color-theme`.
- info-rest
	- flex, column, gap 0
	- contains 2 elements: info-pills, info-actions
	- info-pills
		- row, flex-wrap active, gap 4px, align-items flex-end/bottom
		- contains inside items named pill
		- each pill - a group label of that link
			- all pill color values are excluded from theme editor -> cannot be edited inside theme editor
			- pill background color changes only if group default color is changed by user
			- text font size 10px, line-height 100%, padding 2px 4px
			- text color token `color-primary`
			- background color is default color of that group.
			- fallback background color token `color-button-fill-dark`
			- no border
	- info-actions
		- grid of 6 columns, width 100%, items spaced evenly, responsive gap
		- each element inside is an "action", flex, column, row-gap 2px
		- action has icon 12px x 12px svg fill color token `color-card-fill`.
		- action label text 8px, font-variant small-caps, color `color-card-fill`.
		- links that are already starred, use "#F2FF00" as star icon fill color.
		- links that are already pinned, use `color-theme` as pin icon fill color.

### console panel
flex, column, padding 16px, row-gap 16px, width 100%
height 120px and is draggable
background uses `color-panel-2` token
has 2 items inside: panel-head, panel-items
panel-head is flex row with align-items start/top and justify-content space-between. 
	- contains panel-title and button-close
	- panel-title text and subtext, and button-close, same styling as in browser-panel
panel-items displays the console messages. 
	- background token `color-lowest` and border color token `color-border-card`.
	- padding 8px. 

## sidebar-right
when open, 320px width, and is draggable to max-width of 720px
flex, column, padding 16px, row-gap 32px, justify-content flex-start/top
contains 3 elements: panel-header, theme-settings, theme-colors

### panel-header
flex, row, align-items start/top, justify-content space-between
has header title text, uses token `color-primary` and component `component-text-header`
standard close icon 

### theme-settings
flex, column, row-gap 16px
has 3 elements: theme-toggler, theme-saver, save-button
	- theme-toggler is a dropdown button. 
		- flex, row, column-gap 8px, align-items: center
		- text uses component `component-text-small` and color token `color-secondary`
		- dropdown background token `color-lowest` and border color token `color-border`, `color-primary` for text color, component `component-text-12` for text
		- list should display themes grouped by "dark" and "light" themes, like the theme toggler view in IDEs like VS Code shows them - grouped by dark/light
	- theme-saver is a flex, row, align-items center, justify-content space-between
		- save-name is search field input. background token `color-lowest` and border token `color-border` and text color token `color-primary`.
		- save type uses component `component-text-small` and color token `color-secondary`.
			- icons use icon svg fill color token `color-button-fill`. 16px x 16px size.
	- save-button uses component `component-button-fitted` with background color token `color-theme` and text color token `color-primary`.

### theme-colors
grid, 2 columns, gap 16px
height 100%, ie - fills up 100% of the available height after previous 2 elements.
contains theme-colors.  each theme-color element:
	- flex, column, gap 4px
	- contains 2 elements: color-label, color-area
	- color-label is text component `component-text-small` in color token `color-secondary`
	- color area is flex, row, gap 8px, height 32px, background color token `color-lowest` and border color token `color-border`
		- inside - color-box is 32px x 32px, no border
		- inside - color hex code text is component `component-text-12` and color token `primary-color`.

## Tokens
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

## Components
component-text-header
	- font-size: 18px
	- font-weight: 600
	- line-height: 1.1
component-button-small
	- font-size: 10px
	- line-height: 100%
	- font-weight: 400
	- display: flex
	- flex-direction: row
	- align-items: center
	- justify-content: flex-start
	- column-gap: 4px
	- icons in this component are 16px x 16px and use token `color-button-fill` for svg fill color
	- text in this component uses token `color-button-text` for color
component-button-fitted
	- font-size: 12px
	- line-height: 100%
	- font-weight: 400
	- width: max-content
	- padding: 4px
component-text-main
	- font-size: 14px
	- line-height: 110%
	- font-weight: 400
component-text-small
	- font-size: 10px
	- line-height: 100%
	- font-weight: 400
component-text-12
	- font-size: 12px
	- line-height: 100%
	- font-weight: 400
component-card-title
	- font-size: 14px
	- line-height: 110%
	- font-weight: 600
component-card-subtext
	- font-size: 11px
	- line-height: 120%
	- font-weight: 400
component-card-link
	- font-size: 8.5px
	- line-height: 100%
	- font-weight: 400
	- has text color token `color-card-link` and a on:hover color token `color-theme`

## icons
icon files are given as svgs with fill and/or stroke values set to "#FFFFFF". when using, comply with theme settings and tokens specified for each icon above.
wherever in the doc "icon svg fill" color is mentioned, it means either the fill or the stroke color of the icon svg, whichever is active in the svg code - and both if both are active in svg code.

sidebar icons for
add link - `icon-link`
add group - `icon-group`
themer - `icon-themer`
history - `icon-history`
time view - `icon-time`
export - `icon-export`
button-drag - `icon-drag`
dot inside active sidebar-item - `icon-active`

global icons
close buttons - `icon-close`

browser-panel icons
sync button - `icon-sync`

main-view-panel icons
view-as-list button - `icon-list`
view-as-grid-button - `icon-grid`

card icons
action:pin - `icon-pin`
action:open - `icon-open`
action:star - `icon-star`
action:save - `icon-save`
action:edit - `icon-edit`
action:delete - `icon-delete`

sidebar-right icons
theme-type light - 	`icon-light-theme`
theme-type dark - `icon-dark-theme`

## Theme Editor
Each of the tokens listed in section `## tokens` should be in the theme editor.
Global font for all values - 'Google Sans', sans-serif.
