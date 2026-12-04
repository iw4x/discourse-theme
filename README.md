# IW4x Discourse theme

This is the Discourse theme for the IW4x community forum at
[forum.iw4x.io](https://forum.iw4x.io).

![screenshot](.github/screenshot.png)

## Installation

To install, add the theme from a git repository in the Discourse admin
interface, under Admin / Appearance / Themes and components / Install, using
this repository's URL:

```
https://github.com/iw4x/discourse-theme
```

Then select the IW4x palette as the light color scheme and IW4x Dark as the
dark one. Discourse checks the repository for updates, and the theme can be
updated from the same admin page.

## Development

The styles live in `scss/`, with one file for each forum area, and
`common/common.scss` imports them. The scripts that change core's markup live
in `javascripts/discourse/`, and the text that they add is in
`locales/en.yml`.

The repository uses the standard Discourse lint setup, which needs Node.js 22
and pnpm:

```
pnpm install
pnpm lint
```

Note that the stylesheets are compiled by Discourse when the theme is
installed and updated, and so a change is best checked on a running forum
(the theme's preview in the admin interface works for that as well).

## License

The theme is released under the GNU General Public License version 3. See the
`LICENSE.md` file for details.
