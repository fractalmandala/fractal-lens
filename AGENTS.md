## Layout Rails

- Every major panel must define one explicit outer padding value.
- All direct child sections inside that panel must align to the same left and right rails unless a spec explicitly says otherwise.
- Do not mix native container insets with custom padding unless the resulting x/y coordinates are verified.
- For custom-designed sidebars, avoid SwiftUI `List`/`Section` default styling when exact alignment, row backgrounds, or selected states are required.
- Row containers and row contents are separate layers:
  - container starts on the panel rail
  - internal content uses its own declared padding
  - selected/hover backgrounds apply to the container, not only the content
- Before shipping visual UI changes, check at least:
  - left edge alignment
  - right edge alignment
  - selected state background bounds
  - hover state bounds
  - text/icon vertical alignment
  - scroll area insets

## SwiftUI Sidebar Rule

If a sidebar has a custom visual design, do not use default `NavigationLink` selected row styling or default `List` section headers for visible custom rows. Use explicit button rows, explicit padding, explicit backgrounds, and theme tokens.