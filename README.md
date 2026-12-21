# DiKa - Google Ads custom feeds (RO + FR)

Google Ads custom feeds (Business data > Dynamic display ad feeds > Custom), built from DiKa's Meta catalogues.
No Merchant Center is involved.

| Market | Source (Meta catalogue) | Google Ads feed (raw URL for the scheduled upload) |
|---|---|---|
| RO, dikastore.ro, RON | `https://images.dika.com/catalogues/3000/meta-pixel/general-ro.csv` | `https://raw.githubusercontent.com/martingalabov-jpg/dika-google-ads-feed/main/dika-ro-google-ads-feed.csv` |
| FR, dika.com/fr, EUR | `https://images.dika.com/catalogues/5000/meta-pixel/general-fr.csv` | `https://raw.githubusercontent.com/martingalabov-jpg/dika-google-ads-feed/main/dika-fr-google-ads-feed.csv` |

The catalogue number is the store: 1000 = BG, 3000 = RO, 5000 = FR (5000 also has `general-en.csv`).

## What `build_google_ads_feed.py` does

    python3 build_google_ads_feed.py <ro|fr> <meta.csv> <out.csv>

- **One row per size, with the Meta size `id` as ID** (e.g. `5000004468672`), because that is what the sites' Google tag (`AW-18040592018`, hard-coded in the site, not in GTM) sends in `items[].item_id`:
  - `view_item` sends the smallest size when the product page loads, and then the size that was clicked.
  - `add_to_cart` sends the chosen size.

  This was checked live on dikastore.ro and dika.com/fr on 2026-10-27. All sizes of a product share the title, page, image and price.
- **Item title / Item description**: Google allows 25 characters each. The product name loses "de damă" / "femme", is cut at a word boundary, and never ends on a preposition or a word like "culoare" / "couleur". The rest of the name goes into Item description.
- **Item category**: derived from the product name (Paltoane / Manteaux, Rochii / Robes, ...). The Meta `custom_label_2` is "Unknown" for most rows.
- **Price / Sale price**: `409.00 RON`. Sale price is filled only when it is lower than Price. **Formatted price** is `409 lei` / `1.039 lei` (RO) and `90 €` (FR).
- **Image URL**: `images/<item_group_id without hyphens>.jpg` in this repo, with one image per product that all its sizes share. Google Ads accepts only PNG, JPG and GIF, and DiKa's CDN serves WebP only. So the first product photo is converted to an 800x800 white-padded JPG with an sRGB ICC profile. It is converted once and redone only when the source image URL changes (`images/manifest.json`). RO and FR share the images.
- A feed is not written if its currency is wrong, it has too few products (RO under 300, FR under 150), or two rows share an ID.
- The tag sends no `google_business_vertical`. Google recommends `'custom'` for Custom feeds. Adding it needs DiKa's web developer, because the tag is in the site code, not in GTM.

`prune_images.py` deletes images that no feed uses any more.

## Merchant Center feeds (separate from the Google Ads feeds)

Merchant Center does not read the Google Ads custom-feed columns (`ID`, `Item title`, `Final URL` …), so it gets its own
files. The Google Ads feeds above are not changed by this.

    python3 build_merchant_feed.py <ro|fr> <meta.csv> <out.tsv>

| Market | Merchant Center account | Feed (raw URL for the scheduled fetch) |
|---|---|---|
| FR, dika.com | Dika.com `5889610493` | `https://raw.githubusercontent.com/martingalabov-jpg/dika-google-ads-feed/main/dika-fr-merchant-feed.tsv` |
| RO, dikastore.ro | `5753407031` | `https://raw.githubusercontent.com/martingalabov-jpg/dika-google-ads-feed/main/dika-ro-merchant-feed.tsv` |

- Tab-separated, Google attribute names, one row per size; `id` = the Meta size id (same as the Google Ads feed and the site tag), grouped by `item_group_id`.
- Full catalogue `title` / `description` (no 25-character cut), the catalogue's own WebP `image_link` (Merchant Center accepts WebP).
- `gender` = female, `age_group` = adult, `color`, `size`, `size_system` (FR / EU on numeric sizes): required for apparel in FR and RO.
- `identifier_exists` = no (DiKa's own brand, no GTINs). `google_product_category` = a numeric taxonomy id picked from the product name. `product_type` = the local category used in the Google Ads feed.
- `sale_price` only when lower than `price`. Gift cards are left out. Same safety floors as the Google Ads build (too few products, duplicate ids, wrong currency → not written).
- Shipping and returns are set in Merchant Center (account level), not in the feed.

## Criteo feed (Dika FR)

    python3 build_criteo_feed.py dika-fr-merchant-feed.tsv dika-fr-criteo-feed.tsv 150

| Market | Criteo | Feed (raw URL for Criteo's scheduled fetch) |
|---|---|---|
| FR, dika.com, EUR | DIKA FR: advertiser `127357`, OneTag account `133580` (feed "DiKa FR - GitHub feed", item_group_id mapped) | `https://raw.githubusercontent.com/martingalabov-jpg/dika-google-ads-feed/main/dika-fr-criteo-feed.tsv` |

- It is the Merchant Center feed, with Google attribute names, which Criteo reads. One change: `image_link` is the repo's 800x800 JPG, because Criteo takes PNG, JPEG and GIF only.
- `id` = the Meta size id. It is the same value the site pushes in `ecommerce.items[].item_id`, which the GTM Criteo tags in GTM-NX95W7WP send as `item`.
- Products sold out in every size have no JPG and are left out. Fewer than 150 products, or duplicate ids, means the file is not written.

## Refresh

The GitHub Actions workflow `.github/workflows/refresh-feed.yml` runs every 6 hours at :15 UTC, and can also be started by hand. A download that is not the catalogue CSV, or a build below the product floor, stops the run without publishing.

## Google Ads setup

1. Tools > Business data > + > Dynamic display ad feed > **Custom**. Create one feed per market: `DiKa RO custom feed` and `DiKa FR custom feed`.
2. Upload > Schedule > source **HTTPS**, URL = the raw URL above, every 6 hours, no login.
3. Attach the feed to the market's Display campaign (Settings > Dynamic ads). Without a Google tag that sends these IDs, the ads can only show generic, non-personalised products.
