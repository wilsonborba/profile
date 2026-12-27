## [1.4.0] - 2026-12-27

### Features

- *(ui)* Upgrade `asodya_ui` to `v0.6.0` enforcing the `AS3.CHROME.MATRIX.01` responsive shell matrix across mobile (`< 600px`), tablet (`600..1023px`), and desktop (`>= 1024px`) viewports
- *(i18n)* Add full English (`EN`), Portuguese (`PT`), and Thai (`TH`) localization (`ProfileStrings`) wired to `AsodyaLanguageSelector` with `localStorage` persistence on both the auth gate and workspace shell
- *(assets)* Replace opaque `.jpg` auth gate illustrations with transparent RGBA `.webp` scenes (`c1_02_focus_laptop_light.webp` and `c1_02_focus_laptop_dark.webp`)

### Bug Fixes

- *(sso)* Capture `Uri.base` synchronously before `usePathUrlStrategy()` and replace `MaterialApp.home` with route builders so `/sync?auth_exchange_token=...` tokens are never dropped on frame 1
- *(copy)* Remove technical jargon from validation and network error copy for clearer user-facing messages

## [1.3.0] - 2026-12-27

### Bug Fixes

- *(auth)* Adopt `AsodyaPortalAuthGate` (`AS3.AUTH.GATE.01`), disable unauthenticated auto-redirect on initial load, and set `ProfileSettings.defaultAppContextKey` so `auth.asodya.com/login` always receives an encrypted `app_context` payload

### Features

- *(ui)* Adopt `asodya_ui` `v0.5.0` with separate `AsodyaThemeToggle` chrome on the auth gate and workspace shell plus theme-paired Light and Dark Class-1 `c1_02_focus_laptop` gate illustrations

## [1.2.0] - 2026-12-27

### Features

- *(ui)* Adopt `asodya_ui` `v0.4.0` with `AS3.LAWS.v1` Archetype C open-canvas `AsodyaCanvasSection` settings layout (`Account`, `Avatar`, `Legal Consent`), `AsodyaHairlineRow` `Connected Apps` and `Quick Launch` lists, and deterministic `L1` Extruded Asodya Cube sub-app logos (`AS3.LOGO.DETERMINISTIC.v2`)

### Refactors

- *(ui)* Remove decorative `accentEdge` stripes from static cards, KPI metric tiles, and form groups, retaining left stripes strictly for active sidebar navigation, dirty warning banner, and error alerts, with a single primary `Save Changes` CTA

## [1.1.0] - 2026-12-27

### Features

- *(ui)* Adopt asodya_ui v0.2.0 Annotations workspace dashboard pattern (`AsodyaWorkspaceShell`, grouped `AsodyaSidebarSection`, `AsodyaSidebarStatusCard`, `AsodyaMetricStrip`) and responsive `ConstrainedBox` app cards
- *(avatar)* Preserve server-issued `?v=<avatar_reference>` cache-busting URLs across reloads and immediate uploads

### Bug Fixes

- *(mobile)* Add `viewport-fit=cover` to `web/index.html`

## [1.0.0] - 2026-12-26

### Features

- *(core)* Implement Profile DDD core, /user/ API clients, SSO, and legal consent sync
- *(ui)* Build Auth-First Profile web portal with asodya_ui v0.1.0

### Bug Fixes

- *(core)* Enforce DDD layer boundaries, consent version check, and loopback dev defaults

### Miscellaneous Tasks

- Initialize profile Flutter scaffold with DDD layout
- *(gitflow)* Promote feature/main to development for v1.0.0
