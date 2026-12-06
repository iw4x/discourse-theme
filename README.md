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
installed and updated, and so a change is best checked on a running forum.
The `tools/ff.py` script does that without a push: it uploads the working
tree to the forum as a separate theme, `IW4x (preview)`, which visitors never
get, and opens the forum with that theme in Firefox, signed in as an admin
with the API key in `~/.config/iw4x-forum/api-key`. It needs Python 3 and
Firefox, nothing else:

```
tools/ff.py --view                     # look at /latest in a window
tools/ff.py --view /t/welcome/1        # look at another page
tools/ff.py --shot latest.png          # save a screenshot instead
tools/ff.py --live --view              # look at the live theme
```

The scripts in `tools/checks/` test the theme in the page, each with its own
assertions, and `ff.py` exits with a non-zero status if one of them fails. It
also prints a warning for every request that fails and every error that the
page reports:

```
tools/ff.py --run tools/checks/hero-sidebar.js
tools/ff.py --headed --run tools/checks/hero-sidebar.js   # in a window
```

See the comment at the top of `tools/ff.py` for details.

## License

The theme is released under the GNU General Public License version 3. See the
`LICENSE.md` file for details.
