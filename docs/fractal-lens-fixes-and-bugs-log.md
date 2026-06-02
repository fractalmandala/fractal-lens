1. the sidebar panel is divided in 2 sections - top header + buttons, and view types and groups list. the sidebar panel should be one single background surface from top to bottom of app. no visual distinction between these 2 areas in it.  Refer to image `/03stations/fractal-lens/docs/fractal-lens-sidebar-explainer.png` for visual context.

2. remove the "grid/list" toggler from sidebar panel. no need to show it here.

3. in the main views, remove the tabs row for views and groups. because these are already there in the sidebar. 

4. in the search area in the main views, remove the 3 buttons for search, search all links, and bulk download. only keep a toggler for search in this tab/search globally. 
	- do not keep a bulk markdown download button or option anywhere in the app. user can only download per file.

5. A new group is to be added "Social", it groups all domains of all facebook.com, instagram.com, linkedin.com. 
	- a draft and proposed classification logic is at `/03stations/fractal-lens/docs/fractal-lens-classify-logic.md`. See if this improves our current logic. Ignore it, if it does not.

6. In the grid cards, for cards where image is not there, use default fallback images which are currently in `/03stations/fractal-lens/docs/thumbnails` folder-
	- for Youtube group items, use `fractal-lens-thumbnail-youtube.png`
	- for Starred group items, use `fractal-lens-thumbnail-starred.png`
	- for Google group items, `fractal-lens-thumbnail-google.png`
	- for Design and Webdev group items, `fractal-lens-thumbnail-design-and-webdev.png`
	- for AI group items, `fractal-lens-thumbnail-ai.png`
	- for Svelte group items, `fractal-lens-thumbnail-svelte.png`
	- for AI Chat group items, `fractal-lens-thumbnail-ai-chat.png`
	- for Civitai group items, `fractal-lens-thumbnail-civitai.png`
	- for Twitter group items, `fractal-lens-thumbnail-twitter.png`
	- for Github group items, `fractal-lens-thumbnail-github.png`
	- for Other group items, `fractal-lens-thumbnail-other.png`
	- for any other items not covered above, `fractal-lens-thumbnail-default.png`

7. But Youtube items shouldn't need to use fallback image. Each youtube video has a thumbnail - that should be fetched and used.

8. The Edit Link modal, when open, if user clicks outside modal, or presses `esc` key then modal should close.

9. All links of Google Search, extract the `search?q=tw&oq=tw` area from the links to know what the search is for. That search value should be the "title" of google search items.  Blank links like `https://www.google.com/search?q=&sourceid=chrome&ie=UTF-8&udm=50&aep=48&cud=0&qsubts=1778853777937&source=chrome.crn.obic` where `q=&` should not be shown at all.


sidebar
display: flex
flex-direction: column
padding: 16px
height: 100vh
width: 240px //is draggable so this value can change.
.sidebar-header
	display: flex
	flex-direction: row
	gap: 8px
	align-items: center
	margin-bottom: 16px
	height: max-content
	width: 100%
.sidebar-settings
	display: grid
	grid-template-columns: repeat(auto-fill, minmax(60px, 1fr))
	height: max-content
	width: 100%
.sidebar-groups
	display: flex
	flex-direction: column
	height: 100% //that is, it should fill up the remaining complete height. 
	overflow-y: scroll //for when groups are so many that they flow beyond height.
	width: 100%

.main-area
	display: flex
	flex-direction: column
	height: 100vh
	.browser-panel
		display: flex
		flex-direction: column
		padding: 16px
		width: 100%
		height: 120px //is draggable
		.panel-head
			display: flex
			flex-direction: row
			align-items: start
			justify-content: space-between
			width: 100%
			.panel-title
				flex, column, gap 4px
			.panel-buttons
				flex, row, gap 8px, align-items start
		.panel-items
			display: flex
			flex-direction: column
			gap: 8px
			width: 100%
			.panel-item
				flex, row, 8px, width 100%
				.panel-item-button
					width: max-content
	.main-view-panel
		display: flex
		flex-direction: column
		height: 100%
		padding: 16px
		.panel-head
			flex, row, align-items center, justify-content space-between, width 100%
		.panel-items
			display: grid
			width: 100%
			grid-template-columns: 1fr 1fr 1fr 1fr //should be responsive, so reduces to 1fr 1fr 1fr at lower width, to 1fr 1fr at even lower, and 1fr if need be at lowest narrow width.
			gap: 16px
			.panel-item
				flex, column
	.console-view-panel
		display: flex
		flex-direction: column
		padding: 16px
		width: 100%
		height: 120px //is draggable
		position: sticky
		gap: 8px
		bottom: 0
		.panel-head - like panel-head class inside browser-panel
		.panel-items - single 100% width area for console messages display
			

## 4

1. when browser-panel height exceeds what the panel is currently set to, text goes out of view from the top, see first attached image. there should be a y-axis scroll that activates when this happens, and text should remain aligned to top, scroll height should increase downwards.

2. change the card grid to show maximum 4 columns, not 5. so that each card is even wider, has more inner space.

3. add new functionality:
in the browser-sync pane, give user a dropdown to select one from "Last 7 Days", "Last 30 Days", "Last 90 Days", "2026", "From 2025", or "Total", for the time-period of which they want to sync the links. So that each time user is not having to sync complete set of links which can often number tens of thousands. Let default value be Last 90 Days. "Total" means all/maximum links that this app syncs.

4. styling in browser-panel

the browser panel header title "Browser Sync" should be in font size 16px, font weight 600, and use token `color-primary`.
the browser panel subtitle "Sync imports up to......per run." should be in font size 10px, font weight 400, and use token `color-secondary`. gap between them should be 4px
the buttons for sync/cancel-sync and include-history should use same styling and tokens as the buttons in the sidebar, so:
	- text should be `color-button-text`, and on-hover `color-primary`. text to be 10px, 400 weight, line height 100%
	- icons fill/stroke color should be `color-button-fill` and on-hover `color-primary`.
	- sync icon in the icon PDF assets - `icon-sync.pdf`, cancel sync icon - `icon-sync-cancel.pdf`
change styling of the "include history" text and toggler:
	- text should be `color-button-text`, and on-hover `color-primary`. text to be 10px, 400 weight, line height 100%
	- toggler background height 16px width 36px and background color token `color-primary`.
	- toggler foreground circle 14px by 14px background color token `color-theme`.
there should be 16px gap between the header area and the list of browsers. currently it is almost 0, see second attached image.
styling for the items here-
refer to the section `### browser panel` in file `03stations/fractal-lens/docs/fractal-lens-theme-editor.md` where styling for each `panel-item` is given. apply that styling and confirm - what text size will you use here? what color token of which text? what color tokens and text styling for the "Choose App or Folder" buttons?